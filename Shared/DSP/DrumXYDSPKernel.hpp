#pragma once

#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <algorithm>
#include <AudioToolbox/AudioToolbox.h>
#include <CoreMIDI/CoreMIDI.h>
#include "DrumXYAudioUnit.h"

namespace DrumXY {

static constexpr int kMaxTimelineEvents = 8192;
static constexpr int kActiveNoteCapacity = 64;
static constexpr int kAuditionQueueSize = 128; // Power of 2

struct TimelineBuffer {
    DrumXYMIDIEvent events[kMaxTimelineEvents];
    int count = 0;
    double loopLengthBeats = 32.0; // Default 8 bars (4/4)
    bool loopEnabled = true;
};

struct ActiveNote {
    uint8_t note = 0;
    uint8_t channel = 0;
    int64_t offSampleTime = 0;
    bool active = false;
};

struct AuditionEvent {
    uint8_t note = 0;
    uint8_t velocity = 0;
    uint8_t channel = 0;
    uint8_t isNoteOn = 0;
};

class DSPKernel {
public:
    DSPKernel() {
        for (int i = 0; i < 3; ++i) {
            buffers_[i].count = 0;
            buffers_[i].loopLengthBeats = 32.0;
            buffers_[i].loopEnabled = true;
        }
        resetRenderState();
    }

    void setSampleRate(double sr) {
        if (sr > 8000.0 && sr < 768000.0) {
            sampleRate_ = sr;
        }
    }

    void resetRenderState() {
        wasPlaying_ = false;
        wasDrummerEnabled_ = drummerEnabled_.load(std::memory_order_acquire);
        hasLastBeat_ = false;
        lastBeatEnd_ = 0.0;
        activeNoteCount_ = 0;
        for (int i = 0; i < kActiveNoteCapacity; ++i) {
            activeNotes_[i].active = false;
        }
    }

    void setDrummerEnabled(bool enabled) {
        drummerEnabled_.store(enabled, std::memory_order_release);
    }

    bool isDrummerEnabled() const {
        return drummerEnabled_.load(std::memory_order_acquire);
    }

    // Called from UI / background thread. Wait-free triple-buffer publish.
    void publishTimeline(const DrumXYMIDIEvent* events, int count, double loopLengthBeats, bool loopEnabled) {
        int clampedCount = std::max(0, std::min(count, kMaxTimelineEvents));
        double safeLoopLen = (loopLengthBeats > 0.25) ? loopLengthBeats : 16.0;

        int audioIdx = audioReadIndex_.load(std::memory_order_acquire);
        int pubIdx = publishedIndex_.load(std::memory_order_acquire);

        // Choose buffer slot not currently held by audio thread or latest published slot
        int writeIdx = 0;
        for (int candidate = 0; candidate < 3; ++candidate) {
            if (candidate != audioIdx && candidate != pubIdx) {
                writeIdx = candidate;
                break;
            }
        }

        TimelineBuffer& dst = buffers_[writeIdx];
        if (events != nullptr && clampedCount > 0) {
            std::memcpy(dst.events, events, static_cast<size_t>(clampedCount) * sizeof(DrumXYMIDIEvent));
        }
        dst.count = clampedCount;
        dst.loopLengthBeats = safeLoopLen;
        dst.loopEnabled = loopEnabled;

        publishedIndex_.store(writeIdx, std::memory_order_release);
    }

    // Called from UI thread for Kit Map key auditions. Lock-free SPSC push.
    void enqueueAudition(uint8_t note, uint8_t velocity, uint8_t channel, bool isNoteOn) {
        uint32_t head = auditionHead_.load(std::memory_order_relaxed);
        uint32_t next = (head + 1) & (kAuditionQueueSize - 1);
        if (next == auditionTail_.load(std::memory_order_acquire)) {
            return; // Queue full, drop safely without blocking
        }
        auditionQueue_[head] = AuditionEvent{
            static_cast<uint8_t>(note & 0x7F),
            static_cast<uint8_t>(velocity & 0x7F),
            static_cast<uint8_t>(channel & 0x0F),
            static_cast<uint8_t>(isNoteOn ? 1 : 0)
        };
        auditionHead_.store(next, std::memory_order_release);
    }

