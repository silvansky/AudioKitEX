<div align=center>
<img src="https://github.com/AudioKit/Cookbook/raw/main/Cookbook/Cookbook/Assets.xcassets/audiokit-icon.imageset/audiokit-icon.png" width="20%"/>

# AudioKitEX

[![Build Status](https://github.com/AudioKit/AudioKitEX/workflows/CI/badge.svg)](https://github.com/AudioKit/AudioKitEX/actions?query=workflow%3ACI)
[![License](https://img.shields.io/github/license/AudioKit/AudioKitEX)](https://github.com/AudioKit/AudioKitEX/blob/main/LICENSE)
[![Swift Compatibility](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FAudioKit%2FAudioKit%2Fbadge%3Ftype%3Dswift-versions&label=)](https://swiftpackageindex.com/AudioKit/AudioKit)
[![Platform Compatibility](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FAudioKit%2FAudioKit%2Fbadge%3Ftype%3Dplatforms&label=)](https://swiftpackageindex.com/AudioKit/AudioKit)
[![Reviewed by Hound](https://img.shields.io/badge/Reviewed_by-Hound-8E64B0.svg)](https://houndci.com)
[![Twitter Follow](https://img.shields.io/twitter/follow/AudioKitPro.svg?style=social)](https://twitter.com/AudioKitPro)

</div>

This extension to AudioKit contains all of the AudioKit features that rely on C/C++ DSP.

## Documentation

The documentation appears in the [AudioKit.io website](https://www.audiokit.io/AudioKitEX/documentation/audiokitex)

## Examples

See the [AudioKit Cookbook](https://github.com/AudioKit/Cookbook/) for examples.

## Installation

Install with Swift Package Manager.

## Migrating custom DSP kernels

Rebuild all C++ consumers together. The layout and virtual methods of `DSPBase` have changed.

- Replace `framesToPull` with `prepareInput(outputFrames, sampleTime, state)` and return the input frame count. The sample time is the original Core Audio timestamp in frames.
- All kernels use the playback state captured at render entry. Bypass changes during a pull or an event take effect on the next render. Parameter and MIDI events still run at their scheduled sample positions.
- Use `state & started` when sizing input. Bypass needs the full output frame count. If your kernel defers a reset with `requestReset()`, handle `state & resetPending` before sizing, including during bypass. Use `isStarted()` and `setBypassed()` for independent playback access.
- Pass the allocated frame capacity as the final argument to `setBufferDSP` or `setBuffer`. A kernel requesting a variable number of frames must limit the request to its allocated input capacity. In-place kernels still request the output frame count.
- Use `inputBufferLists[bus].buffer` for the borrowed buffer. After a pull, `requestedFrameCount` and `pullStatus` describe that operation. They do not measure frames supplied or indicate a fresh pull when no pull block ran.
