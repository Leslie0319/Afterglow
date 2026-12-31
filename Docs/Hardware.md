# Hardware notes · 硬件说明

## Before using a light effect

- MacBook Pro with PROLED XDR, 14 or 16 inches, macOS 27. The bridge checks the [model ID](https://support.apple.com/en-us/108052), OS major version, Objective-C method signatures, keyboard endpoints, lid state and readable light factor. It stays in preview if a check fails. A manually disabled logo stays disabled.
- Only run one light controller. There is no exclusive system lease. An initial level below 97% is treated as a possible conflict or a wake transition.
- Starting in 0.5.2, only a busy result triggers automatic read-only checks at approximately 0.5, 2 and 5 seconds after detection. Opening the panel during this window does not add more checks. Reopen the panel after the window or click Retry to check again. Sleep and on-screen effects cancel pending checks. On wake or return to Automatic, the app can check again without replaying an effect.
- This is an experimental, local build. The project is independent of Apple. Private API behavior may change even in a point release. See [App Review Guidelines §2.5.1](https://developer.apple.com/app-store/review/guidelines/#software-requirements) for the public-API requirement.

## What it changes

The [public research by Ark0N](https://github.com/Ark0N/LogoLight/blob/main/docs/corebrightnessd.md) documents the CoreBrightness protocol and the spring-like response. Our Objective-C adapter loads it at runtime. The Swift driver reads `LEPWMState.Factor`, then chooses a short transition that should cover most of the remaining distance in one control interval. It measures again to correct the result. Intermediate levels use a bounded counter-fade. The underlying automatic brightness and ambient-light restrictions remain active.

The adapter sends `LEPWMFactorFadeDuration` and `DisplayLogicalState`. A logical blank can affect keyboard illumination, so the adapter immediately sends an awake state to the keyboard endpoints when darkening the logo. A brief keyboard dip is possible. The duration override is reset after each command. No display brightness, brightness mapping, clamshell override, sleep assertion or persistent `LEBacklightMode` setting is written.

Automatic mode issues no effect ticks. Steady and Off reduce sampling once settled. Animations sample at about 30 Hz and adjust based on feedback. If a large change does not move the measured factor the controller stops. Off is temporary. Closing the lid, forcing the process to quit or a daemon failure can interrupt cleanup.

## Preview and quick controls

The preview uses the light driver’s relative feedback during effects. It illustrates the light response and does not measure ambient brightness or absolute light output. A read-only check of the device tree’s `chosen/housing-color` field is limited to the four supported models. The macOS CoreTypes mappings pair enclosure codes 1 and 9 with silver and space black. Unknown layouts fall back to a clearly labeled preview. There is also a manual override. Silver has been checked on a Mac17,12. Space black has been checked using a data fixture.

The login preference uses [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice). The keyboard shortcut handles one Carbon hotkey release per press. The [WidgetKit control](https://developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system) uses an authenticated App Intent [restricted to the main process](https://developer.apple.com/documentation/appintents/intentexecutiontargets/main). The sandboxed extension has no light driver or input provider. It does not need an app group. The control will report an error if onboarding is incomplete, the session is asleep or the light is unavailable.

## Recovery · 恢复

Select **Automatic** or quit normally. If interrupted mid-effect, close other light tools and let the display sleep and wake. Restart the Mac if the light remains stuck. If you previously used Apple's persistent off setting, see [Apple Support](https://support.apple.com/en-us/149248) for restoring that system preference. Afterglow never asks for administrator privileges.

先点「跟随系统」或正常退出。若进程被强制结束，先退出其他灯光工具，再让显示器睡眠并唤醒。若仍未恢复可重启 Mac。通过系统持久设置关过背盖灯的用户，可以参阅 [Apple 的恢复说明](https://support.apple.com/en-us/149248)。余晖不会替你修改该开关。

## Verification

On a 16-inch Mac17,12 with macOS 27.2, a local check read a factor of approximately 0.615 at a 0.60 target, 0.000 during blackout and 1.000 after release. A four-second breathing cycle and a multi-beat loop produced changing factors. These are software readbacks from one device. They do not measure optical output or certify other machines.

To reproduce manually, start in Automatic, set Steady to 60%, switch to Off, try a breathing cycle and a rhythm, then quit. Compare the logo and keyboard PWM entries before and after while ambient light is stable.

```sh
ioreg -r -n bklb-backlight@0 | grep -E '"(enabled|high-period|low-period)"'
ioreg -r -n kbd-backlight@0 | grep -E '"(enabled|high-period|low-period)"'
```

Unit tests use a fake port or an explicit preview model and never request physical effects.

## Rhythm interchange

`AG1/` followed by 1–16 decimal integers separated by a single hyphen. Each integer is the distance in milliseconds from one tap to the next, including the wrap to the first tap. Range 400–4000, no signs, empty fields or leading zeroes. The parser accepts short surrounding whitespace and rejects payloads of 128 bytes or more. Playback uses monotonic time. A short final gap falls back to the preceding interval or 1000 ms for a single beat.
