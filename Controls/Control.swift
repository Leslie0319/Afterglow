import AppIntents
import SwiftUI
import WidgetKit

@main
struct AfterglowControls: WidgetBundle {
    var body: some Widget { LidControl() }
}

struct LidControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: (Bundle.main.bundleIdentifier ?? "Afterglow") + ".toggle") {
            ControlWidgetButton(action: ToggleLidIntent()) {
                Label("Lid light", systemImage: "sun.horizon.fill")
            }
        }
        .displayName("Toggle lid light")
        .description("Turn the light off or return to the last effect.")
    }
}