    // Called from UI timer to animate playhead and part hit indicators.
    DrumXYTransportSnapshot getTransportSnapshot() {
        DrumXYTransportSnapshot snap;
        snap.currentBeat = uiCurrentBeat_.load(std::memory_order_relaxed);
        snap.loopBeat = uiLoopBeat_.load(std::memory_order_relaxed);
        snap.tempo = uiTempo_.load(std::memory_order_relaxed);
        snap.currentStep = uiCurrentStep_.load(std::memory_order_relaxed);
        snap.currentBar = uiCurrentBar_.load(std::memory_order_relaxed);
        snap.activePartMask = uiActivePartMask_.exchange(0, std::memory_order_relaxed);
        snap.isPlaying = uiIsPlaying_.load(std::memory_order_relaxed);
        return snap;
    }

    // Real-time audio thread render function: ZERO allocations, ZERO locks, ZERO Obj-C/Swift calls.
    void process(const AudioTimeStamp* timestamp,
                 AVAudioFrameCount frameCount,
                 const AURenderEvent* realtimeEventListHead,
                 AUHostMusicalContextBlock musicalContextBlock,
                 AUHostTransportStateBlock transportStateBlock,
                 AUMIDIOutputEventBlock midiOutBlock,
                 AUMIDIEventListBlock midiOutEventListBlock) {
        const int64_t bufferStartSample = (timestamp != nullptr)
            ? static_cast<int64_t>(std::llround(timestamp->mSampleTime))
            : 0;
        const int64_t bufferEndSample = bufferStartSample + static_cast<int64_t>(frameCount);

        // 1. Always pass through incoming host MIDI events (timeline MIDI regions) sample-accurately.
        passthroughIncomingEvents(realtimeEventListHead, midiOutBlock, midiOutEventListBlock);

        // 2. Always drain Kit Map audition notes (works even when transport is stopped).
        drainAuditionQueue(bufferStartSample, midiOutBlock, midiOutEventListBlock);

        // 3. Process due Note-Offs for active drummer notes within this buffer.
        flushDueNoteOffs(bufferStartSample, bufferEndSample, midiOutBlock, midiOutEventListBlock);

        // 4. Query host transport and musical context.
        double tempo = 120.0;
        double timeSigNum = 4.0;
        NSInteger timeSigDen = 4;
        double currentBeat = 0.0;
        NSInteger sampleOffsetToNextBeat = 0;
        double currentMeasureDownbeat = 0.0;

        bool hasContext = false;
        if (musicalContextBlock != nullptr) {
            hasContext = musicalContextBlock(&tempo,
                                             &timeSigNum,
                                             &timeSigDen,
                                             &currentBeat,
                                             &sampleOffsetToNextBeat,
                                             &currentMeasureDownbeat);
        }
        if (!hasContext || tempo < 20.0 || tempo > 400.0) {
            tempo = 120.0;
        }

        AUHostTransportStateFlags transportFlags = 0;
        double currentSamplePos = 0.0;
        double cycleStartBeat = 0.0;
        double cycleEndBeat = 0.0;
        bool isPlaying = false;

        if (transportStateBlock != nullptr) {
            if (transportStateBlock(&transportFlags, &currentSamplePos, &cycleStartBeat, &cycleEndBeat)) {
                isPlaying = (transportFlags & AUHostTransportStateMoving) != 0;
            }
        }

        const bool enabled = drummerEnabled_.load(std::memory_order_acquire);

        // Flush all ringing drummer notes if drummer was toggled off or transport stopped.
        if ((!enabled && wasDrummerEnabled_) || (!isPlaying && wasPlaying_)) {
            flushAllActiveNotes(bufferStartSample, midiOutBlock, midiOutEventListBlock);
            hasLastBeat_ = false;
        }

        wasPlaying_ = isPlaying;
        wasDrummerEnabled_ = enabled;

        // Publish active timeline slot to audio thread.
        int pubIdx = publishedIndex_.load(std::memory_order_acquire);
        audioReadIndex_.store(pubIdx, std::memory_order_release);
        const TimelineBuffer& tl = buffers_[pubIdx];

        const double loopLen = (tl.loopLengthBeats > 0.25) ? tl.loopLengthBeats : 16.0;
        double wrappedBeat = 0.0;
        if (currentBeat >= 0.0) {
            wrappedBeat = tl.loopEnabled ? std::fmod(currentBeat, loopLen) : currentBeat;
        }

        // Update UI atomics across full 4-bar (64-step) or 8-bar (128-step) loop.
        uiTempo_.store(tempo, std::memory_order_relaxed);
        uiCurrentBeat_.store(currentBeat, std::memory_order_relaxed);
        uiLoopBeat_.store(wrappedBeat, std::memory_order_relaxed);
        uiIsPlaying_.store(isPlaying, std::memory_order_relaxed);

        if (wrappedBeat >= 0.0) {
            int32_t totalSteps = std::max<int32_t>(16, static_cast<int32_t>(std::llround(loopLen * 4.0)));
            int32_t step = static_cast<int32_t>(std::floor(wrappedBeat * 4.0));
            if (tl.loopEnabled && totalSteps > 0) {
                step = step % totalSteps;
            }
            int32_t bar = static_cast<int32_t>(std::floor(wrappedBeat / 4.0));
            uiCurrentStep_.store(step, std::memory_order_relaxed);
            uiCurrentBar_.store(bar, std::memory_order_relaxed);
        }

        if (!isPlaying || !enabled || tl.count <= 0 || currentBeat < 0.0) {
            return;
        }

        const double beatsPerSecond = tempo / 60.0;
        const double samplesPerBeat = sampleRate_ / beatsPerSecond;
        const double bufferBeats = static_cast<double>(frameCount) / samplesPerBeat;

        double beatStart = currentBeat;
        double beatEnd = currentBeat + bufferBeats;

        // Respect host DAW cycle/loop boundary so we never prematurely fire beat 0 before the DAW wraps.
        const bool isHostCycling = (transportFlags & AUHostTransportStateCycling) != 0
            && (cycleEndBeat > cycleStartBeat + 0.25);
        if (isHostCycling && beatStart < cycleEndBeat && beatEnd > cycleEndBeat) {
            beatEnd = cycleEndBeat;
        }

        // Handle discontinuous seek cleanly without choking freshly triggered loop-boundary downbeats.
        if (hasLastBeat_) {
            double delta = beatStart - lastBeatEnd_;
            double wrappedDelta = tl.loopEnabled
                ? std::fabs(std::fmod(beatStart, loopLen) - std::fmod(lastBeatEnd_, loopLen))
                : std::fabs(delta);
            bool isCleanCycleWrap = isHostCycling
                && std::fabs(beatStart - cycleStartBeat) < 0.08
                && std::fabs(lastBeatEnd_ - cycleEndBeat) < 0.08;

            if (std::fabs(delta) > 0.25 && !isCleanCycleWrap && wrappedDelta > 0.08) {
                flushAllActiveNotes(bufferStartSample, midiOutBlock, midiOutEventListBlock);
            } else if (std::fabs(delta) < 0.02) {
                // Stitch tiny floating-point jitter so no event on a buffer boundary is doubled or missed.
                beatStart = lastBeatEnd_;
                if (beatEnd < beatStart) {
                    beatEnd = beatStart;
                }
            }
        }
        lastBeatEnd_ = beatEnd;
        hasLastBeat_ = true;

        if (beatEnd <= beatStart) {
            return;
        }

        // Emit events in [beatStart, beatEnd).
        if (tl.loopEnabled) {
            double startMod = std::fmod(beatStart, loopLen);
            if (startMod < 0.0) startMod += loopLen;
            double span = beatEnd - beatStart;
            double endMod = startMod + span;

            if (endMod <= loopLen) {
                triggerRange(tl, startMod, endMod, startMod, bufferStartSample, samplesPerBeat,
                             midiOutBlock, midiOutEventListBlock);
            } else {
                // Split across loop wrap boundary.
                triggerRange(tl, startMod, loopLen, startMod, bufferStartSample, samplesPerBeat,
                             midiOutBlock, midiOutEventListBlock);
                double remainder = endMod - loopLen;
                double firstPartBeats = loopLen - startMod;
                int64_t wrapSampleBase = bufferStartSample + static_cast<int64_t>(std::llround(firstPartBeats * samplesPerBeat));
                triggerRange(tl, 0.0, remainder, 0.0, wrapSampleBase, samplesPerBeat,
                             midiOutBlock, midiOutEventListBlock);
            }
        } else {
            // Non-looping Song Mode linear playback.
            if (beatStart < loopLen) {
                double clampedEnd = std::min(beatEnd, loopLen);
                triggerRange(tl, beatStart, clampedEnd, beatStart, bufferStartSample, samplesPerBeat,
                             midiOutBlock, midiOutEventListBlock);
            }
        }
    }

private:
    inline void emitMIDI3(AUEventSampleTime sampleTime,
                          uint8_t status,
                          uint8_t data1,
                          uint8_t data2,
                          AUMIDIOutputEventBlock midiOutBlock,
                          AUMIDIEventListBlock midiOutEventListBlock) {
        if (midiOutBlock != nullptr) {
            uint8_t bytes[3] = { status, data1, data2 };
            midiOutBlock(sampleTime, 0, 3, bytes);
            return;
        }

        if (midiOutEventListBlock != nullptr) {
            MIDIEventList list{};
            list.protocol = kMIDIProtocol_1_0;
            list.numPackets = 1;
            list.packet[0].timeStamp = 0;
            list.packet[0].wordCount = 1;
            // UMP MIDI 1.0 Channel Voice message (messageType = 0x2, group = 0)
            uint32_t word = (0x20u << 24)
                          | (static_cast<uint32_t>(status) << 16)
                          | (static_cast<uint32_t>(data1) << 8)
                          | static_cast<uint32_t>(data2);
            list.packet[0].words[0] = word;
            midiOutEventListBlock(sampleTime, 0, &list);
        }
    }

