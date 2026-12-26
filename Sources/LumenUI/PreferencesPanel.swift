import AppKit
import LumenKit
import SwiftUI

struct WelcomePanel: View {
    @ObservedObject var model: PanelModel

    private var headline: String {
        model.simulated ? localized("在面板里体验灯效", "Try the light preview")
            : localized("这台 Mac 支持背盖灯", "Your lid light is ready")
    }

    private var detail: String {
        if model.simulated {
            return model.problem ?? localized("当前处于预览模式，灯效只会显示在面板内。",
                                             "Preview mode only changes the light in this panel.")
        }
        return localized("选一个灯效开始体验。点「跟随系统」，让 macOS 恢复自动调节。",
                         "Choose an effect to start. Select Automatic to give control back to macOS.")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "sun.horizon.fill").foregroundStyle(Color.amber).font(.system(size: 19))
                Text(model.page == .guide ? localized("设备与使用指南", "Device & quick start")
                                          : localized("欢迎使用余晖", "Welcome to Afterglow"))
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer()
                Button(localized("退出", "Quit")) { NSApp.terminate(nil) }
                    .foregroundStyle(Color.muted).keyboardShortcut("q")
            }.padding(.horizontal, 20).frame(height: 55)
            PreviewCard(model: model, showLevel: false).padding(.horizontal, 16)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(headline, systemImage: model.simulated ? "eye" : "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(model.simulated ? Color.amber : Color.mintLight)
                    Spacer(minLength: 4)
                    if model.simulated && !model.manualPreview {
                        Button(localized("重试", "Retry")) { model.retry() }
                    }
                }
                Text(model.deviceDescription).fontWeight(.medium)
                Text(detail).foregroundStyle(Color.muted).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                Divider().padding(.vertical, 2)
                Label(localized("在菜单栏找落日图标。按住 ⌥ 点击可切换亮灭。",
                                "Find the sunset in the menu bar. Option-click to toggle the light."),
                      systemImage: "sun.horizon")
                    .font(.system(size: 12)).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }.padding(.horizontal, 21).padding(.vertical, 18)
            Button { model.dismissWelcome() } label: {
                Text(model.page == .guide ? localized("返回设置", "Back to settings") :
                        (model.simulated ? localized("进入预览", "Open preview") : localized("开始使用", "Get started")))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity).frame(height: 37)
                    .background(Color.amber, in: RoundedRectangle(cornerRadius: 11))
                    .contentShape(Rectangle())
            }.padding(.horizontal, 17).padding(.bottom, 17).keyboardShortcut(.defaultAction)
        }
    }
}

struct PreferencesPanel: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var desktop: DesktopSettings

    private var finishDescription: String {
        if model.finishOverride != nil {
            return localized("仅更改预览外观", "Changes the preview only")
        }
        if let finish = model.detectedEnclosure {
            return localized("已识别 · ", "Detected · ") + finish.title
        }
        return localized("未识别，暂用深空黑", "Unknown · Using Space Black")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(localized("设置", "Settings")).font(.system(size: 17, weight: .semibold))
                Spacer()
                Button(localized("完成", "Done")) { model.page = .controls }
                    .fontWeight(.semibold).foregroundStyle(Color.amber)
                    .keyboardShortcut(.defaultAction)
            }.padding(.horizontal, 20).frame(height: 55)
            PreviewCard(model: model, showLevel: false).padding(.horizontal, 16)

            VStack(spacing: 12) {
                HStack {
                    Text(localized("机身外观", "Finish")).fontWeight(.medium)
                    Spacer()
                    Text(finishDescription).font(.system(size: 12)).foregroundStyle(Color.muted)
                }
                HStack(spacing: 6) {
                    finishOption(nil)
                    ForEach(Enclosure.allCases, id: \.self) { finishOption($0) }
                }
                Divider().padding(.vertical, 1)
                HStack {
                    rowLabel("power", localized("登录时启动", "Launch at login"))
                    Spacer()
                    Toggle("", isOn: Binding(get: { desktop.login == .enabled || desktop.login == .requiresApproval },
                                             set: desktop.setLogin))
                        .toggleStyle(.switch).controlSize(.small).labelsHidden().disabled(!desktop.enabled)
                        .accessibilityLabel(localized("登录时启动", "Launch at login"))
                }
                if desktop.login == .requiresApproval {
                    Button(localized("需要批准，打开系统设置", "Approval needed. Open System Settings"),
                           action: desktop.openLoginSettings).foregroundStyle(Color.amber)
                }
                if let issue = desktop.loginIssue { message(issue) }
                HStack {
                    rowLabel("command", localized("全局亮灭快捷键", "Toggle shortcut"))
                    Spacer()
                    Menu {
                        Picker("", selection: Binding(get: { desktop.shortcut }, set: desktop.setShortcut)) {
                            ForEach(PowerShortcut.allCases, id: \.self) { key in
                                Text(key.title).tag(key)
                            }
                        }.labelsHidden()
                    } label: {
                        HStack(spacing: 5) {
                            Text(desktop.shortcut.title)
                            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10))
                        }
                        .padding(.horizontal, 10).frame(height: 26)
                        .background(.white.opacity(0.08), in: Capsule())
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .disabled(!desktop.enabled)
                    .accessibilityLabel(localized("全局亮灭快捷键", "Global power shortcut"))
                    .accessibilityValue(desktop.shortcut.title)
                }
                if let issue = desktop.shortcutIssue { message(issue) }
                if !desktop.enabled {
                    message(localized("在正常启动的应用中设置自启和快捷键。",
                                      "Launch normally to set login and shortcut options."))
                } else if desktop.hasControl {
                    Divider()
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: "switch.2").frame(width: 16)
                        Text(localized("在控制中心点「编辑控制」，搜索 Afterglow，添加「切换背盖灯」。",
                                       "In Control Center, select Edit Controls. Search for Afterglow and add Toggle lid light."))
                            .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }.font(.system(size: 12)).foregroundStyle(Color.muted)
                }
            }.padding(.horizontal, 20).padding(.vertical, 15)

            Button { model.page = .guide } label: {
                HStack {
                    Image(systemName: "laptopcomputer")
                    Text(localized("设备与使用指南", "Device & quick start"))
                    Spacer()
                    Text(model.simulated ? localized("仅预览", "Preview only") : "PROLED XDR")
                        .foregroundStyle(Color.muted)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.muted)
                }.font(.system(size: 12)).padding(.horizontal, 20).frame(height: 42)
                    .background(.white.opacity(0.045)).contentShape(Rectangle())
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            desktop.refresh()
        }
    }

    private func rowLabel(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).foregroundStyle(Color.muted).frame(width: 16)
            Text(text)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text).foregroundStyle(Color.amber).font(.system(size: 12))
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func finishOption(_ item: Enclosure?) -> some View {
        let selected = item == model.finishOverride
        return Button { model.finishOverride = item } label: {
            HStack(spacing: 5) {
                if let item {
                    Circle().fill(item.metal).overlay(Circle().stroke(.white.opacity(0.4), lineWidth: 0.7))
                        .frame(width: 12, height: 12)
                } else {
                    Image(systemName: "laptopcomputer")
                }
                Text(item?.title ?? localized("自动", "Auto")).lineLimit(1).minimumScaleFactor(0.88)
            }
            .font(.system(size: 12, weight: .medium))
            .frame(maxWidth: .infinity).frame(height: 32)
            .foregroundStyle(selected ? Color.amber : .white)
            .background(selected ? Color.amber.opacity(0.14) : .white.opacity(0.07),
                        in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(selected ? Color.amber : .clear))
            .contentShape(Rectangle())
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
}
