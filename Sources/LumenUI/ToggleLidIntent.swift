#if compiler(>=6.4)
import AppIntents
import Foundation

/// Shared by the app and Control Center. Only the app owns a light connection.
@available(macOS 27, *)
struct ToggleLidIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle lid light"
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    static var supportedModes: IntentModes { .background }
    static var isDiscoverable: Bool { false }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }

    @MainActor static var toggle: (() -> Bool)?

    @MainActor
    func perform() async throws -> some IntentResult {
        guard Self.toggle?() == true else { throw NotReady() }
        return .result()
    }

    private struct NotReady: LocalizedError {
        var errorDescription: String? {
            String(localized: "Open Afterglow to check the lid light.")
        }
    }
}
#endif