    void passthroughIncomingEvents(const AURenderEvent* head,
                                   AUMIDIOutputEventBlock midiOutBlock,
                                   AUMIDIEventListBlock midiOutEventListBlock) {
        for (const AURenderEvent* ev = head; ev != nullptr; ev = ev->head.next) {
            if (ev->head.eventType == AURenderEventMIDI) {
                const AUMIDIEvent& m = ev->MIDI;
                if (m.length == 0) { continue; }
                if (midiOutBlock != nullptr) {
                    midiOutBlock(m.eventSampleTime, m.cable, m.length, m.data);
                } else if (midiOutEventListBlock != nullptr && m.length >= 2) {
                    uint8_t d2 = (m.length >= 3) ? m.data[2] : 0;
                    emitMIDI3(m.eventSampleTime, m.data[0], m.data[1], d2, nullptr, midiOutEventListBlock);
                }
            } else if (ev->head.eventType == AURenderEventMIDIEventList) {
                const AUMIDIEventList& ml = ev->MIDIEventsList;
                if (midiOutEventListBlock != nullptr) {
                    midiOutEventListBlock(ml.eventSampleTime, ml.cable, &ml.eventList);
                } else if (midiOutBlock != nullptr) {
                    const MIDIEventPacket* pkt = &ml.eventList.packet[0];
                    for (UInt32 i = 0; i < ml.eventList.numPackets; ++i) {
                        for (UInt32 w = 0; w < pkt->wordCount; ++w) {
                            uint32_t word = pkt->words[w];
                            uint8_t msgType = static_cast<uint8_t>((word >> 28) & 0x0F);
                            if (msgType == 0x2) { // MIDI 1.0 Channel Voice in UMP
                                uint8_t bytes[3] = {
                                    static_cast<uint8_t>((word >> 16) & 0xFF),
                                    static_cast<uint8_t>((word >> 8) & 0xFF),
                                    static_cast<uint8_t>(word & 0xFF)
                                };
                                midiOutBlock(ml.eventSampleTime, ml.cable, 3, bytes);
                            }
                        }
                        pkt = MIDIEventPacketNext(pkt);
                    }
                }
            }
        }
    }

