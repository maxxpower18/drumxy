#ifndef DrumXYAudioUnit_h
#define DrumXYAudioUnit_h

#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <stdint.h>
#import <stdbool.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(AUParameterAddress, DrumXYParamAddress) {
    DrumXYParamDrummerEnabled NS_SWIFT_NAME(drummerEnabled) = 0,
    DrumXYParamXYComplexity   NS_SWIFT_NAME(xyComplexity)   = 1,
    DrumXYParamXYIntensity    NS_SWIFT_NAME(xyIntensity)    = 2,
    DrumXYParamHumanize       NS_SWIFT_NAME(humanize)       = 3,
    DrumXYParamSwing          NS_SWIFT_NAME(swing)          = 4,
    DrumXYParamFillAmount     NS_SWIFT_NAME(fillAmount)     = 5,
    DrumXYParamFillComplexity NS_SWIFT_NAME(fillComplexity) = 6,
    DrumXYParamGhostNotes     NS_SWIFT_NAME(ghostNotes)     = 7,
    DrumXYParamActiveSlot     NS_SWIFT_NAME(activeSlot)     = 8,
    DrumXYParamSongMode       NS_SWIFT_NAME(songMode)       = 9
};

typedef struct {
    double beatPosition;
    double durationBeats;
    uint8_t note;
    uint8_t velocity;
    uint8_t channel;
    uint8_t partIndex;
} DrumXYMIDIEvent;

typedef struct {
    double currentBeat;
    double loopBeat;
    double tempo;
    int32_t currentStep;
    int32_t currentBar;
    uint32_t activePartMask;
    bool isPlaying;
} DrumXYTransportSnapshot;

@interface DrumXYAudioUnit : AUAudioUnit

@property (nonatomic, copy, nullable) void (^onHostParameterChange)(AUParameterAddress address, AUValue value);
@property (nonatomic, copy, nullable) void (^onStateRestored)(NSData *jsonData);
@property (nonatomic, copy, nullable) NSData * _Nullable (^onStateRequested)(void);

/// Lock-free update of the compiled timeline (Pattern Mode 8-bar loop or Song Mode full timeline).
- (void)updateTimelineEvents:(const DrumXYMIDIEvent * _Nullable)events
                       count:(NSInteger)count
             loopLengthBeats:(double)loopLengthBeats
                 loopEnabled:(BOOL)loopEnabled;

/// Toggle drummer output on/off (incoming DAW timeline MIDI always passes through).
- (void)setDrummerEnabled:(BOOL)enabled;

/// Queue an audition Note-On or Note-Off from the Kit Map page (works even when transport is stopped).
- (void)sendAuditionNote:(uint8_t)note
                velocity:(uint8_t)velocity
                 channel:(uint8_t)channel
                isNoteOn:(BOOL)isNoteOn;

/// Read current transport beat, tempo, active step, and recently hit kit parts (wait-free).
- (DrumXYTransportSnapshot)transportSnapshot;

/// Sync an AU parameter silently from UI without re-triggering host callback loop.
- (void)setParameterValue:(AUValue)value forAddress:(AUParameterAddress)address;

@end

NS_ASSUME_NONNULL_END

#endif /* DrumXYAudioUnit_h */
