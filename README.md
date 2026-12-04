# WaveGen

A lightweight portable expression-based wave generator for Windows x86, developed using Pascal (Delphi 7).

## Features

* Portable application
* No external DLL or framework required
* Sound generation from mathematical expressions
* Built-in presets (bass, drums, pluck, noise, nature sounds, and more)
* Preset manager with adjustable parameters
* Real-time preview playback
* Waveform visualization with clipping indicator
* Built-in audio effects:
  * Reverb
  * Delay
  * Reverse
* WAV export (PCM 16-bit, mono or stereo)

## Supported Formats

### Input

* Mathematical expression (text), with user constants `x`, `y`, `f`

### Playback

* Preview of the generated sound (PCM 16-bit, mono or stereo)

### Export / Conversion

* WAV — Waveform Audio Format (PCM 16-bit, mono or stereo)

### Limits

* Duration: 0.01 – 600 seconds
* Sample rate: 8000 – 192000 Hz

## Waveform Preview

* Min/max waveform per pixel column
* Time axis (seconds) and amplitude grid (+1, +0.5, 0, -0.5, -1)
* Info line: duration, sample rate, mono/stereo, and peak level
* Clipped sections highlighted in red
* Updated on every Preview and Export WAV

## Audio Effects

* Reverb — Adds spatial ambience and depth to the generated sound.
* Delay — Adds repeating echoes with adjustable delay characteristics.
* Reverse — Reverses the audio playback direction.

## Expression Syntax

### Variables

`t` (time), `n` (sample index), `N` (total samples), `T` (1 / sample rate), `pi`, `x`, `y`, `f`

### Operators

`+` `-` `*` `/` `%` `^` `<` `>` `( )`

### Functions

`sin` `cos` `tan` `asin` `acos` `atan` `sinh` `cosh` `tanh` `sqrt` `abs` `sgn` `log` `ln` `exp` `db` `idb` `step` `int` `rand` `limit`

Comments start with `//`.

### Example

Sine wave with fade-in and fade-out (`f` = 110, `y` = 0.8):

```text
y*sin(2*pi*f*t)
* (1-exp(-t/0.005))
* (1-(t/(N*T))^8)
```

## System Requirements

* Windows x86
* No installation required
* No external DLLs or third-party frameworks required

## Version

### Version History

#### v1.4 — Expression Wave Generator

* Expression parser with variables, operators, and mathematical functions.
* Preset library with adjustable `x`, `y`, and `f` constants.
* Real-time preview playback.
* WAV export (mono/stereo).
* Added waveform visualization with time axis, amplitude grid, peak info, and clipping indicator.

### Version History

#### v1.4 — Expression Wave Generator

* Expression parser with mathematical functions and variables.
* Built-in preset library with adjustable parameters.
* Real-time audio preview.
* WAV export (mono/stereo).
* Waveform visualization with clipping indicator.

#### v1.5 – v1.6 — Improvements & Effects

* Updated preset manager with JSON import/export.
* Added Reverb, Delay, and Reverse effects.
* Added temporary FX preview before applying effects.
* Various improvements and bug fixes.

### Current Version

**v1.6**

## Project Summary

WaveGen is a lightweight, portable wave generator that creates sounds from mathematical expressions. It features a built-in preset library, real-time audio preview, waveform visualization, and audio effects including Reverb, Delay, and Reverse.

Generated sounds can be inspected and exported to WAV format. Designed for Windows x86, WaveGen is developed using Pascal with Delphi 7 and requires no installation, external DLLs, or third-party frameworks.

## v1.4 Preview

https://www.youtube.com/watch?v=XLeu9hyd7rg&t=4s

---

**Acex Project 2026.**
