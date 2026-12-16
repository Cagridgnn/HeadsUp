# HeadsUp

[![CI](https://github.com/Cagridgnn/HeadsUp/actions/workflows/ci.yml/badge.svg)](https://github.com/Cagridgnn/HeadsUp/actions/workflows/ci.yml)

A macOS menu bar app that warns you when you slouch, using AirPods head tracking.

<img src="docs/demo.gif" width="284" alt="HeadsUp menu: a green figure with the text Dik (upright) turns into an orange figure with the text Kambur (slouching) when the head drops 14° below the calibrated angle. Below are the calibrate button, the warning-limit slider and a 7-day bar chart of slouching minutes.">

<img src="docs/stats.png" width="584" alt="HeadsUp stats window: a bar chart of slouching minutes for each hour of today, worst between 16:00 and 17:00.">

The screenshots use sample data.

The interface is in English and Turkish and follows your Mac's language. To pick one for HeadsUp only, use System Settings → General → Language & Region → Applications.

## Features

- Calibration: sit up straight and click "Bu doğru duruşum". HeadsUp saves your head angle as the baseline.
- A notification when your head stays more than the limit below that baseline for 20 seconds. The default limit is 10°, and a slider sets it from 4° to 25°.
- The menu bar icon is green when you sit upright and orange when you slouch.
- Minutes spent slouching today, plus a chart of the last 7 days.
- A stats window with slouching minutes per hour for any day, and per day for the last week or month.
- No warnings when you stand up: HeadsUp only counts slouching while you use the Mac.
- Optional launch at login.
- Tracking pauses when you take the AirPods out or they disconnect.

HeadsUp only sees how far your head tilts, not your back. If you slouch while your eyes stay on the screen, your head moves only a little, so lower the limit if warnings come too late.

## Install

1. Download the latest `HeadsUp` zip from [Releases](https://github.com/Cagridgnn/HeadsUp/releases), unzip it and move `HeadsUp.app` to `Applications`.
2. Open it. The app is not notarized, so macOS blocks the first launch. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to HeadsUp.
3. Put in your AirPods, then allow motion access and notifications when asked.

Runs on Apple Silicon and Intel.

## Requirements

- macOS 14 Sonoma or later.
- AirPods that support head tracking: AirPods (3rd generation or later), AirPods Pro or AirPods Max.
- Allow motion access and notifications when asked. If notifications are off, the menu shows a warning with a button that opens Settings.

## Build from source

Requires Xcode 26 or later.

```bash
git clone https://github.com/Cagridgnn/HeadsUp.git
cd HeadsUp
xcodebuild test -scheme HeadsUp -destination 'platform=macOS'
open HeadsUp.xcodeproj
```

## License

MIT
