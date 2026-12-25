# Afterglow · 余晖

**Tap a rhythm on your Mac and watch it glow on the back of the lid.** A native Swift menu bar utility for the illuminated logo on MacBook Pro with PROLED XDR.

**轻敲几下，给背盖灯编一段节奏。** 支持常亮、呼吸、一键熄灭、录制循环和文本分享。界面可切换中英文，跟随系统语言。

<p align="center"><img src="Docs/Afterglow.png" alt="Afterglow in preview mode showing brightness and breathing controls" width="362"></p>

## 快速开始

需要 macOS 14 或更高版本及带 Swift 5.10 或更新版本的完整 Xcode。硬件控制限 macOS 27 和 [Apple 列出的 14 / 16 英寸 PROLED XDR 机型](https://support.apple.com/zh-cn/108052)。其他机型可运行预览。

```sh
git clone https://github.com/Leslie0319/Afterglow.git
cd Afterglow
make test
make app
open build/Afterglow.app
```

- 点击菜单栏的落日图标。启动时由系统控灯，选择灯效后才接管。右键或按住 **⌥ Option** 点击图标即可切换熄灭与点亮。
- **常亮** 调整相对亮度，**呼吸** 可设 2–12 秒一个周期。百分比基于系统当前能提供的灯光亮度。屏幕和环境光仍会影响实际亮度。[Apple 的灯光说明](https://support.apple.com/en-us/149248)
- **自编节奏** 里点「敲节奏」或按空格。录好后点「循环」，最后一拍到点击之间的停顿也会计入。按「停止」暂停，点敲击键开始新录制。「取消」会保留上一段。最多 16 拍，两拍间隔 0.4–4 秒。停顿超过 4 秒后自动循环。
- **分享** 时点击双页图标复制节奏码，对方在余晖里点击剪贴板图标导入，再按「循环」。导入会替换本机保存的上一个节奏。可以先试试下面这段「两短一长」。

```text
AG1/480-480-1200
```

点击「跟随系统」或正常退出会释放灯光。睡眠或切出用户会停止灯效，唤醒后按需重新选择。只想在面板里试用时，先退出运行中的余晖，再运行 `make preview`。橙色落日用于显示亮度变化，背盖灯本身为白光。

## English

Build with full Xcode and Swift 5.10 or later using the commands above. The app is locally ad hoc signed. A sunset in the menu bar opens the controls. Start with **Steady**, **Breathe** or **Rhythm**. Right-click or Option-click the icon to toggle the light. Choose **Automatic** before switching to another light utility.

In Rhythm, tap Space or **Tap** up to 16 times, then press **Loop**. Spacings are 400–4000 ms. The final gap closes the loop. Copy the plain-text code, send it to a friend and have them paste it using the clipboard button. Try `AG1/480-480-1200`. Only the last completed or imported rhythm is saved.

**Hardware access is experimental.** It uses a private CoreBrightness interface on macOS 27. The supported [model identifiers](https://support.apple.com/en-us/108052) are Mac17,10 through Mac17,13. Other Macs run in preview mode on macOS 14+. The percentage is relative to the system level. Use one light utility at a time. Changes to macOS may break this interface.

## Privacy and limitations · 隐私和限制

This community build has no network client, analytics, account, audio capture, global keyboard monitor or payment code. It reads the clipboard only on Paste. No administrator password, login item, kernel extension or SIP change is involved. The brightness bridge does not change the persistent logo switch. [Hardware notes and recovery](Docs/Hardware.md)

基础版不联网，无账户、音频采集、全局按键监听或支付代码。只有点击导入才读取剪贴板。若系统已永久关闭背盖灯，本应用会保持预览。私有接口可能因系统更新失效，键盘背光也可能短暂波动。对闪光敏感时建议使用常亮。

## Credits and license

Inspired by the menu bar concept in [LidCue](https://lidcue.com/). The [LogoLight research notes](https://github.com/Ark0N/LogoLight/blob/main/docs/corebrightnessd.md) by Ark0N informed the private interface integration. Afterglow has its own control loop, rhythm format and SwiftUI interface. Independent of Apple and the referenced projects.

[MIT](LICENSE) covers the contents of this repository. The community app builds on its own.
