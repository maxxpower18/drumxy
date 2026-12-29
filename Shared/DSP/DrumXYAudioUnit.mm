#import "DrumXYAudioUnit.h"
#import "DrumXYDSPKernel.hpp"
#include <memory>

static NSString * const kDrumXYStateKey = @"DrumXYStateJSON";

@implementation DrumXYAudioUnit {
    AUAudioUnitBusArray *_inputBusArray;
    AUAudioUnitBusArray *_outputBusArray;
    AUParameterTree *_parameterTree;
    std::shared_ptr<DrumXY::DSPKernel> _kernel;
    std::atomic<float> _paramValues[16];

    AUMIDIOutputEventBlock _midiOutputBlock;
    AUMIDIEventListBlock _midiOutputEventListBlock;
    AUHostMusicalContextBlock _musicalContextBlock;
    AUHostTransportStateBlock _transportStateBlock;
    BOOL _suppressHostCallback;
}

- (instancetype)initWithComponentDescription:(AudioComponentDescription)componentDescription
                                     options:(AudioComponentInstantiationOptions)options
                                       error:(NSError **)outError {
    self = [super initWithComponentDescription:componentDescription options:options error:outError];
    if (!self) {
        return nil;
    }

    _kernel = std::make_shared<DrumXY::DSPKernel>();
    _suppressHostCallback = NO;

    // Provide 1 silent stereo dummy output bus for universal host sample-rate discovery and auval compliance
    // while keeping 0 audio input busses (pure AUv3 MIDI Processor: aumi).
    AVAudioFormat *defaultFormat = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000.0 channels:2];
    AUAudioUnitBus *outputBus = [[AUAudioUnitBus alloc] initWithFormat:defaultFormat error:outError];
    if (!outputBus) {
        return nil;
    }

    _inputBusArray = [[AUAudioUnitBusArray alloc] initWithAudioUnit:self
                                                            busType:AUAudioUnitBusTypeInput
                                                             busses:@[]];
    _outputBusArray = [[AUAudioUnitBusArray alloc] initWithAudioUnit:self
                                                             busType:AUAudioUnitBusTypeOutput
                                                              busses:@[outputBus]];

    [self setupParameterTree];
    self.maximumFramesToRender = 4096;

    return self;
}