    void drainAuditionQueue(int64_t bufferStartSample,
                            AUMIDIOutputEventBlock midiOutBlock,
                            AUMIDIEventListBlock midiOutEventListBlock) {
        uint32_t tail = auditionTail_.load(std::memory_order_relaxed);
        uint32_t head = auditionHead_.load(std::memory_order_acquire);
        while (tail != head) {
            const AuditionEvent& ev = auditionQueue_[tail];
            uint8_t status = static_cast<uint8_t>((ev.isNoteOn ? 0x90 : 0x80) | (ev.channel & 0x0F));
            emitMIDI3(bufferStartSample, status, ev.note, ev.isNoteOn ? ev.velocity : 0,
                      midiOutBlock, midiOutEventListBlock);
            tail = (tail + 1) & (kAuditionQueueSize - 1);
        }
        auditionTail_.store(tail, std::memory_order_release);
    }

    void flushDueNoteOffs(int64_t bufferStartSample,
                          int64_t bufferEndSample,
                          AUMIDIOutputEventBlock midiOutBlock,
                          AUMIDIEventListBlock midiOutEventListBlock) {
        if (activeNoteCount_ <= 0) { return; }
        int remaining = activeNoteCount_;
        for (int i = 0; i < kActiveNoteCapacity && remaining > 0; ++i) {
            ActiveNote& an = activeNotes_[i];
            if (an.active) {
                --remaining;
                if (an.offSampleTime < bufferEndSample) {
                    int64_t t = std::max(bufferStartSample, an.offSampleTime);
                    emitMIDI3(t, static_cast<uint8_t>(0x80 | (an.channel & 0x0F)), an.note, 0,
                              midiOutBlock, midiOutEventListBlock);
                    an.active = false;
                    --activeNoteCount_;
                }
            }
        }
    }

