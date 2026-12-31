<p align="center"><img src="Docs/Cover.jpg" alt="Afterglow · 余晖 — Your rhythm. Your light." width="100%"></p>

<p align="center">
  <a href="README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="https://afterglow-mac.easy-maple-6624.chatgpt.site/">Website</a> &nbsp;·&nbsp; <a href="https://github.com/Leslie0319/Afterglow/releases/download/v0.5.2/Afterglow-0.5.2-arm64.dmg">Download 0.5.2</a> &nbsp;·&nbsp; <a href="#get-started">Get started</a>
</p>

# Afterglow · 余晖

In **Rhythm**, tap the space bar three times. Pause, then press **Loop**. On a supported MacBook Pro, the Apple logo on the lid repeats the rhythm, right down to that last pause.

Afterglow lives in the macOS menu bar. Keep the light steady, let it breathe, or share a beat with a friend. **Option-click** the menu bar icon to turn the light off or bring it back.

<p align="center">
  <img src="Docs/Afterglow.png" width="43%" alt="Breathe mode with brightness and cycle controls">
  &nbsp;
  <img src="Docs/Rhythm.png" width="43%" alt="Rhythm mode with tap, loop, copy and paste controls">
</p>

## Will it work on my Mac?

**On-screen preview** runs on macOS 14 or later. Try the controls and rhythms without changing the lid light.

**Lid light control is experimental.** It requires macOS 27 and a 14- or 16-inch MacBook Pro with PROLED XDR ([model IDs](https://support.apple.com/en-us/108052) `Mac17,10` through `Mac17,13`). The app checks the hardware at launch.

The lid emits white light. Brightness is relative to the system level, which varies with ambient light. The hardware driver uses a private CoreBrightness interface that can change with a macOS update. If the checks fail or the logo is disabled in macOS, Afterglow stays in preview.

**Automatic retry** · If the lid light is busy, Afterglow checks again up to three times over about five seconds. If it stays busy, reopen the panel later or click **Retry**. When the light becomes available, macOS stays in control. An on-screen preview never starts playing on the lid automatically.

## Get started

[**Download Afterglow 0.5.2**](https://github.com/Leslie0319/Afterglow/releases/download/v0.5.2/Afterglow-0.5.2-arm64.dmg) · [SHA-256 checksum](https://github.com/Leslie0319/Afterglow/releases/download/v0.5.2/SHA256SUMS)

Free for Macs with Apple silicon running macOS 14 or later. The developer-signed DMG has passed Apple notarization. You can install it without Xcode.

Quit any previous copy. Open the DMG, drag Afterglow to Applications, eject the disk image, then launch Afterglow from Applications.

1. Quit other lid light utilities. On first launch, choose **Test lid 5s** to see one gentle fade. Use a mirror to watch the lid. If hardware control is unavailable, choose **Preview 5s**.
2. Click the **A** in the menu bar. Choose **Steady** for a fixed level or **Breathe** for a 2–12 second cycle.
3. Choose **Automatic** or quit to return control to macOS. After sleep or a user switch, select an effect again to resume.

## Try a rhythm

Copy this code, choose **Rhythm**, click the clipboard icon, then press **Loop**.

```text
AG1/480-480-1200
```

Three flashes, then a longer rest. Each number is the time in milliseconds until the next flash, including the return to the first.

To record your own, press **Space** or click **Tap** up to 16 times. Leave 0.4–4 seconds between taps. Press **Loop** to include the closing pause, or wait four seconds for automatic playback. Click the copy icon to share the code. Recording or importing a new rhythm replaces the previous one.

<details>
<summary><strong>Settings and shortcuts</strong></summary>

Open the gear menu or press **⌘ ,** in the panel. **Device & quick start** lets you repeat the light check. The preview detects the enclosure finish when possible. You can also choose Silver or Space Black.

Launch at login and the global shortcut are off by default. Move the app to its usual location before enabling login launch. Choose **⌃⌥⌘** with **L**, **G** or **Space** for the shortcut. A conflict leaves the previous shortcut in place.

The DMG includes the Control Center extension. To build the extension from source, use Xcode 27 and the macOS 27 SDK. After onboarding, open **Control Center → Edit Controls** and search for Afterglow. The extension is packaged and tested in simulation. Availability in the system gallery with a local signature is unverified.

</details>

<details>
<summary><strong>Build from source</strong></summary>

To build the free edition from source, install full Xcode with Swift 5.10 or later. If you downloaded the ZIP, open the extracted folder in Terminal and start at `make test`.

[Download source ZIP](https://github.com/Leslie0319/Afterglow/archive/refs/heads/main.zip)

```sh
git clone https://github.com/Leslie0319/Afterglow.git
cd Afterglow
make test
make app
open build/Afterglow.app
```

For a screen-only session, quit Afterglow and run `make preview`. This skips hardware control, saving preferences and registering shortcuts.

</details>

<details>
<summary><strong>Build a local DMG</strong></summary>

Run `make dmg` with Python 3, venv and pip installed. On first use the build installs two Finder layout dependencies in an isolated environment. It mounts the finished image, copies the app to a temporary folder and verifies the files and signatures.

Open `build/Installer/Afterglow-Local.dmg`. Quit Afterglow, drag the app to Applications, eject the image and launch the installed copy. The build uses an ad hoc signature by default and is not notarized. Use a fresh directory for another build, e.g. `make dmg DMG_OUTPUT=build/Installer-2`.

</details>

## Privacy and hardware notes

The app runs locally with no account, analytics, audio capture, global keyboard monitoring or payment code. Selecting **Check for updates** requests the public GitHub release list. It offers a link to newer stable community installers and never downloads or installs updates automatically. It reads the clipboard only when you click Paste. An optional shortcut registers just the combination you choose.

No administrator password, kernel extension or SIP change is required. The app leaves the persistent logo setting alone. Keyboard illumination can briefly dip. If you are sensitive to flashing light, choose Steady. See [hardware checks and recovery](Docs/Hardware.md).

## Development

- [Build a custom effect](Docs/CustomEffects.md) with a data notice and an isolated preview.
- [Read the rhythm format](Docs/Hardware.md#rhythm-interchange) or run `make test` to exercise the app with simulated inputs.

Afterglow is an independent project, unaffiliated with Apple. The cover is a visual illustration. The panels show the app in preview mode. [Ark0N’s research notes](https://github.com/Ark0N/LogoLight/blob/main/docs/corebrightnessd.md) document the private interface.

[MIT License](LICENSE)