- (void)setupParameterTree {
    AUParameter *drummerOn = [AUParameterTree createParameterWithIdentifier:@"drummerEnabled"
                                                                       name:@"Drummer"
                                                                    address:DrumXYParamDrummerEnabled
                                                                        min:0.0f
                                                                        max:1.0f
                                                                       unit:kAudioUnitParameterUnit_Boolean
                                                                   unitName:nil
                                                                      flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                               valueStrings:nil
                                                        dependentParameters:nil];
    drummerOn.value = 1.0f;

    AUParameter *xyX = [AUParameterTree createParameterWithIdentifier:@"xyComplexity"
                                                                 name:@"Complexity (X)"
                                                              address:DrumXYParamXYComplexity
                                                                  min:0.0f
                                                                  max:1.0f
                                                                 unit:kAudioUnitParameterUnit_Generic
                                                             unitName:nil
                                                                flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                         valueStrings:nil
                                                  dependentParameters:nil];
    xyX.value = 0.5f;

    AUParameter *xyY = [AUParameterTree createParameterWithIdentifier:@"xyIntensity"
                                                                 name:@"Intensity (Y)"
                                                              address:DrumXYParamXYIntensity
                                                                  min:0.0f
                                                                  max:1.0f
                                                                 unit:kAudioUnitParameterUnit_Generic
                                                             unitName:nil
                                                                flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                         valueStrings:nil
                                                  dependentParameters:nil];
    xyY.value = 0.6f;

    AUParameter *humanize = [AUParameterTree createParameterWithIdentifier:@"humanize"
                                                                      name:@"Humanize"
                                                                   address:DrumXYParamHumanize
                                                                       min:0.0f
                                                                       max:1.0f
                                                                      unit:kAudioUnitParameterUnit_Generic
                                                                  unitName:nil
                                                                     flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                              valueStrings:nil
                                                       dependentParameters:nil];
    humanize.value = 0.35f;

    AUParameter *swing = [AUParameterTree createParameterWithIdentifier:@"swing"
                                                                   name:@"Swing"
                                                                address:DrumXYParamSwing
                                                                    min:0.0f
                                                                    max:1.0f
                                                                   unit:kAudioUnitParameterUnit_Generic
                                                               unitName:nil
                                                                  flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                           valueStrings:nil
                                                    dependentParameters:nil];
    swing.value = 0.0f;

    AUParameter *fillAmount = [AUParameterTree createParameterWithIdentifier:@"fillAmount"
                                                                        name:@"Fill Amount"
                                                                     address:DrumXYParamFillAmount
                                                                         min:0.0f
                                                                         max:1.0f
                                                                        unit:kAudioUnitParameterUnit_Generic
                                                                    unitName:nil
                                                                       flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                                valueStrings:nil
                                                         dependentParameters:nil];
    fillAmount.value = 0.35f;

    AUParameter *fillComplexity = [AUParameterTree createParameterWithIdentifier:@"fillComplexity"
                                                                            name:@"Fill Complexity"
                                                                         address:DrumXYParamFillComplexity
                                                                             min:0.0f
                                                                             max:1.0f
                                                                            unit:kAudioUnitParameterUnit_Generic
                                                                        unitName:nil
                                                                           flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                                    valueStrings:nil
                                                             dependentParameters:nil];
    fillComplexity.value = 0.4f;

    AUParameter *ghostNotes = [AUParameterTree createParameterWithIdentifier:@"ghostNotes"
                                                                        name:@"Ghost Notes"
                                                                     address:DrumXYParamGhostNotes
                                                                         min:0.0f
                                                                         max:1.0f
                                                                        unit:kAudioUnitParameterUnit_Generic
                                                                    unitName:nil
                                                                       flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                                valueStrings:nil
                                                         dependentParameters:nil];
    ghostNotes.value = 0.3f;

    AUParameter *activeSlot = [AUParameterTree createParameterWithIdentifier:@"activeSlot"
                                                                        name:@"Pattern Slot"
                                                                     address:DrumXYParamActiveSlot
                                                                         min:0.0f
                                                                         max:19.0f
                                                                        unit:kAudioUnitParameterUnit_Indexed
                                                                    unitName:nil
                                                                       flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                                valueStrings:nil
                                                         dependentParameters:nil];
    activeSlot.value = 0.0f;

    AUParameter *songMode = [AUParameterTree createParameterWithIdentifier:@"songMode"
                                                                      name:@"Song Mode"
                                                                   address:DrumXYParamSongMode
                                                                       min:0.0f
                                                                       max:1.0f
                                                                      unit:kAudioUnitParameterUnit_Boolean
                                                                  unitName:nil
                                                                     flags:kAudioUnitParameterFlag_IsReadable | kAudioUnitParameterFlag_IsWritable
                                                              valueStrings:nil
                                                       dependentParameters:nil];
    songMode.value = 0.0f;

    _parameterTree = [AUParameterTree createTreeWithChildren:@[
        drummerOn, xyX, xyY, humanize, swing, fillAmount, fillComplexity, ghostNotes, activeSlot, songMode
    ]];

    _paramValues[DrumXYParamDrummerEnabled].store(1.0f, std::memory_order_relaxed);
    _paramValues[DrumXYParamXYComplexity].store(0.5f, std::memory_order_relaxed);
    _paramValues[DrumXYParamXYIntensity].store(0.6f, std::memory_order_relaxed);
    _paramValues[DrumXYParamHumanize].store(0.35f, std::memory_order_relaxed);
    _paramValues[DrumXYParamSwing].store(0.0f, std::memory_order_relaxed);
    _paramValues[DrumXYParamFillAmount].store(0.35f, std::memory_order_relaxed);
    _paramValues[DrumXYParamFillComplexity].store(0.4f, std::memory_order_relaxed);
    _paramValues[DrumXYParamGhostNotes].store(0.3f, std::memory_order_relaxed);
    _paramValues[DrumXYParamActiveSlot].store(0.0f, std::memory_order_relaxed);
    _paramValues[DrumXYParamSongMode].store(0.0f, std::memory_order_relaxed);

    __weak DrumXYAudioUnit *weakSelf = self;
    _parameterTree.implementorValueObserver = ^(AUParameter *param, AUValue value) {
        DrumXYAudioUnit *strongSelf = weakSelf;
        if (!strongSelf) return;

        if (param.address < 16) {
            strongSelf->_paramValues[param.address].store(value, std::memory_order_relaxed);
        }

        if (param.address == DrumXYParamDrummerEnabled) {
            strongSelf->_kernel->setDrummerEnabled(value >= 0.5f);
        }

        if (!strongSelf->_suppressHostCallback && strongSelf.onHostParameterChange != nil) {
            AUParameterAddress addr = param.address;
            dispatch_async(dispatch_get_main_queue(), ^{
                DrumXYAudioUnit *s = weakSelf;
                if (s && s.onHostParameterChange) {
                    s.onHostParameterChange(addr, value);
                }
            });
        }
    };

    // Never call param.value inside implementorValueProvider (that recurses infinitely!).
    _parameterTree.implementorValueProvider = ^AUValue(AUParameter *param) {
        DrumXYAudioUnit *strongSelf = weakSelf;
        if (!strongSelf || param.address >= 16) {
            return 0.0f;
        }
        return strongSelf->_paramValues[param.address].load(std::memory_order_relaxed);
    };
}

