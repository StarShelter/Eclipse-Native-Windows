# Eclipse Native
> **Experimental Windows sideload fork:** This branch adds an iPhone companion target and an **unsigned** GitHub Actions IPA for use with third-party WatchBridge. It has **not been verified on a physical Watch**. See the [Windows guide](docs/windows-sideload.zh-CN.md). Original Mac/Xcode instructions remain below.


**English** · [简体中文](README.zh-CN.md) · [Install with an agent](.agents/skills/install-eclipse-native/SKILL.md) · [MIT](LICENSE)

Turn the Digital Crown to pull back from the edge of a planet, through three mechanical orbits, and into a spiral galaxy. Eclipse Native is a standalone SwiftUI clock for Apple Watch with optional heart rate, a breathing timer and a set of Modular complications.

![Eclipse, Orbit and Galaxy in the interactive app, with sample readings](docs/media/dials.png)

**Start with the app.** All three views and gestures live there. On the system watch face you can add a launcher or try a two-complication layout on a compatible 46 mm watch. watchOS controls when it returns to the clock. The app cannot replace the system clock permanently.

## Install

You need a Mac with full Xcode and watchOS support. The deployment target is **watchOS 11**. Development and simulator checks used Xcode 27.3. For a real watch, sign in to your own Apple Account in Xcode, pair the watch for development, enable Developer Mode on the watch and keep it unlocked. Complete any pairing or trust prompts on your devices. The app has no iPhone companion.

### Fastest with a coding agent

Give a local agent on your Mac this prompt. The [installation skill](.agents/skills/install-eclipse-native/SKILL.md) ships in this repository.

> Clone https://github.com/yranium2023/Eclipse-Native if needed. Read .agents/skills/install-eclipse-native/SKILL.md and use $install-eclipse-native to check my setup, install Eclipse Native on my paired Apple Watch and verify that it launches. Ask me to choose if several devices or signing teams match.

The agent can build, sign and deploy. Handle Apple sign-in, device trust and health permissions yourself. You choose the watch face on the watch.

### Terminal

```sh
git clone https://github.com/yranium2023/Eclipse-Native.git
cd Eclipse-Native
./Install.command --check
./Install.command
```

The check discovers the SDK, destination and signing team without installing. The [installer](scripts/install.py) uses Xcode automatic signing, which may register your app identifier and device with Apple. It reads the team from a valid Apple Development signing identity and derives a stable bundle ID. It leaves the project and network settings unchanged.

- **Preview without a watch** — run `./Install.command --simulator`. Create a 46 mm watchOS simulator in Xcode if needed. No signing team is required.
- **More than one match** — use `./Install.command --device "Watch Name" --team TEAM_ID` with an exact name or UDID and your ten-character team ID. To select a simulator, use `--simulator --device "Simulator Name"`.
- **Updating** — run `git pull --ff-only` and rerun the installer with the same team and bundle ID. If your first build used Xcode, pass `--bundle-id YOUR_EXISTING_BUNDLE_ID` to update that copy.
- **No signing identity** — in Xcode, open Settings → Accounts, select your team and create an Apple Development certificate under Manage Certificates. If the build fails, check the first error in `.build/Watch/build.log`.

### Xcode

Open [EclipseNative.xcodeproj](EclipseNative.xcodeproj), select the **EclipseNative** target and open **Signing & Capabilities**. Select your team, use a unique bundle identifier and leave automatic signing enabled. Select your watch as the run destination and press **⌘R**. For a simulator, select the simulator and run without changing signing. Development builds need to be signed again when their profile expires.

## Read the dial

| View | What moves |
| --- | --- |
| Eclipse | The left arc scrolls through seconds. The star position or illuminated surface shows watch battery. |
| Orbit | The three orbits indicate hours, minutes and seconds, from inside to outside. |
| Galaxy | The inner marker follows the calendar month and the outer marker follows the day. |

| Gesture in the app | Action |
| --- | --- |
| Turn the Crown or swipe vertically | Travel between all three views |
| Tap the screen | Switch between Star and Phase battery indicators |
| Swipe horizontally | Move the date beside or above the time |
| Double Tap with thumb and index finger, where supported | Eclipse → Orbit → Galaxy → Orbit → Eclipse |
| Long press | Open settings, including Galaxy Trail, Ripples, Meditation and Modular face |

A higher star or a brighter phase means more battery. Phase has three bands, up to 20%, 21–59% and 60% or more. The watch can round readings. The system face uses a snapshot and may lag behind. Settings follow English, Simplified Chinese or Traditional Chinese. The dial keeps its English date.

## Add Eclipse to Modular

<p align="center">
  <img src="docs/media/slot.png" width="190" alt="Open Eclipse and Time Left in the complication picker">
  <img src="docs/media/modular.gif" width="190" alt="Animated preview of the experimental Modular layout">
</p>

Long-press the system face, choose **Edit → Complications**, then select **Eclipse Native** for the slot you want. Press the Crown to save.

| Goal | Middle | Bottom left | Bottom right | Remaining slots |
| --- | --- | --- | --- | --- |
| Keep your heart graph and alarms | Keep yours | Open Eclipse | Keep yours | Keep yours |
| Full layout, left anchor | Sky · Middle | Time · Left | Off | All off, including Date |
| Full layout, right anchor | Sky · Middle | Off | Time · Right | All off, including Date |

For the full layout, start with a new **Modular** face, select **Multicolor** and turn **Background** off. Use exactly one Time slot. If the time overlaps other data, remove Time first and check the table. Tap Sky or Time to open the app. Long-press inside the app and choose **Modular face → Refresh face** to request a refresh.

**Experimental layout.** The full layout relies on undocumented ClockKit image sizing at **416 × 496 pixels**. Other screens or incompatible OS versions may show standard complications. The arc on this face tracks minutes. Animation and updates may pause while locked, dimmed or saving power. Return to the standard clock if the time looks wrong. This project is intended for personal development builds.

## Heart rate and meditation

<img src="docs/media/meditation-en.png" width="185" alt="Meditation duration and Extended Runtime switched off">

- **Heart rate** — long-press → **Heart rate → Connect Health** to request read access. The app shows the latest readable measurement from the last two hours. Check its measurement time in settings. New HealthKit samples refresh the display. The app starts no workout, writes no health records and cannot force continuous sampling.
- **Meditation** — long-press → **Meditation**, choose 5, 10, 20, 30 or 60 minutes, then enable **Extended Runtime**. Choose **Show dial** and follow the two dots as you breathe. Switch it off to stop early. No health access is needed.
- **Returning to the clock** — extended runtime starts off and never renews automatically. A mindfulness session can end early when you leave the app. For ordinary use, check **Settings → General → Return to Clock → Eclipse Native** on the watch.

## Development

```sh
./Checks/Run.command
/usr/bin/python3 -m unittest discover -s Checks -p 'test_*.py'
```

The shared checks cover time, interaction, battery, timers and heart rate observation. Run **⌘U** on a watchOS simulator for the UI tests. The artwork above uses demo readings. No soundtrack, signing certificates or provisioning profiles are included.

**© 2026 · Designed and developed by yranium** · [MIT license](LICENSE)

The experimental layout was informed by [P3R-LiveClock](https://github.com/Hastur-02/P3R-LiveClock). Its [original notice](ThirdPartyLicense.txt) is retained. Eclipse uses its own artwork.
