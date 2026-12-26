import SwiftUI
import LumenKit

extension Color {
    static let amber = Color(red: 1.00, green: 0.71, blue: 0.44)
    static let muted = Color(red: 0.72, green: 0.71, blue: 0.73)
    static let ink = Color(red: 0.085, green: 0.082, blue: 0.099)
    static let mintLight = Color(red: 0.45, green: 0.83, blue: 0.70)
}

extension Enclosure {
    var title: String {
        self == .silver ? localized("银色", "Silver") : localized("深空黑", "Space Black")
    }

    var metal: LinearGradient {
        let stops: [Double] = self == .silver ? [0.92, 0.78, 0.685, 0.76] : [0.385, 0.234, 0.164, 0.218]
        return LinearGradient(colors: stops.map { Color(red: $0, green: $0 + 0.006, blue: $0 + 0.022) },
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// A diagram of the hardware. The logo and its reflection share the measured
/// relative level. Neither the enclosure nor the LED changes hue.
struct LidPreview: View {
    let enclosure: Enclosure
    let level: Double
    private var light: Double { min(1, max(0, level)) }
    // Compress highlights inside the mark. Its halo is dimmer than its core
    // even on a light enclosure. The displayed percentage remains linear.
    private var core: Double { 1 - 0.925 * pow(1 - light, enclosure == .silver ? 3.2 : 2.1) }
    private var halo: Double { light * (enclosure == .silver ? 0.63 : 0.90) }
    private let outline = RoundedRectangle(cornerRadius: 8, style: .continuous)

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(white: 0.205), Color(white: 0.089), Color(white: 0.046)],
                           center: UnitPoint(x: 0.47, y: 0.20), startRadius: 3, endRadius: 180)
            ZStack {
                outline.fill(enclosure.metal)
                    .overlay(outline.strokeBorder(LinearGradient(
                        colors: [.white.opacity(0.67), .white.opacity(0.09), .black.opacity(0.8)],
                        startPoint: .top, endPoint: .bottom), lineWidth: 0.95))
                    .shadow(color: .black.opacity(0.8), radius: 9, y: 7)
                Capsule().fill(Color(white: 0.09)).frame(width: 154, height: 3).offset(y: 52.5)
                Capsule().fill(LinearGradient(colors: [.clear, .white.opacity(0.30), .clear],
                                              startPoint: .leading, endPoint: .trailing))
                    .frame(width: 168, height: 0.6).offset(y: 50.3)
                Circle().fill(RadialGradient(colors: [.white.opacity(0.58), .white.opacity(0.13), .clear],
                                             center: .center, startRadius: 0, endRadius: 51))
                    .frame(width: 104, height: 104).opacity(halo)
                Image(systemName: "apple.logo")
                    .font(.system(size: 29, weight: .regular))
                    .foregroundStyle(Color(white: core))
                    .shadow(color: .black.opacity(0.28 * (1 - light)), radius: 0.6, y: 0.5)
                    .shadow(color: .white.opacity(0.92 * halo), radius: 3)
                    .shadow(color: .white.opacity(0.70 * halo), radius: 9)
                    .shadow(color: .white.opacity(0.54 * halo), radius: 19)
                    .offset(y: -1)
            }.frame(width: 178, height: 110).offset(y: -6)
        }
        .accessibilityHidden(true)
    }
}

struct PreviewCard: View {
    @ObservedObject var model: PanelModel
    var showLevel: Bool = true

    var body: some View {
        ZStack(alignment: .bottom) {
            LidPreview(enclosure: model.enclosure, level: model.level)
            if showLevel {
                HStack(alignment: .lastTextBaseline) {
                    Text(model.title).font(.system(size: 14, weight: .medium))
                    Spacer()
                    Text(model.mode == "system" ? "AUTO" : "\(Int((model.level * 100).rounded()))%")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.amber)
                }.padding(.horizontal, 13).padding(.bottom, 9)
            }
        }
        .frame(height: 143)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.09)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(model.enclosure.title + " · " + localized("背盖灯预览", "Lid light preview"))
        .accessibilityValue(showLevel ? model.title + (model.mode == "system" ? "" : " \(Int((model.level * 100).rounded()))%") : "")
    }
}
