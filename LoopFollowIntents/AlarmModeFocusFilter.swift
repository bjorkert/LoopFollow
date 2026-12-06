// LoopFollow
// AlarmModeFocusFilter.swift

import AppIntents
import Foundation
import UserNotifications

/// The alarm modes a Focus can select. A test set: the modes are fixed here.
enum FocusAlarmMode: String, AppEnum {
    case weekend
    case night
    case school

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Alarm Mode"
    static let caseDisplayRepresentations: [FocusAlarmMode: DisplayRepresentation] = [
        .weekend: "Weekend",
        .night: "Night",
        .school: "School",
    ]
}

/// LoopFollow's Focus filter. iOS runs `perform()` when a Focus that has the filter
/// turns on, with the chosen mode, and when it turns off, with the mode unset.
/// Each run is logged to the App Group, posts a notification, and calls the hub's
/// status endpoint to show whether the extension reaches the network.
struct AlarmModeFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Set Alarm Mode"
    static let description: IntentDescription? = "Selects the LoopFollow alarm mode while this Focus is on."

    @Parameter(title: "Alarm Mode")
    var mode: FocusAlarmMode?

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Alarm Mode", subtitle: "\(mode.map { FocusAlarmMode.caseDisplayRepresentations[$0]?.title ?? "" } ?? "Default")")
    }

    func perform() async throws -> some IntentResult {
        let started = Date()
        let modeName = mode?.rawValue ?? "default"
        let hubURL = FocusFilterLog.hubURL
        FocusFilterLog.write("perform mode=\(modeName) pid=\(ProcessInfo.processInfo.processIdentifier) groupDefaults=\(FocusFilterLog.defaults == nil ? "unavailable" : "ok") hubURL=\(hubURL == nil ? "none" : "set")")

        var hubResult = "no hub"
        if let hubURL, let url = URL(string: hubURL)?.appendingPathComponent("status") {
            var request = URLRequest(url: url, timeoutInterval: 15)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                hubResult = "hub \(code) in \(Int(Date().timeIntervalSince(started) * 1000)) ms"
            } catch {
                hubResult = "hub error \(error.localizedDescription)"
            }
        }
        FocusFilterLog.write("perform mode=\(modeName) \(hubResult)")

        let content = UNMutableNotificationContent()
        content.title = "Focus filter ran"
        content.body = "Mode: \(modeName), \(hubResult)"
        let request = UNNotificationRequest(identifier: "lf-focus-filter-\(started.timeIntervalSince1970)", content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            FocusFilterLog.write("notification failed: \(error.localizedDescription)")
        }
        return .result()
    }
}

/// Appends to Library/Logs/lf-focus-filter.log in the App Group, newest last.
enum FocusFilterLog {
    static let fileName = "lf-focus-filter.log"
    private static let limit = 128 * 1024

    private static var groupID: String? {
        (Bundle.main.object(forInfoDictionaryKey: "LFAppGroupBaseBundleID") as? String).map { "group.\($0)" }
    }

    static var defaults: UserDefaults? {
        groupID.flatMap { UserDefaults(suiteName: $0) }
    }

    /// The hub's address while the app is connected to one (`HubAppGroup.hubURLKey`).
    static var hubURL: String? {
        defaults?.string(forKey: "lfhubURL").flatMap { $0.isEmpty ? nil : $0 }
    }

    static func write(_ message: String) {
        guard let groupID,
              let library = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?
              .appendingPathComponent("Library", isDirectory: true)
        else { return }
        let directory = library.appendingPathComponent("Logs", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(fileName)
        if let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int, size > limit,
           let data = try? Data(contentsOf: url)
        {
            var kept = data.suffix(limit / 2)
            if let newline = kept.firstIndex(of: UInt8(ascii: "\n")) { kept = kept[kept.index(after: newline)...] }
            try? Data(kept).write(to: url, options: .atomic)
        }
        let line = Data("\(ISO8601DateFormatter().string(from: Date())) \(message)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(line)
            try? handle.close()
        } else {
            try? line.write(to: url, options: .completeFileProtectionUntilFirstUserAuthentication)
        }
    }
}
