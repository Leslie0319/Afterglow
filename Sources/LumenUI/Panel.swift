import SwiftUI
import LumenKit

struct ControlPanel: View {
    @ObservedObject var model: PanelModel
    private var zh: Bool { localized("中", "EN") == "中" }

    var body: some View {
        Group {
            switch model.page {
            case .controls: mainControls
            case .settings: PreferencesPanel(model: model, desktop: model.desktop)
            case .welcome, .guide: WelcomePanel(model: model)
            case .gallery:
                if let player = model.player { GalleryPanel(model: model, player: player) }
            case .access:
                if let item = model.pendingEffect { AccessPanel(model: model, item: item) }
            }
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

    private var mainControls: some View {
        VStack(spacing: 0) {
            top
            PreviewCard(model: model).padding(.horizontal, 16)

            EffectGrid(model: model, effects: PanelModel.localModes + (model.extras?.modes ?? []))
                .padding(.horizontal, 16).padding(.top, 14)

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
                        Button(localized("重试", "Retry")) { model.retry() }
                    }
                }.font(.caption).padding(.horizontal, 20).padding(.bottom, 12)
            }
            bottom
        }
    }

    private var top: some View {
        HStack(spacing: 8) {
            Image(systemName: "sun.horizon.fill").font(.system(size: 19)).foregroundStyle(Color.amber)
            Text("Afterglow").font(.system(size: 17, weight: .semibold, design: .rounded))
            if zh { Text("余晖").foregroundStyle(Color.muted).font(.system(size: 12)) }
            if model.hasExtras {
                if model.offersPreviews {
                    Button { model.openGallery() } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill").font(.system(size: 8))
                            Text("PRO").font(.system(size: 10, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(Color.amber).padding(.horizontal, 8).frame(height: 23)
                        .background(Color.amber.opacity(0.13), in: Capsule())
                        .frame(height: 30).contentShape(Rectangle())
                    }
                    .help(localized("预览 Pro 灯效", "Preview Pro effects"))
                    .accessibilityLabel(localized("预览 Pro 灯效", "Preview Pro effects"))
                } else {
                    Text("PRO").font(.caption.bold()).foregroundStyle(Color.amber)
                }
            }
            Spacer()
            Button { model.showSettings() } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.muted)
                    .frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .keyboardShortcut(",", modifiers: .command)
            .help(localized("设置", "Settings")).accessibilityLabel(localized("设置", "Settings"))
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
            extraControls(effect)
        } else {
            VStack(alignment: .leading, spacing: 7) {
                Text(infoTitle).fontWeight(.semibold).foregroundStyle(Color.amber)
                Text(infoMessage).foregroundStyle(Color.muted).font(.system(size: 12)).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func extraControls(_ effect: Effect) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(model.caption.isEmpty ? effect.title : model.caption)
                    .monospacedDigit().foregroundStyle(Color.amber).lineLimit(1).minimumScaleFactor(0.82)
                Spacer(minLength: 0)
                if !effect.choices.isEmpty && (!model.options.demo || effect.demoAllowsChoices) {
                    Menu {
                        Picker("", selection: Binding(get: { model.options.choice },
                                                      set: { model.adjust(choice: $0) })) {
                            ForEach(effect.choices.indices, id: \.self) { i in
                                Text(effect.choices[i]).tag(i)
                            }
                        }.labelsHidden()
                    } label: {
                        HStack(spacing: 4) {
                            if effect.choices.indices.contains(model.options.choice) {
                                Text(effect.choices[model.options.choice])
                            }
                            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10))
                        }
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .accessibilityLabel(effect.choiceLabel ?? effect.title)
                    .help(effect.choiceLabel ?? effect.title)
                }
                if let action = effect.setup, !model.options.demo {
                    Button { action.perform() } label: {
                        Text(action.title)
                            .font(.system(size: 11.5, weight: .medium))
                            .padding(.horizontal, 9).frame(height: 25)
                            .background(.white.opacity(0.10), in: Capsule()).contentShape(Capsule())
                    }
                    .help(action.title)
                }
                if effect.allowsDemo {
                    let running = model.options.demo
                    Button {
                        if running { model.select("system") } else { model.demonstrate(effect) }
                    } label: {
                        Label(running ? localized("结束演示", "End demo") : localized("演示", "Demo"),
                              systemImage: running ? "stop.fill" : "play.fill")
                            .font(.system(size: 11.5, weight: .medium))
                            .padding(.horizontal, 9).frame(height: 25)
                            .background(.white.opacity(0.10), in: Capsule()).contentShape(Capsule())
                    }
                    .help(running ? localized("停止演示并恢复系统控制", "End demo and return to Automatic")
                                  : localized("使用模拟数据展示 12 秒", "Demonstrate for 12 seconds with simulated input"))
                }
            }
            if !effect.styles.isEmpty {
                HStack(spacing: 3) {
                    ForEach(effect.styles.indices, id: \.self) { i in
                        let active = i == model.options.style
                        Button { model.adjust(style: i) } label: {
                            Text(effect.styles[i]).font(.system(size: 12, weight: .medium))
                                .monospacedDigit().frame(maxWidth: .infinity).frame(height: 26)
                                .foregroundStyle(active ? Color.amber : Color.muted)
                                .background(active ? Color.amber.opacity(0.15) : .clear,
                                            in: RoundedRectangle(cornerRadius: 7))
                                .contentShape(Rectangle())
                        }.accessibilityAddTraits(active ? .isSelected : [])
                    }
                }.padding(3).background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
            }
            Text(model.options.demo
                 ? localized("模拟演示共 12 秒，结束后恢复系统控制。", "12-second simulation. Ends in Automatic mode.")
                 : effect.summary)
                .font(.system(size: 12)).lineSpacing(3)
                .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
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
            Circle().fill(model.simulated ? Color.amber : Color.mintLight)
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

struct EffectGrid: View {
    @ObservedObject var model: PanelModel
    let effects: [Effect]
    var gallery = false

    var body: some View {
        VStack(spacing: 8) {
            let columns = effects.count >= 8 && !effects.count.isMultiple(of: 3) ? 4 : 3
            ForEach(0..<((effects.count + columns - 1) / columns), id: \.self) { row in
                strip(Array(effects.dropFirst(row * columns).prefix(columns)), compact: effects.count > 8)
            }
        }
    }

    private func strip(_ effects: [Effect], compact: Bool) -> some View {
        HStack(spacing: 8) {
            ForEach(effects) { item in
                let selected = model.mode == item.id
                Button {
                    if gallery { model.demonstrate(item) }
                    else { model.select(item.id) }
                } label: {
                    VStack(spacing: compact ? 4 : 6) {
                        Image(systemName: item.icon).font(.system(size: 17, weight: .medium)).frame(height: 19)
                        Text(item.title).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity).frame(height: compact ? 51 : 59)
                    .foregroundStyle(selected ? Color.ink : .white.opacity(0.89))
                    .background(selected ? Color.amber : .white.opacity(0.072), in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
                .contextMenu {
                    if !gallery && item.allowsDemo {
                        Button { model.demonstrate(item) } label: {
                            Label(model.simulated ? localized("演示 12 秒", "12-second demo") : localized("背盖演示 12 秒", "12s lid demo"), systemImage: "play.fill")
                        }
                    }
                }
                .help(item.summary.isEmpty ? item.title : item.summary)
            }
        }
    }
}
