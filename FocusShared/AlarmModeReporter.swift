// LoopFollow
// AlarmModeReporter.swift

import Foundation

/// Reports the Focus filter's alarm mode to LF Hub with the mode token the app keeps
/// in the App Group. The token is good only for setting this device's mode.
enum AlarmModeReporter {
    static let modeTokenKey = "lfhubModeToken"

    static var modeToken: String? {
        AlarmModeStore.defaults?.string(forKey: modeTokenKey).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Sends the mode (nil is Default) and returns a line for the log. A token the hub
    /// does not know (404) is dropped, so the app fetches a new one at its next sync.
    static func report(modeID: String?, reportedAt: Date = Date()) async -> String {
        guard let hubURL = AlarmModeStore.hubURL, let token = modeToken,
              let url = URL(string: hubURL)?.appendingPathComponent("v1/mode").appendingPathComponent(token)
        else { return "not reported: no hub or no mode token" }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let body: [String: Any] = ["modeId": modeID.map { $0 as Any } ?? NSNull(), "reportedAt": formatter.string(from: reportedAt)]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let started = Date()
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            let text = String(data: data.prefix(200), encoding: .utf8) ?? ""
            if code == 404 { AlarmModeStore.defaults?.removeObject(forKey: modeTokenKey) }
            return "reported \(modeID ?? "default"): \(code) in \(Int(Date().timeIntervalSince(started) * 1000)) ms \(text)"
        } catch {
            return "report failed: \(error.localizedDescription)"
        }
    }
}
