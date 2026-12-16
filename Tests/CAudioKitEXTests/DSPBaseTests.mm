#import <XCTest/XCTest.h>
#import "DSPBase.h"
#include <algorithm>

namespace {
struct Effect : DSPBase {
    using DSPBase::DSPBase;
    using DSPBase::inputBufferLists;

    float level = 1;

    void process(FrameRange range) override {
        for (auto frame : range) outputSample(0, frame) = level;
    }

    void startRamp(const AUParameterEvent& event) override {
        level = event.value;
        setBypassDSP(this, !getBypassDSP(this));
    }
};

struct PreparedEffect : Effect {
    double preparedAt = 0;
    unsigned resets = 0;
    AUAudioFrameCount requested = 2;

    void reset() override { requestReset(); }

    AUAudioFrameCount prepareInput(AUAudioFrameCount frames, double sampleTime, unsigned state) override {
        preparedAt = sampleTime;
        if (state & resetPending) ++resets;
        if (!(state & started)) return frames;
        return std::min(requested, inputBufferLists[0].frameCapacity);
    }
};

struct Buffer {
    float samples[4] = {};
    AudioBufferList list = {1, {{1, sizeof(samples), samples}}};
};

struct Render {
    Effect& dsp;
    Buffer input, output;
    AudioTimeStamp time = {};

    explicit Render(Effect& effect) : dsp(effect) {
        dsp.init(1, 48000);
        if (dsp.getInputBusCount() && !dsp.bCanProcessInPlace) setBufferDSP(&dsp, &input.list, 0, 4);
        time.mSampleTime = 100.25;
        time.mFlags = kAudioTimeStampSampleTimeValid;
    }

    AUAudioUnitStatus run(AURenderPullInputBlock pull, const AURenderEvent* event = nullptr) {
        AudioUnitRenderActionFlags flags = 0;
        return dsp.internalRenderBlock()(&flags, &time, 4, 0, &output.list, event, pull);
    }
};
}

@interface DSPBaseTests : XCTestCase
@end

@implementation DSPBaseTests

- (void)testVariableInputKeepsPlaybackDecisionDuringPull {
    PreparedEffect effect;
    Render render(effect);
    DSPRef dsp = &effect;
    __block AUAudioFrameCount pulled = 0;
    AURenderPullInputBlock toggle = ^(AudioUnitRenderActionFlags*, const AudioTimeStamp*,
                                     AUAudioFrameCount count, NSInteger, AudioBufferList* data) {
        pulled = count;
        std::fill_n((float*)data->mBuffers[0].mData, count, 0.5f);
        setBypassDSP(dsp, !getBypassDSP(dsp));
        return OSStatus(noErr);
    };

    XCTAssertEqual(render.run(toggle), noErr);
    XCTAssertEqual(pulled, 2u);
    for (auto sample : render.output.samples) XCTAssertEqual(sample, 1.f);
    resetDSP(dsp);
    XCTAssertTrue(getBypassDSP(dsp));
    XCTAssertEqual(render.run(toggle), noErr);
    XCTAssertEqual(pulled, 4u);
    for (auto sample : render.output.samples) XCTAssertEqual(sample, 0.5f);
    XCTAssertEqual(effect.resets, 1u);
    XCTAssertFalse(getBypassDSP(dsp));
}

- (void)testImmediateRestartKeepsResetPendingExactlyOnce {
    PreparedEffect effect;
    Render render(effect);
    DSPRef dsp = &effect;
    __block unsigned pulls = 0;
    AURenderPullInputBlock pull = ^(AudioUnitRenderActionFlags*, const AudioTimeStamp*,
                                   AUAudioFrameCount count, NSInteger, AudioBufferList*) {
        XCTAssertEqual(count, 2u);
        if (++pulls == 1) {
            setBypassDSP(dsp, true);
            resetDSP(dsp);
            setBypassDSP(dsp, false);
        }
        return OSStatus(noErr);
    };
    XCTAssertEqual(render.run(pull), noErr);
    XCTAssertEqual(effect.resets, 0u);
    XCTAssertEqual(render.run(pull), noErr);
    XCTAssertEqual(effect.resets, 1u);
    XCTAssertEqual(render.run(pull), noErr);
    XCTAssertEqual(effect.resets, 1u);
    XCTAssertEqual(pulls, 3u);
}