#pragma mark - AUAudioUnit Properties

- (NSString *)audioUnitShortName {
    return @"DrumXY";
}

- (AUAudioUnitBusArray *)inputBusses {
    return _inputBusArray;
}

- (AUAudioUnitBusArray *)outputBusses {
    return _outputBusArray;
}

- (AUParameterTree *)parameterTree {
    return _parameterTree;
}

- (NSArray<NSString *> *)MIDIOutputNames {
    return @[@"DrumXY MIDI Out"];
}

- (NSInteger)virtualMIDICableCount {
    return 1;
}

- (BOOL)canProcessInPlace {
    return YES;
}

- (BOOL)supportsUserPresets {
    return YES;
}

#pragma mark - Render Resources & Real-Time Render Block

- (BOOL)allocateRenderResourcesAndReturnError:(NSError **)outError {
    if (![super allocateRenderResourcesAndReturnError:outError]) {
        return NO;
    }

    if (_outputBusArray.count > 0) {
        double sr = _outputBusArray[0].format.sampleRate;
        _kernel->setSampleRate(sr);
    }

    _midiOutputBlock = self.MIDIOutputEventBlock;
    if (@available(iOS 15.0, *)) {
        _midiOutputEventListBlock = self.MIDIOutputEventListBlock;
    } else {
        _midiOutputEventListBlock = nil;
    }
    _musicalContextBlock = self.musicalContextBlock;
    _transportStateBlock = self.transportStateBlock;
    _kernel->resetRenderState();

    return YES;
}

- (void)deallocateRenderResources {
    _midiOutputBlock = nil;
    _midiOutputEventListBlock = nil;
    _musicalContextBlock = nil;
    _transportStateBlock = nil;
    _kernel->resetRenderState();
    [super deallocateRenderResources];
}

