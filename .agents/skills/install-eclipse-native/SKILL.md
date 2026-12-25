---
name: install-eclipse-native
description: Build, sign, install, update or troubleshoot Eclipse Native from its source checkout on a physical Apple Watch or a watchOS simulator. Use for Eclipse Native setup requests, including 安装星历表盘. The watch face itself is configured by the wearer.
---

# Install Eclipse Native

Run from the root of [this checkout](../../..), which contains `EclipseNative.xcodeproj`. For a standalone copy of the skill, use the user's checkout or clone `https://github.com/yranium2023/Eclipse-Native.git` into a fresh directory. Review [the launcher](../../../Install.command) and [its implementation](../../../scripts/install.py) before running them. Use the user's language.

1. Identify the requested destination. For an Apple Watch install, run `./Install.command --check`. For a simulator preview, run `./Install.command --simulator --check`. A check alone does not build, pair, sign, install, or verify connectivity.
2. Resolve only the prerequisite that failed. If more than one candidate matches, ask which Watch or team to use. Use `xcrun devicectl list devices` for physical watches or `xcrun simctl list devices available` for simulators. Select by exact name or UDID with `--device`. Keep personal names and identifiers out of shared logs.
3. For an authorized physical install, run `./Install.command` with the same options, dropping `--check`. The script uses Xcode automatic signing and can register the device or app identifier with the selected team. For an upgrade, reuse the same signing team and bundle ID, especially if the previous build came from Xcode. Set `--team TEAM_ID` and `--bundle-id REVERSE_DNS_ID` when needed. A different bundle ID installs a separate app. Never remove another installation to work around a signing error.
4. For a requested simulator preview, use `./Install.command --simulator` with the selected device. This path needs no signing team. A simulator run does not establish that the app launched on a physical watch.
5. Report success only after the launcher reports a successful launch. If installation succeeded but launch failed, check `xcrun devicectl device info apps --device "$WATCH" --search Eclipse` with the selected watch's identifier. Report the actual state and retry only the failed step once its cause has changed.

## Unblocking setup

- Use full Xcode with the watchOS platform and a compatible SDK. If the wrong developer directory is selected, use a command-scoped `DEVELOPER_DIR`. Ask the user to complete any first-launch license prompts, Apple Account sign-in, pairing, trust, Developer Mode confirmation or keychain approval on their own device. Never request a password, private key or login code in chat.
- With no signing identity, ask the user to select their team in Xcode and create an Apple Development certificate under Settings → Accounts. For provisioning issues, inspect the first relevant error in `.build/Watch/build.log`. Do not commit signing data or change the user's global signing settings.
- If connectivity fails, check that the intended watch is unlocked and available in Xcode. Do not change system networking, security settings or proxy exceptions as part of installation.
- If the checkout came from a ZIP without executable bits, use `/bin/zsh Install.command` with the same arguments.

## Handoff

Explain that a long press inside the app opens settings. For a simple launcher, use **Open Eclipse** in a round Modular slot. For the 416 × 496 experiment, use **Sky · Middle** plus **Time · Left** at bottom left or **Time · Right** at bottom right, with all other slots off. Link to the [English guide](../../../README.md) or the [Chinese guide](../../../README.zh-CN.md). Leave the system face, Health access and meditation timer under the user's control.
