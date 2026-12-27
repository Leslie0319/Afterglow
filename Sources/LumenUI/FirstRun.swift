import AppKit
import LumenKit
import SwiftUI

private struct PreviewProgress: View {
    let value: Double
    let label: String

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(.white.opacity(0.13))
                .overlay(alignment: .leading) {
                    Capsule().fill(Color.amber).frame(width: proxy.size.width * min(1, max(0, value)))
                }
        }
        .frame(height: 4)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(value.formatted(.percent.precision(.fractionLength(0))))
    }
}

private struct PanelAction: View {
    let title: String
    let icon: String
    var primary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .lineLimit(1).minimumScaleFactor(0.88)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(primary ? Color.ink : Color.white)
                .frame(maxWidth: .infinity).frame(height: 38)
                .background(primary ? Color.amber : .white.opacity(0.09),
                            in: RoundedRectangle(cornerRadius: 11))
                .contentShape(Rectangle())
        }
    }
}

struct WelcomePanel: View {
    @ObservedObject var model: PanelModel
    private var isGuide: Bool { model.page == .guide }
    private var running: Bool { model.lightCheck == .running }
    private var otherMode: Bool { !running && model.mode != "system" }

    private var headline: String {
        if running {
            return model.simulated ? localized("正在预览呼吸灯", "Previewing a breath")
                                   : localized("正在试亮背盖灯", "Testing the lid light")
        }
        if model.lightCheck == .complete {
            return model.simulated ? localized("预览结束", "Preview complete")
                                   : localized("试亮结束，已跟随系统", "Back to Automatic")
        }
        return model.simulated ? localized("灯效仅在屏幕显示", "On-screen light only")
                               : localized("背盖灯可用", "Lid light available")
    }

    private var detail: String {
        if otherMode {
            return localized("正在使用「\(model.title)」。先切回跟随系统，即可单独试灯。",
                             "\(model.title) is active. Switch to Automatic first to test the light.")
        }
        if running {
            return model.simulated ? localized("灯光只在上方预览中变化。", "The light changes only in the preview above.")
                                   : localized("用镜子观察背盖。关闭面板也会结束试亮。",
                                               "Use a mirror to see the lid. Closing the panel ends the test.")
        }
        if model.simulated {
            return model.problem ?? localized("预览只在面板中播放，不会调节背盖灯。",
                                              "Preview the effects here without changing the lid light.")
        }
        return localized("试亮时，背盖上的 Apple 标志会慢慢变暗再亮起，5 秒后恢复系统控制。",
                         "The Apple logo on the lid gently dims and brightens. macOS takes over again after 5 seconds.")
    }

    private var continueTitle: String {
        if isGuide { return localized("返回设置", "Settings") }
        return model.simulated ? localized("进入面板", "Open controls") : localized("开始使用", "Get started")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "sun.horizon.fill").foregroundStyle(Color.amber).font(.system(size: 19))
                Text(isGuide ? localized("设备与使用指南", "Device & quick start")
                             : localized("欢迎使用余晖", "Welcome to Afterglow"))
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(localized("退出", "Quit")) { NSApp.terminate(nil) }
                    .foregroundStyle(Color.muted).keyboardShortcut("q")
            }.padding(.horizontal, 20).frame(height: 55)
            PreviewCard(model: model, showLevel: false)
                .overlay(alignment: .bottom) {
                    if running {
                        PreviewProgress(value: model.progress, label: headline)
                            .padding(.horizontal, 17).padding(.bottom, 10)
                    }
                }
                .padding(.horizontal, 16)

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Label(headline, systemImage: model.simulated ? "eye" : "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(model.simulated ? Color.amber : Color.mintLight)
                    Spacer(minLength: 2)
                    if model.simulated && !model.manualPreview && !running && !otherMode {
                        Button(localized("重试", "Retry")) { model.retry() }
                            .fontWeight(.medium).foregroundStyle(Color.amber)
                    }
                }
                Text(model.deviceDescription).fontWeight(.medium).help(model.identifier)
                Text(detail).foregroundStyle(Color.muted).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 40, alignment: .topLeading)
                if model.simulated && !model.manualPreview && model.hasExtras && !otherMode {
                    Text(localized("开启实时灯效仍会使用本机数据。", "Live effects still use data from this Mac."))
                        .font(.caption).foregroundStyle(Color.muted)
                }
            }.padding(.horizontal, 20).padding(.top, 17).padding(.bottom, 12)

            HStack(spacing: 9) {
                if otherMode {
                    PanelAction(title: localized("跟随系统", "Automatic"), icon: "arrow.counterclockwise") {
                        model.select("system")
                    }
                } else if running {
                    let left = max(1, Int(ceil((1 - model.progress) * 5)))
                    PanelAction(title: localized("停止 · \(left) 秒", "Stop · \(left)s"),
                                icon: "stop.fill", action: model.stopLightCheck)
                        .monospacedDigit().keyboardShortcut(.cancelAction)
                } else {
                    PanelAction(title: model.simulated ? localized("预览 5 秒", "Preview 5s")
                                                       : localized("试亮 5 秒", "Test lid 5s"),
                                icon: "play.fill", action: model.startLightCheck)
                }
                PanelAction(title: continueTitle, icon: isGuide ? "chevron.left" : "arrow.right",
                            primary: true, action: model.dismissWelcome)
                    .keyboardShortcut(.defaultAction)
            }.padding(.horizontal, 16)

            if model.offersPreviews {
                Button { model.openGallery() } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "play.circle.fill").font(.system(size: 16)).foregroundStyle(Color.amber)
                        Text(localized("预览 Pro 灯效", "Preview Pro effects")).fontWeight(.medium)
                        Spacer()
                        Text(localized("无需授权", "No permissions")).foregroundStyle(Color.muted).font(.caption)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.muted)
                    }
                    .padding(.horizontal, 20).frame(height: 41).contentShape(Rectangle())
                }.padding(.top, 6)
            }
            HStack(spacing: 8) {
                Image(systemName: "sun.horizon").accessibilityHidden(true)
                Text(localized("在菜单栏找落日图标。按住 ⌥ 点击可切换亮灭。",
                               "Find the sunset in the menu bar. Option-click it to toggle the light."))
                    .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }.font(.system(size: 12)).foregroundStyle(Color.muted)
                .padding(.horizontal, 20).padding(.vertical, 13)
                .background(.white.opacity(0.045)).padding(.top, model.offersPreviews ? 5 : 17)
        }
    }
}

