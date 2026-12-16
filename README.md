# HeadsUp

[![CI](https://github.com/Cagridgnn/HeadsUp/actions/workflows/ci.yml/badge.svg)](https://github.com/Cagridgnn/HeadsUp/actions/workflows/ci.yml)

A macOS menu bar app that warns you when you slouch, using AirPods head tracking.

The interface is in Turkish.

## Features

- Calibration: sit up straight and click "Bu doğru duruşum". HeadsUp saves your head angle as the baseline.
- A notification when your head stays more than the limit below that baseline for 20 seconds. The default limit is 10°, and a slider sets it from 4° to 25°.
- The menu bar icon is green when you sit upright and orange when you slouch.
- Minutes spent slouching today, plus a chart of the last 7 days.
- Tracking pauses when you take the AirPods out or they disconnect.

HeadsUp only sees how far your head tilts, not your back. If you slouch while your eyes stay on the screen, your head moves only a little, so lower the limit if warnings come too late.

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
