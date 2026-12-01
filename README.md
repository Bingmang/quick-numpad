# QuickNumpad

[简体中文](README_CN.md) · [Try the interactive demo](https://bingmang.github.io/quick-numpad/) · [Download for macOS](https://github.com/Bingmang/quick-numpad/releases/latest)

QuickNumpad turns part of your MacBook keyboard into a number pad while you hold **left Option (⌥)**. Keep your right hand on the letter keys while entering prices, order numbers, or a column of figures. Release Option to go back to typing.

## Try it

Open the [browser demo (Chinese)](https://bingmang.github.io/quick-numpad/), complete or skip the welcome guide, then click the practice field. The demo simulates permission prompts and only handles keys inside the page. You can also download and open the [standalone HTML](prototype/index.html) locally.

With the default layout, hold **left ⌥** and press `H J K` for `456`, or `Y U I` for `789`.

```text
Y U I   →   7 8 9
H J K   →   4 5 6
N M ,   →   1 2 3
Space   →   0
```

To enter `149.50`, hold **left ⌥** and press `N H I . J Space`. The `.` key enters a decimal point, and Return sends keypad Enter.

## Install

Requires **macOS 13 Ventura or later**. One DMG supports Apple silicon and Intel Macs.

1. Download the `.dmg` from the [latest release](https://github.com/Bingmang/quick-numpad/releases/latest).
2. Open the disk image and drag **QuickNumpad** into **Applications**. Launch it from there.
3. Follow the welcome guide to grant **System Settings → Privacy & Security → Accessibility** access. If QuickNumpad asks for Input Monitoring, enable it there as well. QuickNumpad lives in the menu bar.

The release uses ad hoc signing and has yet to be notarized by Apple. If macOS blocks the first launch, check **System Settings → Privacy & Security** for **Open Anyway** after the launch attempt. [Apple’s guide to opening an app from an unidentified developer](https://support.apple.com/guide/mac-help/mh40616/mac)

## Make it yours

- **Remap the digits.** Open the QuickNumpad menu bar icon and choose **Settings (设置) → Layout (键位)**. Choose a J, K, or left-hand D layout, or click any digit and press the key you want to assign.
- **Change the trigger.** Choose a modifier in **Trigger (触发方式)**. New configurations use left Option. Existing installations can select it there.
- **Enter a long list.** Enable lock mode in **Trigger (触发方式)**. Double-tap the trigger or press `Control–Option–N` to lock, and press `Esc` to exit.
- **Pause in selected apps.** Add them under **General (通用)**. You can also turn off the key overlay or enable launch at login there.

QuickNumpad uses physical key positions and sends keypad key codes by default. You can switch to standard number-row output under **Layout (键位)**. Keyboard events are processed locally. The app does not log keystrokes or send them over the network.

## Build from source

Use Xcode or Xcode Command Line Tools with Swift 6.

```sh
git clone https://github.com/Bingmang/quick-numpad.git
cd quick-numpad
swift test
./scripts/build-dmg.sh
```

The DMG appears in `dist/`. To build just the app, run `./scripts/build-app.sh` and open `dist/QuickNumpad.app`.

[Product design (Chinese)](docs/design.md)

## License

Copyright © 2026 Bingmang. You may install and use QuickNumpad, read the source, and make private modifications. Redistribution, resale, and publication of modified versions require written permission, subject to the rights described in the license. [QuickNumpad License](LICENSE)