    void flushAllActiveNotes(int64_t sampleTime,
                             AUMIDIOutputEventBlock midiOutBlock,
                             AUMIDIEventListBlock midiOutEventListBlock) {
        if (activeNoteCount_ <= 0) { return; }
        for (int i = 0; i < kActiveNoteCapacity && activeNoteCount_ > 0; ++i) {
            ActiveNote& an = activeNotes_[i];
            if (an.active) {
                emitMIDI3(sampleTime, static_cast<uint8_t>(0x80 | (an.channel & 0x0F)), an.note, 0,
                          midiOutBlock, midiOutEventListBlock);
                an.active = false;
                --activeNoteCount_;
            }
        }
        activeNoteCount_ = 0;
    }

    void registerActiveNote(uint8_t note,
                            uint8_t channel,
                            int64_t onSampleTime,
                            int64_t offSampleTime,
                            AUMIDIOutputEventBlock midiOutBlock,
                            AUMIDIEventListBlock midiOutEventListBlock) {
        int freeSlot = -1;
        for (int i = 0; i < kActiveNoteCapacity; ++i) {
            ActiveNote& an = activeNotes_[i];
            if (an.active && an.note == note && an.channel == channel) {
                // Re-trigger same note cleanly by ending previous note right before new Note-On.
                emitMIDI3(onSampleTime, static_cast<uint8_t>(0x80 | (channel & 0x0F)), note, 0,
                          midiOutBlock, midiOutEventListBlock);
                an.offSampleTime = offSampleTime;
                return;
            }
            if (!an.active && freeSlot < 0) {
                freeSlot = i;
            }
        }
        if (freeSlot >= 0) {
            activeNotes_[freeSlot] = ActiveNote{ note, channel, offSampleTime, true };
            ++activeNoteCount_;
        }
    }

