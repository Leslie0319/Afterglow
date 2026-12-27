# Afterglow · 余晖

**Tap a rhythm on your Mac and watch it glow on the back of the lid.** A native Swift menu bar utility for the illuminated logo on MacBook Pro with PROLED XDR.

**轻敲几下，给背盖灯编一段节奏。** 支持常亮、呼吸、一键熄灭、录制循环和文本分享。界面跟随系统语言，支持简体中文和英文。

<p align="center"><img src="Docs/Afterglow.png" alt="Afterglow in preview mode showing brightness and breathing controls" width="362"></p>

## 快速开始

需要 macOS 14 或更高版本及带 Swift 5.10 或更新版本的完整 Xcode。硬件控制限 macOS 27 和 [Apple 列出的 14 / 16 英寸 PROLED XDR 机型](https://support.apple.com/zh-cn/108052)。其他机型可运行预览。使用 Xcode 27 和 macOS 27 SDK 构建才能包含控制中心扩展。

```sh
git clone https://github.com/Leslie0319/Afterglow.git
cd Afterglow
make test
make app
open build/Afterglow.app
```

- 首次启动只读检查机型、系统和背盖灯。点 **试亮 5 秒** 看背盖上的 Apple 标志慢慢变暗再亮起。试亮结束或关闭面板就交还系统，亮度和周期设置不变。也可以直接点「开始使用」。
- 暂时无法控灯时，点 **预览 5 秒** 只看屏幕效果。按提示排查后可以重试。升级后无需再次引导，从齿轮里的「设备与使用指南」即可重新试灯。
- 点击菜单栏的落日图标。启动时由系统控灯，主动试灯或开启灯效后才接管。右键或按住 **⌥ Option** 点击图标即可切换熄灭与点亮。
- **常亮** 调整相对亮度，**呼吸** 可设 2–12 秒一个周期。百分比基于系统当前能提供的灯光亮度。屏幕和环境光仍会影响实际亮度。[Apple 的灯光说明](https://support.apple.com/en-us/149248)
- **自编节奏** 里点「敲节奏」或按空格。录好后点「循环」，最后一拍到点击之间的停顿也会计入。按「停止」暂停，点敲击键开始新录制。「取消」会保留上一段。最多 16 拍，两拍间隔 0.4–4 秒。停顿超过 4 秒后自动循环。
- **分享** 时点击双页图标复制节奏码，对方在余晖里点击剪贴板图标导入，再按「循环」。导入会替换本机保存的上一个节奏。可以先试试下面这段「两短一长」。

```text
AG1/480-480-1200
```

点击「跟随系统」或正常退出会释放灯光。睡眠或切出用户会停止灯效，唤醒后按需重新选择。只想在面板里试用时，先退出运行中的余晖，再运行 `make preview`。背盖预览显示相对亮度，实灯只有白光。预览模式不会保存设置或注册快捷键。

## 设置与快捷操作

点击面板右上角的齿轮，或在面板打开时按 **⌘ ,**。

- **机身外观** 默认自动识别。也可固定为深空黑或银色。未知机型会注明未识别并使用深空黑预览。
- **登录时启动** 和 **全局亮灭快捷键** 默认关闭。先将应用放在日常使用的位置再开启自启。若需批准，请按面板提示前往系统设置。登录启动后灯光仍由系统控制。
- **快捷键** 可选 ⌃⌥⌘ 加 L、G 或空格。如果新组合键已被占用，将保留原来的快捷键。
- **控制中心** 在 macOS 27 上先正常打开一次应用并完成引导。点[控制中心的「编辑控制」](https://support.apple.com/zh-cn/guide/mac-help/mchl50f94f8f/mac)，搜索 Afterglow，添加「切换背盖灯」。此按钮由主程序执行亮灭操作。扩展已通过打包和模拟测试，本机临时签名版本在系统图库中的可见性仍待实测。

## English

Build with full Xcode and Swift 5.10 or later using the commands above. The app is locally ad hoc signed. A sunset in the menu bar opens the controls. Start with **Steady**, **Breathe** or **Rhythm**. Right-click or Option-click the icon to toggle the light. Choose **Automatic** before switching to another light utility.

First launch checks your Mac, OS and lid light without taking control. **Test lid 5s** gently dims and brightens the logo once. Closing the panel ends the test. If the light is unavailable, **Preview 5s** shows the effect on screen. Revisit the test in **Settings → Device & quick start**. Open **Settings** with the gear icon or **⌘ ,** while the panel is open. Choose Auto, Space Black or Silver for the preview. Launch at login and the global toggle shortcut are opt-in. Choose Control–Option–Command with L, G or Space. An unavailable shortcut leaves the previous one active.

For Control Center, build with Xcode 27 and the macOS 27 SDK. Finish first launch, open **Control Center → Edit Controls**, search for Afterglow and add **Toggle lid light**. The button sends the action to the main app. The ad hoc build has been checked for packaging and intent dispatch against a simulated light. Registration in the system gallery still needs testing.

In Rhythm, tap Space or **Tap** up to 16 times, then press **Loop**. Spacings are 400–4000 ms. The final gap closes the loop. Copy the plain-text code, send it to a friend and have them paste it using the clipboard button. Try `AG1/480-480-1200`. Only the last completed or imported rhythm is saved.

**Hardware access is experimental.** It uses a private CoreBrightness interface on macOS 27. The supported [model identifiers](https://support.apple.com/en-us/108052) are Mac17,10 through Mac17,13. Other Macs run in preview mode on macOS 14+. The percentage is relative to the system level. Use one light utility at a time. Changes to macOS may break this interface.

## Privacy and limitations · 隐私和限制

This community build has no network client, analytics, account, audio capture, global keyboard monitor or payment code. It reads the clipboard only on Paste. The optional hotkey uses a single registered shortcut. No administrator password, kernel extension or SIP change is required. The brightness bridge does not change the persistent logo switch. [Hardware notes and recovery](Docs/Hardware.md)

基础版不联网，无账户、音频采集、全局按键监听或支付代码。只在点击导入时读取剪贴板。启用快捷键后仅注册所选组合键。若系统已永久关闭背盖灯，本应用会保持预览。私有接口可能因系统更新失效，键盘背光也可能短暂波动。对闪光敏感时建议使用常亮。

## Developing effects · 开发灯效

Version 0.5.0 adds a first-use data notice and a separate on-screen preview for [effect providers](Docs/CustomEffects.md). The community app includes three built-in modes and 44 tests for the driver, patterns, preferences, first launch and provider lifecycle.

0.5.0 的[灯效扩展接口](Docs/CustomEffects.md)支持首次使用前的数据说明和独立的模拟预览。基础版内置常亮、呼吸和自编节奏。

## Technical reference and license

Afterglow is an independent project with its own control loop, rhythm format and SwiftUI interface. It is unaffiliated with Apple.

Ark0N’s [CoreBrightness research notes](https://github.com/Ark0N/LogoLight/blob/main/docs/corebrightnessd.md) document the private interface used to control the lid light.

[MIT](LICENSE) covers the contents of this repository. The community app builds on its own.