- (AUInternalRenderBlock)internalRenderBlock {
    std::shared_ptr<DrumXY::DSPKernel> kernel = _kernel;
    __unsafe_unretained DrumXYAudioUnit *au = self;

    return ^AUAudioUnitStatus(AudioUnitRenderActionFlags *actionFlags,
                              const AudioTimeStamp *timestamp,
                              AVAudioFrameCount frameCount,
                              NSInteger outputBusNumber,
                              AudioBufferList *outputData,
                              const AURenderEvent *realtimeEventListHead,
                              AURenderPullInputBlock pullInputBlock) {
        // Silence dummy output audio buffers if host provides them.
        if (outputData != nullptr) {
            for (UInt32 i = 0; i < outputData->mNumberBuffers; ++i) {
                if (outputData->mBuffers[i].mData != nullptr && outputData->mBuffers[i].mDataByteSize > 0) {
                    std::memset(outputData->mBuffers[i].mData, 0, outputData->mBuffers[i].mDataByteSize);
                }
            }
        }
        if (actionFlags != nullptr) {
            *actionFlags |= kAudioUnitRenderAction_OutputIsSilence;
        }

        // Capture cached host blocks safely without Obj-C message dispatch.
        AUMIDIOutputEventBlock midiOut = au->_midiOutputBlock;
        AUMIDIEventListBlock midiOutList = au->_midiOutputEventListBlock;
        AUHostMusicalContextBlock musicalCtx = au->_musicalContextBlock;
        AUHostTransportStateBlock transportCtx = au->_transportStateBlock;

        kernel->process(timestamp,
                        frameCount,
                        realtimeEventListHead,
                        musicalCtx,
                        transportCtx,
                        midiOut,
                        midiOutList);

        return noErr;
    };
}

#pragma mark - State Persistence (fullState)

- (NSDictionary<NSString *, id> *)fullState {
    NSMutableDictionary<NSString *, id> *state = [NSMutableDictionary dictionaryWithDictionary:[super fullState] ?: @{}];
    if (self.onStateRequested != nil) {
        NSData *jsonData = self.onStateRequested();
        if (jsonData != nil) {
            state[kDrumXYStateKey] = jsonData;
        }
    }
    return state;
}

- (void)setFullState:(NSDictionary<NSString *, id> *)fullState {
    [super setFullState:fullState];
    id raw = fullState[kDrumXYStateKey];
    if ([raw isKindOfClass:[NSData class]] && self.onStateRestored != nil) {
        NSData *data = (NSData *)raw;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.onStateRestored != nil) {
                self.onStateRestored(data);
            }
        });
    }
}

#pragma mark - Public Swift Bridge Methods

- (void)updateTimelineEvents:(const DrumXYMIDIEvent *)events
                       count:(NSInteger)count
             loopLengthBeats:(double)loopLengthBeats
                 loopEnabled:(BOOL)loopEnabled {
    _kernel->publishTimeline(events, static_cast<int>(count), loopLengthBeats, loopEnabled ? true : false);
}

- (void)setDrummerEnabled:(BOOL)enabled {
    _kernel->setDrummerEnabled(enabled ? true : false);
    [self setParameterValue:(enabled ? 1.0f : 0.0f) forAddress:DrumXYParamDrummerEnabled];
}

- (void)sendAuditionNote:(uint8_t)note
                velocity:(uint8_t)velocity
                 channel:(uint8_t)channel
                isNoteOn:(BOOL)isNoteOn {
    _kernel->enqueueAudition(note, velocity, channel, isNoteOn ? true : false);
}

- (DrumXYTransportSnapshot)transportSnapshot {
    return _kernel->getTransportSnapshot();
}

- (void)setParameterValue:(AUValue)value forAddress:(AUParameterAddress)address {
    if (address < 16) {
        _paramValues[address].store(value, std::memory_order_relaxed);
    }
    AUParameter *param = [_parameterTree parameterWithAddress:address];
    if (param != nil) {
        _suppressHostCallback = YES;
        param.value = value;
        _suppressHostCallback = NO;
    }
}

@end