- (void)testPullRecordsRequestAndFailureEvenWhenBufferSizeChanges {
    PreparedEffect effect;
    Render render(effect);
    effect.requested = 6;
    __block unsigned calls = 0;
    AURenderPullInputBlock pull = ^(AudioUnitRenderActionFlags*, const AudioTimeStamp*,
                                   AUAudioFrameCount count, NSInteger, AudioBufferList* data) {
        ++calls;
        XCTAssertEqual(data->mBuffers[0].mDataByteSize, count * sizeof(float));
        data->mBuffers[0].mDataByteSize = 0;
        return OSStatus(count ? kAudio_ParamError : noErr);
    };
    XCTAssertEqual(render.run(pull), noErr);
    XCTAssertEqual(effect.preparedAt, 100.25);
    const auto& input = effect.inputBufferLists[0];
    XCTAssertEqual(input.requestedFrameCount, 4u);
    XCTAssertEqual(input.pullStatus, kAudio_ParamError);

    effect.requested = 0;
    XCTAssertEqual(render.run(pull), noErr);
    XCTAssertEqual(calls, 2u);
    XCTAssertEqual(input.requestedFrameCount, 0u);
    XCTAssertEqual(input.pullStatus, noErr);
}

- (void)testSeparateBusesKeepTheirOwnPullResults {
    Effect effect(2);
    Render render(effect);
    float samples[8] = {};
    AudioBufferList other = {1, {{1, sizeof(samples), samples}}};
    setBufferDSP(&effect, &other, 1, 8);
    AURenderPullInputBlock pull = ^(AudioUnitRenderActionFlags*, const AudioTimeStamp*,
                                   AUAudioFrameCount, NSInteger bus, AudioBufferList*) {
        return OSStatus(bus == 0 ? kAudio_ParamError : noErr);
    };
    XCTAssertEqual(render.run(pull), noErr);
    XCTAssertEqual(effect.inputBufferLists[0].buffer, &render.input.list);
    XCTAssertEqual(effect.inputBufferLists[0].frameCapacity, 4u);
    XCTAssertEqual(effect.inputBufferLists[0].requestedFrameCount, 4u);
    XCTAssertEqual(effect.inputBufferLists[0].pullStatus, kAudio_ParamError);
    XCTAssertEqual(effect.inputBufferLists[1].buffer, &other);
    XCTAssertEqual(effect.inputBufferLists[1].frameCapacity, 8u);
    XCTAssertEqual(effect.inputBufferLists[1].requestedFrameCount, 4u);
    XCTAssertEqual(effect.inputBufferLists[1].pullStatus, noErr);
}

- (void)testInPlaceEffectAppliesParameterAtEventAndBypassOnNextRender {
    Effect effect(1, true);
    Render render(effect);
    AURenderEvent event = {};
    event.head.eventType = AURenderEventParameter;
    event.head.eventSampleTime = 102;
    event.parameter.value = 0.25f;
    AURenderPullInputBlock pull = ^(AudioUnitRenderActionFlags*, const AudioTimeStamp*,
                                   AUAudioFrameCount count, NSInteger, AudioBufferList* data) {
        std::fill_n((float*)data->mBuffers[0].mData, count, 0.5f);
        return OSStatus(noErr);
    };
    XCTAssertEqual(render.run(pull, &event), noErr);
    XCTAssertEqual(effect.inputBufferLists[0].buffer, &render.output.list);
    XCTAssertEqual(effect.inputBufferLists[0].requestedFrameCount, 4u);
    XCTAssertEqual(render.output.samples[0], 1.f);
    XCTAssertEqual(render.output.samples[1], 1.f);
    XCTAssertEqual(render.output.samples[2], 0.25f);
    XCTAssertEqual(render.output.samples[3], 0.25f);

    render.time.mSampleTime += 4;
    XCTAssertEqual(render.run(pull), noErr);
    for (auto sample : render.output.samples) XCTAssertEqual(sample, 0.5f);
}
@end
