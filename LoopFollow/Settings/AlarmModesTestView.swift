// LoopFollow
// AlarmModesTestView.swift

import AppIntents
import SwiftUI

/// Test screen for the Focus filter: lists the alarm modes the filter offers (the
/// app's modes without Default, mirrored to the App Group), reads the filter's current
/// value as the app sees it, and shows the filter log.
struct AlarmModesTestView: View {
    @State private var modes: [AlarmModeItem] = AlarmModeStore.offered()
    @State private var current = "not read"
    @State private var log = ""

    var body: some View {
        Form {
            Section(header: Text("Modes the filter offers"), footer: Text("Edit the modes under Alarms → Alarm Settings → Modes, with alarm times following Focus.")) {
                if modes.isEmpty {
                    Text("none").foregroundStyle(.secondary)
                }
                ForEach(modes) { mode in
                    VStack(alignment: .leading) {
                        Text(mode.name)
                        Text(mode.id).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Button("Mirror again") {
                    AlarmModeMonitor.mirror(Storage.shared.alarmConfiguration.value)
                    modes = AlarmModeStore.offered()
                }
            }

            Section(header: Text("Filter as the app reads it")) {
                Text(current).font(.footnote)
                Button("Read current filter") { Task { await readCurrent() } }
            }

            Section(header: Text("Filter log")) {
                Text(log.isEmpty ? "empty" : log).font(.caption2.monospaced())
                Button("Refresh log") { log = FocusFilterLog.tail(20) }
            }
        }
        .navigationBarTitle("Alarm Modes (Focus test)", displayMode: .inline)
        .task {
            await readCurrent()
            log = FocusFilterLog.tail(20)
        }
    }

    private func readCurrent() async {
        do {
            let filter = try await AlarmModeFocusFilter.current
            current = "mode=\(filter.mode.map { "\($0.name) id=\($0.id)" } ?? "none (Default)") at \(Date().formatted(date: .omitted, time: .standard))"
        } catch {
            current = "error: \(error.localizedDescription)"
        }
        FocusFilterLog.write("app read current: \(current) \(FocusFilterLog.process)")
        log = FocusFilterLog.tail(20)
    }
}
