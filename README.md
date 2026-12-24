<div align=center>
<img src="https://github.com/AudioKit/Cookbook/raw/main/Cookbook/Cookbook/Assets.xcassets/audiokit-icon.imageset/audiokit-icon.png" width="20%"/>

# AudioKitEX

[![License](https://img.shields.io/github/license/AudioKit/AudioKitEX)](https://github.com/AudioKit/AudioKitEX/blob/main/LICENSE)
[![Swift Compatibility](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FAudioKit%2FAudioKit%2Fbadge%3Ftype%3Dswift-versions&label=)](https://swiftpackageindex.com/AudioKit/AudioKit)
[![Platform Compatibility](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FAudioKit%2FAudioKit%2Fbadge%3Ftype%3Dplatforms&label=)](https://swiftpackageindex.com/AudioKit/AudioKit)
[![Reviewed by Hound](https://img.shields.io/badge/Reviewed_by-Hound-8E64B0.svg)](https://houndci.com)

</div>

This extension to AudioKit contains all of the AudioKit features that rely on C/C++ DSP.

## Documentation

The documentation appears in the [AudioKit.io website](https://www.audiokit.io/AudioKitEX/documentation/audiokitex)

## Examples

See the [AudioKit Cookbook](https://github.com/AudioKit/Cookbook/) for examples.

## Installation

Install with Swift Package Manager.

## Migrating custom DSP kernels

Rebuild C++ consumers together because the layout and virtual methods of `DSPBase` have changed. Replace direct reads of `isStarted` with `!isBypassed()` and writes with `setBypassed(!started)`. The C and Swift bypass APIs are unchanged.

Keep `framesToPull` for active input sizing. To clear buffered audio together with the input clock, call `DSPBase::reset()` from any reset override and handle the reset flag in `prepareInput(outputFrames, sampleTime, bypass, reset)`. This hook runs once per validated render before sizing, even during bypass. Its sample time is the original output timestamp in frames. Reset requests after the playback snapshot remain pending for the next render.