struct GalleryPanel: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var player: PanelModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { model.closeGallery() } label: {
                    Label(localized("返回", "Back"), systemImage: "chevron.left")
                        .frame(height: 30).contentShape(Rectangle())
                }.keyboardShortcut(.cancelAction).foregroundStyle(Color.amber)
                Spacer()
                Text(localized("Pro 灯效预览", "Pro previews"))
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(localized("仅屏幕", "On screen")).font(.caption).foregroundStyle(Color.muted)
            }.padding(.horizontal, 20).frame(height: 55)
            PreviewCard(model: player, showLevel: player.effect != nil).padding(.horizontal, 16)
            HStack {
                if player.effect != nil {
                    Text(player.caption).fontWeight(.medium).foregroundStyle(Color.amber)
                        .lineLimit(1).minimumScaleFactor(0.85)
                    Spacer()
                    Button { player.select("system") } label: {
                        Label(localized("停止", "Stop"), systemImage: "stop.fill")
                            .padding(.horizontal, 10).frame(height: 27)
                            .background(.white.opacity(0.09), in: Capsule()).contentShape(Capsule())
                    }
                } else {
                    Text(player.problem ?? localized("点选一种灯效，预览 12 秒。", "Select an effect for a 12-second preview."))
                        .foregroundStyle(Color.muted)
                    Spacer()
                }
            }.font(.system(size: 12)).monospacedDigit().frame(height: 37).padding(.horizontal, 20)
            PreviewProgress(value: player.progress, label: localized("预览进度", "Preview progress"))
                .padding(.horizontal, 20)
            EffectGrid(model: player, effects: (player.extras?.modes ?? []).filter(\.allowsDemo), gallery: true)
                .padding(.horizontal, 16).padding(.vertical, 14)
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "hand.raised").foregroundStyle(Color.amber)
                Text(model.mode == "system"
                     ? localized("使用模拟数据，无需权限或激活，不会改变实灯。",
                                 "Uses simulated data. No permissions, activation or lid control required.")
                     : localized("演示使用模拟数据。当前的「\(model.title)」仍在运行。",
                                 "Uses simulated data. Your current mode (\(model.title)) continues running."))
                    .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }.font(.system(size: 12)).foregroundStyle(Color.muted)
                .padding(.horizontal, 20).padding(.vertical, 14).background(.white.opacity(0.04))
        }
    }
}

struct AccessPanel: View {
    @ObservedObject var model: PanelModel
    let item: Effect

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(localized("取消", "Cancel"), action: model.cancelAccess)
                    .keyboardShortcut(.cancelAction).foregroundStyle(Color.muted)
                Spacer()
                Label(localized("数据与权限", "Data & access"), systemImage: "hand.raised")
                    .foregroundStyle(Color.muted).font(.system(size: 12))
            }.frame(height: 53)
            Image(systemName: item.icon)
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(Color.amber).frame(width: 76, height: 76)
                .background(Color.amber.opacity(0.10), in: Circle()).accessibilityHidden(true)
            Text(item.title).font(.system(size: 20, weight: .semibold, design: .rounded))
                .padding(.top, 12).accessibilityAddTraits(.isHeader)
            Text(item.accessNote ?? item.summary)
                .lineSpacing(4).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12).padding(.bottom, 17)
            Divider()
            Text(localized("切换到其他灯效或跟随系统，即可停止读取。",
                           "Choose another effect or Automatic to stop access."))
                .font(.system(size: 12)).foregroundStyle(Color.muted)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 15)
            PanelAction(title: localized("开启实时灯效", "Start live effect"), icon: "play.fill",
                        primary: true, action: model.confirmAccess)
            if model.offersPreviews && item.allowsDemo {
                Button { model.openGallery(startingWith: item) } label: {
                    Text(localized("先看 12 秒模拟预览", "Try a 12-second simulation first"))
                        .fontWeight(.medium).foregroundStyle(Color.amber)
                        .frame(maxWidth: .infinity).frame(height: 37).contentShape(Rectangle())
                }.padding(.top, 4)
            }
        }.padding(.horizontal, 20).padding(.bottom, 14)
    }
}
