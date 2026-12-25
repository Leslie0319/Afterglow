import SwiftUI
import LumenKit

struct ControlPanel: View {
    @ObservedObject var model: PanelModel
    private var zh: Bool { localized("中", "EN") == "中" }

    var body: some View {
        VStack(spacing: 0) {
            top
            ZStack(alignment: .bottom) {
                Horizon(level: model.level)
                HStack(alignment: .lastTextBaseline) {
                    Text(model.title).font(.system(size: 15, weight: .medium))
                    Spacer()
                    Text(model.mode == "system" ? "AUTO" : "\(Int((model.level * 100).rounded()))%")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.amber)
                }.padding(.horizontal, 14).padding(.bottom, 10)
            }
            .frame(height: 133)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.08)))
            .padding(.horizontal, 16)

            VStack(spacing: 8) {
                strip(PanelModel.localModes)
                if let more = model.extras { strip(more.modes) }
            }.padding(.horizontal, 16).padding(.top, 14)

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "sun.min").foregroundStyle(Color.muted)
                    Slider(value: $model.brightness, in: 0.1...1)
                        .accessibilityLabel(localized("相对亮度", "Relative brightness"))
                        .help(localized("相对系统亮度的峰值，调节会启用灯效", "Peak relative to macOS. Adjusting activates the light."))
                    Image(systemName: "sun.max.fill").foregroundStyle(Color.amber)
                    Text("\(Int((model.brightness * 100).rounded()))%").monospacedDigit()
                        .frame(width: 39, alignment: .trailing)
                }
                Divider().overlay(.white.opacity(0.05))
                controls.frame(maxWidth: .infinity, minHeight: 84)
            }.padding(.horizontal, 20).padding(.top, 15).padding(.bottom, 12)
            if let error = model.problem {
                HStack {
                    Text(error).foregroundStyle(Color.amber).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 5)
                    if !model.manualPreview {
                        Button(localized("重试", "Retry")) { model.select("system"); model.connect() }
                    }
                }.font(.caption).padding(.horizontal, 20).padding(.bottom, 12)
            }
            bottom
        }
        .frame(width: 362)
        .font(.system(size: 13))
        .foregroundStyle(Color.white)
        .background(Color.ink)
        .tint(Color.amber)
        .environment(\.colorScheme, .dark)
        .buttonStyle(.plain)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var top: some View {
        HStack(spacing: 8) {
            Image(systemName: "sun.horizon.fill").font(.system(size: 19)).foregroundStyle(Color.amber)
            Text("Afterglow").font(.system(size: 17, weight: .semibold, design: .rounded))
            if zh { Text("余晖").foregroundStyle(Color.muted).font(.system(size: 12)) }
            if model.hasExtras {
                Text("PRO").font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.amber).padding(.horizontal, 5).padding(.vertical, 2)
                    .background(Color.amber.opacity(0.13), in: Capsule())
            }
            Spacer()
            Button { model.togglePower() } label: {
                Label(model.isOff ? localized("点亮", "Light up") : localized("熄灭", "Off"), systemImage: "power")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(model.isOff ? Color.amber : .white)
                    .padding(.horizontal, 11).frame(height: 28)
                    .background(.white.opacity(0.10), in: Capsule())
                    .contentShape(Capsule())
            }.help(localized("按住 ⌥ 点击菜单栏图标也可切换", "Option-click the menu bar icon to toggle"))
        }.padding(.horizontal, 19).frame(height: 55)
    }

    private func strip(_ effects: [Effect]) -> some View {
        HStack(spacing: 8) {
            ForEach(effects) { item in
                let selected = model.mode == item.id
                Button { model.select(item.id) } label: {
                    VStack(spacing: 6) {
                        Image(systemName: item.icon).font(.system(size: 17, weight: .medium)).frame(height: 19)
                        Text(item.title).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity).frame(height: 59)
                    .foregroundStyle(selected ? Color.ink : .white.opacity(0.89))
                    .background(selected ? Color.amber : .white.opacity(0.072), in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(item.summary.isEmpty ? item.title : item.summary)
            }
        }
    }

    @ViewBuilder private var controls: some View {
        if model.mode == "rhythm" {
            rhythm
        } else if model.mode == "breathe" {
            VStack(spacing: 12) {
                HStack {
                    Text(localized("呼吸周期", "Breath duration")).fontWeight(.medium)
                    Spacer()
                    Text(String(format: localized("%.1f 秒", "%.1f sec"), model.period))
                        .monospacedDigit().foregroundStyle(Color.amber)
                }
                HStack(spacing: 12) {
                    Text(localized("快", "Fast"))
                    Slider(value: $model.period, in: 2...12)
                        .accessibilityLabel(localized("呼吸周期", "Breath duration"))
                    Text(localized("慢", "Slow"))
                }.foregroundStyle(Color.muted)
            }
        } else if let effect = model.effect {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(model.caption.isEmpty ? effect.title : model.caption)
                        .monospacedDigit().foregroundStyle(Color.amber).lineLimit(1).minimumScaleFactor(0.85)
                    Spacer()
                    if !effect.choices.isEmpty {
                        Picker("", selection: Binding(get: { model.choice },
                                set: { model.select(effect.id, setting: $0) })) {
                            ForEach(effect.choices.indices, id: \.self) { i in
                                Text(effect.choices[i]).tag(i)
                            }
                        }.labelsHidden().frame(width: 112).accessibilityLabel(effect.title)
                    }
                }
                Text(effect.summary).font(.system(size: 12)).lineSpacing(3)
                    .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
        } else {
            VStack(alignment: .leading, spacing: 7) {
                Text(infoTitle).fontWeight(.semibold).foregroundStyle(Color.amber)
                Text(infoMessage).foregroundStyle(Color.muted).font(.system(size: 12)).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var infoTitle: String {
        if model.isOff { return localized("灯光已暂停", "Light paused") }
        if model.mode == "steady" { return localized("保持柔光", "A steady glow") }
        return model.caption.isEmpty ? localized("由 macOS 控制亮度", "macOS controls brightness") : model.caption
    }
    private var infoMessage: String {
        if model.isOff { return localized("点亮可返回上一个模式。退出余晖时，背盖灯恢复系统控制。", "Light up returns to your previous mode. Quitting hands control back to macOS.") }
        if model.mode == "steady" { return localized("滑块设定相对亮度。屏幕和环境光变化时，背盖灯的实际亮度也会变化。", "Set a relative level. The actual light still adapts to display brightness and ambient light.") }
        return localized("选择上方灯效开始。按住 ⌥ 点击菜单栏图标，可以随时熄灭或重新点亮。", "Pick an effect to begin. Option-click the menu bar icon to turn the light off or back on.")
    }

    private var rhythm: some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                let count = model.recording?.taps.count ?? model.rhythm.gaps.count
                ForEach(0..<16, id: \.self) { i in
                    Capsule()
                        .fill(i < count ? Color.amber.opacity(model.beat == i ? 1 : 0.66) : .white.opacity(0.12))
                        .frame(height: model.beat == i ? 15 : (i < count ? 9 : 4))
                }
            }.frame(height: 15).accessibilityHidden(true)
            HStack(spacing: 6) {
                Button { model.tap() } label: {
                    Label(model.recording == nil ? localized("敲节奏", "Tap") : localized("继续敲", "Tap again"),
                          systemImage: "hand.tap.fill")
                    .frame(maxWidth: .infinity).frame(height: 32)
                    .foregroundStyle(Color.ink).background(Color.amber, in: Capsule()).contentShape(Capsule())
                }.keyboardShortcut(.space, modifiers: [])
                Button { model.play() } label: {
                    Label(model.looping ? localized("停止", "Stop") : localized("循环", "Loop"),
                          systemImage: model.looping ? "stop.fill" : "repeat")
                        .frame(width: 94, height: 32).background(.white.opacity(0.10), in: Capsule())
                        .contentShape(Capsule())
                }
                if model.recording == nil {
                    smallButton("doc.on.doc", localized("复制节奏码", "Copy rhythm code"), model.copyPattern)
                    smallButton("doc.on.clipboard", localized("从剪贴板导入", "Paste rhythm code"), model.pastePattern)
                } else {
                    Button(localized("取消", "Cancel")) { model.cancelRecording() }
                        .frame(width: 70, height: 32).contentShape(Rectangle())
                }
            }.font(.system(size: 12, weight: .medium))
            Text(rhythmLabel).foregroundStyle(Color.muted).font(.system(size: 11))
                .lineLimit(1).minimumScaleFactor(0.83)
        }
    }

    private var rhythmLabel: String {
        if !model.hint.isEmpty { return model.hint }
        if let count = model.recording?.taps.count {
            return "\(count)/16  ·  " + localized("点「循环」收尾，停顿 4 秒自动播放", "Press Loop or wait 4s to play")
        }
        return String(format: localized("%d 拍 · %.2f 秒   空格敲击，右侧复制或导入", "%d beats · %.2fs   Space to tap, copy or paste on right"),
                     model.rhythm.gaps.count, model.rhythm.length)
    }

    private func smallButton(_ icon: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 32, height: 32)
                .background(.white.opacity(0.10), in: Circle()).contentShape(Circle())
        }.help(title).accessibilityLabel(title)
    }

    private var bottom: some View {
        HStack(spacing: 7) {
            Circle().fill(model.simulated ? Color.amber : Color(red: 0.45, green: 0.83, blue: 0.70))
                .frame(width: 6, height: 6)
            Text(model.simulated ? localized("仅预览", "Preview only") : "PROLED XDR")
            Spacer()
            Button { model.select("system") } label: {
                Label(localized("跟随系统", "Automatic"), systemImage: "arrow.counterclockwise")
                    .foregroundStyle(model.mode == "system" ? Color.amber : Color.muted)
            }
            Divider().frame(height: 11).padding(.horizontal, 5)
            Button(localized("退出", "Quit")) { NSApp.terminate(nil) }.keyboardShortcut("q")
        }
        .font(.system(size: 11.5, weight: .medium)).foregroundStyle(Color.muted)
        .padding(.horizontal, 20).frame(height: 40)
        .background(.white.opacity(0.04))
    }
}
