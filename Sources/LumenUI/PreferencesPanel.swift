import AppKit
import LumenKit
import SwiftUI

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
                if !model.hasExtras { CommunityUpdates() }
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
