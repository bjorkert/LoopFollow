// LoopFollow
// AlarmModeFocusFilter.swift

import AppIntents
import Foundation
import UserNotifications

/// An alarm mode as the Focus filter's parameter.
struct AlarmModeEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Alarm Mode"
    static let defaultQuery = AlarmModeQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

/// Lists the modes from the App Group. An id that is no longer in the list is not returned.
struct AlarmModeQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [AlarmModeEntity] {
        let modes = AlarmModeStore.load()
        FocusFilterLog.write("query entities(for: \(identifiers)) \(FocusFilterLog.process)")
        return identifiers.compactMap { id in modes.first { $0.id == id }.map { AlarmModeEntity(id: $0.id, name: $0.name) } }
    }

    func suggestedEntities() async throws -> [AlarmModeEntity] {
        AlarmModeStore.load().map { AlarmModeEntity(id: $0.id, name: $0.name) }
    }
}

/// LoopFollow's Focus filter. iOS runs `perform()` when a Focus that has the filter
/// turns on, with the chosen mode, and when it turns off, with the mode unset.
/// Each run is logged to the App Group, posts a notification, and calls the hub's
/// status endpoint to show whether the filter reaches the network.
struct AlarmModeFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Set Alarm Mode"
    static let description: IntentDescription? = "Selects the LoopFollow alarm mode while this Focus is on."

    @Parameter(title: "Alarm Mode")
    var mode: AlarmModeEntity?

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Alarm Mode", subtitle: "\(mode?.name ?? "Default")")
    }

    func perform() async throws -> some IntentResult {
        let started = Date()
        let known = mode.map { m in AlarmModeStore.load().contains { $0.id == m.id } }
        let modeText = mode.map { "\($0.name) id=\($0.id) known=\(known == true)" } ?? "default"
        let hubURL = AlarmModeStore.hubURL
        FocusFilterLog.write("perform mode=\(modeText) \(FocusFilterLog.process) groupDefaults=\(AlarmModeStore.defaults == nil ? "unavailable" : "ok") hubURL=\(hubURL == nil ? "none" : "set")")

        var hubResult = "no hub"
        if AlarmModeReporter.modeToken != nil {
            hubResult = await AlarmModeReporter.report(modeID: mode?.id, reportedAt: started)
        } else if let hubURL, let url = URL(string: hubURL)?.appendingPathComponent("status") {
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
        FocusFilterLog.write("perform mode=\(modeText) \(hubResult)")

        let content = UNMutableNotificationContent()
        content.title = "Focus filter ran"
        content.body = "Mode: \(mode?.name ?? "Default"), \(hubResult)"
        let request = UNNotificationRequest(identifier: "lf-focus-filter-\(started.timeIntervalSince1970)", content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            FocusFilterLog.write("notification failed: \(error.localizedDescription)")
        }
        return .result()
    }
}
