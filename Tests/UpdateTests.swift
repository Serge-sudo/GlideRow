import Foundation

// Exercise the release feed with in-memory responses. No network calls, browser,
// update dialogs or filesystem changes are needed to run these tests.
@main
struct UpdateTests {
    static let page = "https://github.com/Serge-sudo/GlideRow/releases"
    static let archive = "GlideRow-macOS-arm64.zip"
    static let api = URL(string: "https://api.github.com/repos/Serge-sudo/GlideRow/releases/latest")!

    static let previousAPI = URL(string: "https://api.github.com/repos/Serge-sudo/EdgeKeys/releases/latest")!

    static func release(tag: String = "v2.10.0", asset: String = archive,
                        url: String? = nil, state: String = "uploaded",
                        prerelease: Bool = false, draft: Bool = false) throws -> Data {
        let download = url ?? "\(page)/download/\(tag)/\(asset)"
        let payload: [String: Any] = [
            "tag_name": tag, "draft": draft, "prerelease": prerelease,
            "html_url": "https://example.org/not-a-release",
            "assets": [["name": asset, "browser_download_url": download, "state": state]]
        ]
        return try JSONSerialization.data(withJSONObject: payload)
    }

    static func check(_ data: Data, installed: String = "2.9", status: Int = 200,
                      endpoint: URL = api) async throws -> ReleaseFeed.Result {
        try await ReleaseFeed.check(installed: installed) { request in
            precondition(request.value(forHTTPHeaderField: "Authorization") == nil)
            if status == 404 && request.url == previousAPI {
                return (data, HTTPURLResponse(url: previousAPI, statusCode: 404, httpVersion: nil, headerFields: nil)!)
            }
            precondition(request.url == api && request.value(forHTTPHeaderField: "User-Agent") == "GlideRow")
            let response = HTTPURLResponse(url: endpoint, statusCode: status, httpVersion: nil, headerFields: nil)!
            return (data, response)
        }
    }

    static func rejected(_ data: Data, status: Int = 200, endpoint: URL = api,
                         as expected: ReleaseFeed.Failure = .invalid) async throws {
        do {
            _ = try await check(data, status: status, endpoint: endpoint)
            preconditionFailure("Invalid feed accepted")
        } catch let failure as ReleaseFeed.Failure {
            precondition(failure == expected)
        }
    }

    static func main() async throws {
        let result = try await check(release())
        let notes = URL(string: "\(page)/tag/v2.10.0")!
        let download = URL(string: "\(page)/download/v2.10.0/\(archive)")!
        precondition(result == .available(version: "2.10.0", page: notes, download: download))
        let previous = "https://github.com/Serge-sudo/EdgeKeys/releases"
        let oldURL = URL(string: "\(previous)/download/v2.10.0/\(archive)")!
        let oldNotes = URL(string: "\(previous)/tag/v2.10.0")!
        var requested = [URL]()
        let transition = try await ReleaseFeed.check(installed: "2.2.0") { request in
            let url = request.url!
            requested.append(url)
            let status = url == api ? 404 : 200
            return (try release(url: oldURL.absoluteString),
                    HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
        precondition(requested == [api, previousAPI])
        precondition(transition == .available(version: "2.10.0", page: oldNotes, download: oldURL))
        let equal = try await check(release(tag: "v2.0.0"), installed: "2.0")
        let newerInstalled = try await check(release(tag: "v2.9.5"), installed: "3.0.0")
        precondition(equal == .current && newerInstalled == .current)
        for tag in ["v2.2.0-beta", "v2.20.0+build", "v2.3.4.5", "v2..0", "v3", "3.04",
                    "v3.9/../", "-1.0", "v3.0?x", "v3.0%2Ffoo", "v3.0#fragment"] {
            try await rejected(release(tag: tag))
        }
        try await rejected(release(prerelease: true))
        try await rejected(release(draft: true))
        try await rejected(Data("not JSON".utf8))
        try await rejected(release(), endpoint: URL(string: "https://example.org")!)
        try await rejected(release(), status: 404, as: .unavailable)
        try await rejected(release(), status: 429, as: .rateLimit)
        try await rejected(release(), status: 503, as: .unavailable)

        let notesOnly = ReleaseFeed.Result.available(version: "2.10.0", page: notes, download: nil)
        for untrusted in [
            oldURL.absoluteString,
            "http://github.com/Serge-sudo/GlideRow/releases/download/v2.10.0/\(archive)",
            "https://github.com.example.org/Serge-sudo/GlideRow/releases/download/v2.10.0/\(archive)",
            "https://github.com/other/GlideRow/releases/download/v2.10.0/\(archive)",
            "\(page)/download/v2.9.0/\(archive)", "\(download)?extra=1", "file:///tmp/\(archive)"
        ] {
            let r = try await check(release(url: untrusted))
            precondition(r == notesOnly)
        }
        let other = try await check(release(asset: "Source.zip"))
        let pending = try await check(release(state: "starter"))
        precondition(other == notesOnly && pending == notesOnly)
        do {
            _ = try await ReleaseFeed.check(installed: "2.0") { _ in throw URLError(.notConnectedToInternet) }
            preconditionFailure("Offline check reported success")
        } catch let error as URLError {
            precondition(error.code == .notConnectedToInternet)
        }
        print("Passed stable release comparisons, trusted asset selection, offline and failure handling.")
    }
}
