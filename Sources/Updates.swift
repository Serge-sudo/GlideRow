import SwiftUI

enum ReleaseFeed {
    static let repository = "Serge-sudo/GlideRow"
    // Only use the original GitHub path if the new repository name is not yet live.
    private static let previousRepository = "Serge-sudo/EdgeKeys"
    static let releases = URL(string: "https://github.com/\(previousRepository)/releases")!
    static let archive = "GlideRow-macOS-arm64.zip"

    enum Result: Equatable {
        case current
        case available(version: String, page: URL, download: URL?)
    }

    enum Failure: Error {
        case invalid, unavailable, rateLimit
    }

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
            let state: String
        }
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }

    // Accept only stable numeric versions, with an optional leading v and patch.
    // Compare whole components so 2.10 is newer than 2.9 and 2.0 equals 2.0.0.
    static func numbers(_ version: String) throws -> [Int] {
        let text = version.dropFirst(version.hasPrefix("v") ? 1 : 0)
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(parts.count) else { throw Failure.invalid }
        var result = try parts.map { part -> Int in
            guard part.utf8.allSatisfy({ (48...57).contains($0) }), let n = Int(part),
                  String(n) == part else { throw Failure.invalid }
            return n
        }
        if result.count == 2 { result.append(0) }
        return result
    }

    static func check(installed: String,
                      fetch: (URLRequest) async throws -> (Data, URLResponse)) async throws -> Result {
        if let result = try await lookup(repository, installed: installed, fetch: fetch) {
            return result
        }
        guard let result = try await lookup(previousRepository, installed: installed, fetch: fetch) else {
            throw Failure.unavailable
        }
        return result
    }

    private static func lookup(_ name: String, installed: String,
                               fetch: (URLRequest) async throws -> (Data, URLResponse)) async throws -> Result? {
        let endpoint = URL(string: "https://api.github.com/repos/\(name)/releases/latest")!
        let releases = URL(string: "https://github.com/\(name)/releases")!
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("GlideRow", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await fetch(request)
        guard let http = response as? HTTPURLResponse, http.url == endpoint else { throw Failure.invalid }
        switch http.statusCode {
        case 200: break
        case 404: return nil
        case 403, 429: throw Failure.rateLimit
        default: throw Failure.unavailable
        }
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              !release.draft, !release.prerelease else { throw Failure.invalid }
        let tag = release.tag_name
        let current = try numbers(installed), latest = try numbers(tag)
        guard current.lexicographicallyPrecedes(latest) else { return .current }

        // Construct the only URLs we can open locally. Never open arbitrary URLs
        // from the feed, even if the release has an asset with the right name.
        let page = releases.appendingPathComponent("tag/\(tag)")
        let expected = releases.appendingPathComponent("download/\(tag)/\(archive)")
        let ready = release.assets.contains {
            $0.name == archive && $0.state == "uploaded" && $0.browser_download_url == expected.absoluteString
        }
        return .available(version: String(tag.dropFirst(tag.hasPrefix("v") ? 1 : 0)),
                          page: page, download: ready ? expected : nil)
    }
}

@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
    @Published private(set) var checking = false

    // No background polling. Only the two explicit menu actions call this method.
    func check() {
        guard !checking else { return }
        checking = true
        Task {
            defer { checking = false }
            let config = URLSessionConfiguration.ephemeral
            config.httpCookieStorage = nil
            config.urlCredentialStorage = nil
            config.timeoutIntervalForResource = 20
            let session = URLSession(configuration: config)
            defer { session.invalidateAndCancel() }
            do {
                let result = try await ReleaseFeed.check(installed: version) { try await session.data(for: $0) }
                switch result {
                case .current:
                    present("GlideRow is up to date", "You’re using GlideRow \(version).")
                case .available(let latest, let page, let url):
                    let details = url == nil
                        ? "The Mac download is unavailable. Check the release page for details."
                        : "After downloading, unzip the archive, quit GlideRow, replace the old app, then reopen it. Your layout stays saved. macOS may ask for Accessibility access again."
                    present("GlideRow \(latest) is available", "Installed version \(version)\n\n\(details)",
                            page: page, download: url)
                }
            } catch {
                let reason: String
                switch error {
                case ReleaseFeed.Failure.rateLimit:
                    reason = "GitHub is limiting requests. Try again later or visit the releases page."
                case is URLError:
                    reason = "Couldn’t reach GitHub. Check your internet connection and try again."
                default:
                    reason = "GitHub didn’t return a stable release. You can check the releases page manually."
                }
                present("Couldn’t check for updates", reason)
            }
        }
    }

    private func present(_ title: String, _ details: String,
                         page: URL = ReleaseFeed.releases, download: URL? = nil) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = details
        alert.addButton(withTitle: download == nil ? "OK" : "Download Update")
        alert.addButton(withTitle: "View Releases")
        if download != nil { alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}" }
        NSApp.activate()
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            if let download { NSWorkspace.shared.open(download) }
        case .alertSecondButtonReturn: NSWorkspace.shared.open(page)
        default: break
        }
    }
}
