import AppKit
import LumenKit
import SwiftUI

/// The menu bar and header use different optical sizes. Keeping the two small
/// vectors inline also makes them available when running a bare SwiftPM build.
@MainActor
struct HaloMark: View {
    static let compact = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18" width="18" height="18">
          <path d="M.96 14.22 7.22 2.72C7.97 1.25 10.03 1.25 10.78 2.72l6.26 11.5a1.36 1.36 0 0 1-2.4 1.3L9 4.8 3.36 15.52a1.36 1.36 0 0 1-2.4-1.3Z"/>
          <path d="M8.78 8.59Q9 7.59 9.22 8.59C9.79 10.35 10.03 11.02 11.49 11.5Q12.17 11.75 11.49 12C10.03 12.48 9.79 13.15 9.22 14.91Q9 15.91 8.78 14.91C8.21 13.15 7.97 12.48 6.51 12Q5.83 11.75 6.51 11.5C7.97 11.02 8.21 10.35 8.78 8.59Z"/>
        </svg>
        """
    static let header = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 116" width="22" height="20">
          <path fill="#fff6e5" d="M7.5 95.9 50.6 13.5C56.4 2.35 71.6 2.35 77.4 13.5L120.5 95.9A9.2 9.2 0 0 1 104.1 104.25L66.16 29.35C65.21 27.48 62.79 27.48 61.84 29.35L23.9 104.25A9.2 9.2 0 0 1 7.5 95.9Z"/>
          <path fill="#ffb55e" d="M63.12 52.3Q64 47.7 64.88 52.3C67.98 68.62 71.59 72.04 82.94 75.08Q86.4 76 82.94 76.92C71.59 79.96 67.98 83.38 64.88 99.7Q64 104.3 63.12 99.7C60.02 83.38 56.41 79.96 45.06 76.92Q41.6 76 45.06 75.08C56.41 72.04 60.02 68.62 63.12 52.3Z"/>
        </svg>
        """

    private static let status: NSImage = {
        let mark = NSImage(data: Data(compact.utf8))
            ?? NSImage(systemSymbolName: "sparkle", accessibilityDescription: nil)
            ?? NSImage(size: NSSize(width: 18, height: 18))
        mark.size = NSSize(width: 18, height: 18)
        mark.accessibilityDescription = "Afterglow"
        mark.isTemplate = true
        return mark
    }()

    private static let wordmark = NSImage(data: Data(header.utf8)) ?? status

    static func statusIcon(onBreak: Bool = false) -> NSImage {
        guard onBreak, let cup = NSImage(systemSymbolName: "cup.and.saucer.fill",
                                        accessibilityDescription: localized("休息一下吧", "Take a break"))
        else { return status }
        cup.isTemplate = true
        return cup
    }

    var body: some View {
        Image(nsImage: Self.wordmark)
            .resizable().frame(width: 22, height: 20)
            .accessibilityHidden(true)
    }
}
