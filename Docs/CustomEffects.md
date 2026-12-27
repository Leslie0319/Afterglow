# Custom effects · 自定义灯效

The MIT build includes the native controls and an optional extension point. To experiment, implement `ExtraEffects` in a local Swift target and pass the instance to `AfterglowApp.run(extras:)`. No dynamic plug-in loading is involved.

Use one unique identifier per effect. Reserve `system`, `off`, `steady`, `breathe` and `rhythm` for the built-in controls. Supply an SF Symbol and a short localized title. The panel uses up to four columns. Keep the label compact and include a plain-language summary.

## Frame lifecycle

1. Keep initialization idle. Acquire resources only after an explicit selection. Release them in `stop()`, including when switching modes, sleeping, or quitting.
2. Use the monotonic seconds passed to `start` and `frame`. Return an `EffectFrame` with a relative level from zero to one. The host applies its brightness slider and owns all hardware writes.
3. Set `automatic: true` to yield the lamp to macOS while keeping a mode selected. Normal idle updates run about every two seconds. An active frame resumes the animation cadence.
4. Return `finished: true` to exit to Automatic. The final caption stays visible until the next selection.

## Live controls

Adopt `AdjustableEffects` to receive `EffectOptions`. Use `styles` for a short segmented selector and `choices` for a menu. Each index is zero-based. Return true from `adjust` to apply a change in place. Returning false restarts the provider.

Only set `allowsDemo` when your provider supports a 12-second demonstration using synthetic inputs. Respect `options.demo` without opening any live input, and send a finished frame at the end. The panel exposes the demo through the tile’s context menu and the active mode’s Demo button. A normal launch never restores a running effect.

## First use and screen-only previews

Pass an optional localized `accessNote` to explain which live inputs the effect needs. Selecting the tile first shows this text and offers Cancel. The host remembers the notice per ID after a successful live start. This does not grant OS permissions. If a dialog runs a nested event loop, honor any `stop()` received while it was open before acquiring resources.

To offer a screen-only gallery, adopt `EffectPreviewProvider`. Return a fresh, idle `AdjustableEffects` instance from `makePreview()`. Never return the live instance. The gallery runs its own 12-second timer, uses only effects marked `allowsDemo`, and saves no settings. It never writes to the lid. Context-menu demos on the main panel can still drive the lid. Set `demoAllowsChoices: false` for a fixed demo that ignores the live duration menu.

## Setup and incoming events

Pass an optional `setup: EffectAction("Set up…") { ... }` to `Effect`. The panel shows the action beside the active effect’s caption and hides it during a demo. Only a click invokes the action. Explain any persistent change and offer a way to undo it.

If your provider receives asynchronous input, adopt `ResponsiveEffects` and store the host’s callback in `public var requestFrame: (@MainActor () -> Void)?`. Call `requestFrame?()` on the main actor after updating the state. This wakes a waiting panel immediately. Active animation already has a timer. Avoid calling the callback from `frame` itself, and cancel pending input when the effect stops.

## 开发说明

实现 `ExtraEffects` 并在启动时注入本地模块，即可扩展面板。每个灯效只提供归一化亮度、状态文案和结束条件，硬件写入由宿主负责。等待输入时使用 `automatic` 交还控制，结束时使用 `finished`。需要切换风格或调节参数时实现 `AdjustableEffects`。若支持演示，请使用模拟输入，在 12 秒后主动结束。切换、休眠和退出时都应释放资源。

为灯效设置 `accessNote`，首次使用真实输入前会显示说明。仅在成功启动后按灯效标识记录已读状态。此记录不会代替系统权限。若用户在弹窗期间休眠，请在弹窗返回后检查是否已收到 `stop()`。

实现 `EffectPreviewProvider`，在 `makePreview()` 中新建独立实例，即可提供不接管实灯的模拟预览。主面板的右键演示仍可驱动实灯。固定时长的演示可设 `demoAllowsChoices: false` 隐藏时长菜单。

可通过 `Effect` 的 `setup` 参数添加独立的设置按钮。按钮只在用户点击时执行，演示期间会隐藏。实现 `ResponsiveEffects` 后，在异步输入变化时通过主线程调用 `requestFrame?()`，即可唤醒等待中的面板。请避免在 `frame` 内递归调用，并在停止时注销监听。