    void triggerRange(const TimelineBuffer& tl,
                      double rangeStart,
                      double rangeEnd,
                      double originBeat,
                      int64_t originSample,
                      double samplesPerBeat,
                      AUMIDIOutputEventBlock midiOutBlock,
                      AUMIDIEventListBlock midiOutEventListBlock) {
        // Binary search for first event with beatPosition >= rangeStart
        int lo = 0;
        int hi = tl.count;
        while (lo < hi) {
            int mid = (lo + hi) >> 1;
            if (tl.events[mid].beatPosition < rangeStart) {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }

        uint32_t hitMask = 0;
        for (int i = lo; i < tl.count; ++i) {
            const DrumXYMIDIEvent& ev = tl.events[i];
            if (ev.beatPosition >= rangeEnd) {
                break;
            }
            double offsetBeats = ev.beatPosition - originBeat;
            if (offsetBeats < 0.0) offsetBeats = 0.0;

            int64_t noteOnSample = originSample + static_cast<int64_t>(std::llround(offsetBeats * samplesPerBeat));
            int64_t durSamples = std::max<int64_t>(64, static_cast<int64_t>(std::llround(ev.durationBeats * samplesPerBeat)));
            int64_t noteOffSample = noteOnSample + durSamples;

            uint8_t note = static_cast<uint8_t>(ev.note & 0x7F);
            uint8_t vel = static_cast<uint8_t>(std::max<int>(1, std::min<int>(127, ev.velocity)));
            uint8_t ch = static_cast<uint8_t>(ev.channel & 0x0F);

            registerActiveNote(note, ch, noteOnSample, noteOffSample, midiOutBlock, midiOutEventListBlock);
            emitMIDI3(noteOnSample, static_cast<uint8_t>(0x90 | ch), note, vel,
                      midiOutBlock, midiOutEventListBlock);

            if (ev.partIndex < 32) {
                hitMask |= (1u << ev.partIndex);
            }
        }

        if (hitMask != 0) {
            uiActivePartMask_.fetch_or(hitMask, std::memory_order_relaxed);
        }
    }

    TimelineBuffer buffers_[3];
    std::atomic<int> publishedIndex_{0};
    std::atomic<int> audioReadIndex_{0};

    std::atomic<bool> drummerEnabled_{true};
    double sampleRate_ = 48000.0;
    bool wasPlaying_ = false;
    bool wasDrummerEnabled_ = true;
    bool hasLastBeat_ = false;
    double lastBeatEnd_ = 0.0;

    ActiveNote activeNotes_[kActiveNoteCapacity];
    int activeNoteCount_ = 0;

    AuditionEvent auditionQueue_[kAuditionQueueSize];
    std::atomic<uint32_t> auditionHead_{0};
    std::atomic<uint32_t> auditionTail_{0};

    std::atomic<double> uiCurrentBeat_{0.0};
    std::atomic<double> uiLoopBeat_{0.0};
    std::atomic<double> uiTempo_{120.0};
    std::atomic<int32_t> uiCurrentStep_{0};
    std::atomic<int32_t> uiCurrentBar_{0};
    std::atomic<uint32_t> uiActivePartMask_{0};
    std::atomic<bool> uiIsPlaying_{false};
};

} // namespace DrumXY
