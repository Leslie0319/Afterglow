import LumenKit
import SwiftUI

/// Only official, stable community builds qualify. Never execute downloaded code.
struct CommunityFeed {
    struct Version: Comparable {
        let parts: [Int]
        init?(_ raw: String) {
            let fields = raw.split(separator:".",omittingEmptySubsequences:false)
            guard fields.count == 3 else { return nil }
            let values = fields.compactMap { Int($0) }
            guard values.count == 3, values.allSatisfy({ $0 >= 0 }),
                  values.map(String.init).joined(separator:".") == raw else { return nil }
            parts = values
        }
        var text: String { parts.map(String.init).joined(separator:".") }
        static func <(lhs:Self, rhs:Self) -> Bool { lhs.parts.lexicographicallyPrecedes(rhs.parts) }
        var url: URL { URL(string:"https://github.com/Leslie0319/Afterglow/releases/tag/v" + text)! }
    }

    private struct Release: Decodable {
        struct Asset: Decodable { let name, state: String; let size: Int }
        let tag_name: String
        let draft, prerelease: Bool
        let assets: [Asset]
    }

    enum Result: Equatable { case none, current, newer(Version), rateLimited }

    static func response(_ data: Data, status: Int, remaining: String?, installed: Version) throws -> Result {
        if status == 429 || (status == 403 && remaining == "0") { return .rateLimited }
        guard status == 200 else { throw URLError(.badServerResponse) }
        return try compare(data, installed:installed)
    }
    static func compare(_ bytes: Data, installed: Version) throws -> Result {
        let releases = try JSONDecoder().decode([Release].self,from:bytes)
        let newest = releases.compactMap { release -> Version? in
            guard !release.draft, !release.prerelease, release.tag_name.first == "v",
                  let v = Version(String(release.tag_name.dropFirst())) else { return nil }
            let names = release.assets.filter { $0.state == "uploaded" && $0.size > 0 }.map(\.name)
            guard names.contains("Afterglow-\(v.text)-arm64.dmg"), names.contains("SHA256SUMS") else { return nil }
            return v
        }.max()
        guard let newest else { return .none }
        return newest > installed ? .newer(newest) : .current
    }

    static func check(installed: Version) async throws -> Result {
        let url = URL(string:"https://api.github.com/repos/Leslie0319/Afterglow/releases?per_page=30")!
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        let session = URLSession(configuration:config)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url:url,timeoutInterval:12)
        request.setValue("Afterglow-Community",forHTTPHeaderField:"User-Agent")
        request.setValue("application/vnd.github+json",forHTTPHeaderField:"Accept")
        let (bytes,response) = try await session.data(for:request)
        guard response.url == url, let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        return try Self.response(bytes, status:http.statusCode,
                                 remaining:http.value(forHTTPHeaderField:"X-RateLimit-Remaining"), installed:installed)
    }
}

struct CommunityUpdates: View {
    private let version = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String
    @State private var limited = false
    @State private var checking = false
    @State private var status = ""
    @State private var available: CommunityFeed.Version?

    var body: some View {
        if let version, let installed = CommunityFeed.Version(version) {
            HStack(spacing:8) {
                Image(systemName:"arrow.triangle.2.circlepath").foregroundStyle(Color.muted).frame(width:16)
                Text("v" + version).monospacedDigit()
                Spacer()
                if limited {
                    Text(localized("请求受限","Rate limited")).foregroundStyle(Color.muted)
                    Link(localized("查看发布页 ↗","View releases ↗"),
                         destination:URL(string:"https://github.com/Leslie0319/Afterglow/releases")!)
                        .foregroundStyle(Color.amber)
                } else if let available {
                    Link(localized("查看新版 ", "View update ") + available.text + " ↗", destination:available.url)
                        .foregroundStyle(Color.amber)
                } else {
                    Button(checking ? localized("正在检查…","Checking…") :
                            (status.isEmpty ? localized("检查更新","Check for updates") : status)) {
                        checking = true
                        Task {
                            defer { checking = false }
                            do {
                                switch try await CommunityFeed.check(installed:installed) {
                                case .rateLimited: limited = true
                                case .none: status = localized("暂无正式版 · 重查","No releases · Retry")
                                case .current: status = localized("已是最新 · 重查","Up to date · Recheck")
                                case .newer(let version): available = version
                                }
                            } catch { status = localized("检查失败 · 重试","Check failed · Retry") }
                        }
                    }.disabled(checking).foregroundStyle(Color.amber)
                        .help(localized("仅点击时查询 GitHub，不会自动安装。",
                                        "Checks GitHub on request. No automatic installation."))
                }
            }.font(.system(size:12))
        }
    }
}
