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

## 开发说明

实现 `ExtraEffects` 并在启动时注入本地模块，即可扩展面板。每个灯效只提供归一化亮度、状态文案和结束条件，硬件写入由宿主负责。等待输入时使用 `automatic` 交还控制，结束时使用 `finished`。需要切换风格或调节参数时实现 `AdjustableEffects`。若支持演示，请使用模拟输入，在 12 秒后主动结束。切换、休眠和退出时都应释放资源。
