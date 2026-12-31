<p align="center"><img src="Docs/Cover-zh.jpg" alt="余晖 Afterglow · 你的节奏。你的光。" width="100%"></p>

<p align="center">
  <a href="README.md">English</a> &nbsp;·&nbsp; <a href="https://afterglow-mac.easy-maple-6624.chatgpt.site/">产品官网</a> &nbsp;·&nbsp; <a href="https://github.com/Leslie0319/Afterglow/releases/download/v0.5.2/Afterglow-0.5.2-arm64.dmg">下载 0.5.2</a> &nbsp;·&nbsp; <a href="#快速开始">快速开始</a>
</p>

# 余晖 · Afterglow

打开「自编节奏」，轻敲三下空格，停一拍，点「循环」。在支持的 MacBook Pro 上，背盖的 Apple 标志会跟着闪三下，连最后那一拍停顿也会留下来。

余晖常驻 macOS 菜单栏。可以让背盖灯常亮、缓缓呼吸，或把自己敲的节奏分享给朋友。按住 **⌥ Option** 点击菜单栏图标，随时熄灭或重新点亮。

<p align="center">
  <img src="Docs/Afterglow-zh.png" width="43%" alt="呼吸模式，可调节亮度和呼吸周期">
  &nbsp;
  <img src="Docs/Rhythm-zh.png" width="43%" alt="自编节奏模式，可敲击、循环、复制和导入">
</p>

## 我的 Mac 能用吗？

**屏幕预览**支持 macOS 14 或更高版本。可以在屏幕上体验灯效和节奏，背盖灯保持原样。

**实灯控制仍在实验阶段。** 需要 macOS 27 和配备 PROLED XDR 的 14 或 16 英寸 MacBook Pro，[机型标识符](https://support.apple.com/zh-cn/108052) 为 `Mac17,10` 至 `Mac17,13`。应用启动时会检测硬件。

背盖灯只发白光。亮度百分比以系统当前能提供的亮度为基准，实际观感会随环境光变化。控灯依赖 CoreBrightness 私有接口，系统更新后可能失效。若检测未通过或系统中已关闭背盖灯，余晖会保持预览模式。

**自动重试** · 如果背盖灯暂时正忙，余晖会在约 5 秒内自动检查最多 3 次。仍然忙碌时，可以稍后重新打开面板或点「重试」。恢复连接后仍由系统控制背盖灯，屏幕预览不会自动变成实灯效果。

## 快速开始

[**下载余晖基础版 0.5.2**](https://github.com/Leslie0319/Afterglow/releases/download/v0.5.2/Afterglow-0.5.2-arm64.dmg) · [SHA-256 校验文件](https://github.com/Leslie0319/Afterglow/releases/download/v0.5.2/SHA256SUMS)

适用于 Apple 芯片 Mac，需 macOS 14 或更高版本。安装包已签名并通过 Apple 公证，无需安装 Xcode。

打开 DMG，将余晖拖入「应用程序」，推出磁盘映像，再从「应用程序」启动。如果已安装旧版，请先退出。

1. 先退出其他背盖灯工具。首次打开余晖，点「试亮 5 秒」，用镜子观察背盖上的标志渐暗再亮起。暂时无法控灯时，点「预览 5 秒」查看屏幕效果。
2. 点击菜单栏里带星芒的 **A** 字图标。选「常亮」调节亮度，或选「呼吸」设置 2–12 秒的周期。
3. 点「跟随系统」或正常退出，将灯光交还给 macOS。睡眠或切换用户后灯效停止，回来后重新选择即可。

## 试一段节奏

复制下面这行节奏码，在「自编节奏」中点击剪贴板图标，再点「循环」。

```text
AG1/480-480-1200
```

灯会连闪三下，停得稍久一些，再从头开始。每个数字代表到下一次闪光的间隔，单位是毫秒。最后一个数字决定循环前的停顿。

按空格或点「敲节奏」即可录入自己的节拍。最多 16 拍，两拍间隔 0.4–4 秒。点「循环」会把最后的停顿也录进去，停顿超过 4 秒则自动播放。点双页图标复制节奏码，就能发给朋友。录完或导入一段新节奏会替换上一段。

<details>
<summary><strong>设置与快捷操作</strong></summary>

点齿轮或在面板中按 **⌘ ,** 打开设置。进入「设备与使用指南」可以重新试灯。机身外观默认自动识别，也可以手动选银色或深空黑。

登录时启动和全局亮灭快捷键默认关闭。建议先把应用放到日常使用的位置，再开启自启。全局快捷键可选 **⌃⌥⌘** 搭配 **L**、**G** 或**空格**。如果新组合键已被占用，将保留原来的快捷键。

安装包已包含控制中心扩展。自行构建扩展需要 Xcode 27 和 macOS 27 SDK。完成首次引导后，打开「控制中心 → 编辑控制」，搜索 Afterglow。扩展已通过打包和模拟测试，本地临时签名版本能否出现在系统图库中仍待实测。

</details>

<details>
<summary><strong>从源码构建</strong></summary>

从源码构建需要装有 Swift 5.10 或更新版本的完整 Xcode。已经下载 ZIP 的话，解压后在终端进入项目目录，从 `make test` 开始执行。

[下载源码 ZIP](https://github.com/Leslie0319/Afterglow/archive/refs/heads/main.zip)

```sh
git clone https://github.com/Leslie0319/Afterglow.git
cd Afterglow
make test
make app
open build/Afterglow.app
```

只想在屏幕上试用，可以退出余晖后执行 `make preview`。这次体验不会接管背盖灯、保存偏好或注册快捷键。

</details>

<details>
<summary><strong>制作本地 DMG 安装包</strong></summary>

准备好 Python 3、venv 和 pip 后运行 `make dmg`。首次执行会在独立环境安装两个访达布局依赖。打包脚本会挂载成品，将应用复制到临时目录，比较文件并校验签名。

打开 `build/Installer/Afterglow-Local.dmg`。先退出余晖，将应用拖到「应用程序」，推出磁盘映像，再启动安装好的应用。默认使用本地临时签名，未经过 Apple 公证。再次构建时请指定新目录，例如 `make dmg DMG_OUTPUT=build/Installer-2`。

</details>

## 隐私与硬件说明

基础版在本机运行，无需账户，不收集使用数据，也不采集音频或监听全局按键。点击「检查更新」时才会请求 GitHub 的公开发布列表。仅提示有正式安装包的新版，不会自动下载或安装。仅在点击导入时读取剪贴板。启用快捷键后只注册所选组合键。仓库中不含支付代码。

无需管理员密码、内核扩展或更改 SIP。余晖会保留系统的背盖灯开关设置。键盘背光可能短暂波动。对闪光敏感时建议使用常亮。详见[硬件检查与恢复方法](Docs/Hardware.md)。

## 参与开发

- [开发自定义灯效](Docs/CustomEffects.md)，为新灯效添加首次使用说明和独立的模拟预览。
- [了解节奏码格式](Docs/Hardware.md#rhythm-interchange)，或运行 `make test` 使用模拟输入测试。

余晖是独立项目，与 Apple 无关联。封面为创意示意图，面板截图来自应用的预览模式。控灯接口参考了 [Ark0N 的研究记录](https://github.com/Ark0N/LogoLight/blob/main/docs/corebrightnessd.md)。

[MIT 许可证](LICENSE)
