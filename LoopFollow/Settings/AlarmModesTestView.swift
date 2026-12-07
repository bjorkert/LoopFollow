// LoopFollow
// AlarmModesTestView.swift

import AppIntents
import SwiftUI

/// Test screen for the Focus filter: edits the alarm mode list the filter offers,
/// reads the filter's current value as the app sees it, and shows the filter log.
struct AlarmModesTestView: View {
    @State private var modes: [AlarmModeItem] = AlarmModeStore.load()
    @State private var newName = ""
    @State private var renaming: AlarmModeItem?
    @State private var renameText = ""
    @State private var current = "not read"
    @State private var log = ""

    var body: some View {
        Form {
            Section(header: Text("Modes"), footer: Text("These are the modes the LoopFollow Focus filter offers in Settings → Focus.")) {
                ForEach(modes) { mode in
                    Button {
                        renaming = mode
                        renameText = mode.name
                    } label: {
                        VStack(alignment: .leading) {
                            Text(mode.name)
                            Text(mode.id).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    let removed = offsets.map { modes[$0] }
                    modes.remove(atOffsets: offsets)
                    save("deleted \(removed.map { "\($0.name) id=\($0.id)" })")
                }
                HStack {
                    TextField("New mode", text: $newName)
                    Button("Add") {
                        let name = newName.trimmingCharacters(in: .whitespaces)
                        guard !name.isEmpty else { return }
                        let mode = AlarmModeItem(id: UUID().uuidString, name: name)
                        modes.append(mode)
                        newName = ""
                        save("added \(mode.name) id=\(mode.id)")
                    }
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
        .alert("Rename mode", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $renameText)
            Button("Save") {
                if let target = renaming, let index = modes.firstIndex(of: target) {
                    modes[index].name = renameText
                    save("renamed \(target.name) to \(renameText) id=\(target.id)")
                }
                renaming = nil
            }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .task {
            await readCurrent()
            log = FocusFilterLog.tail(20)
        }
    }

    private func save(_ change: String) {
        AlarmModeStore.save(modes)
        FocusFilterLog.write("modes \(change) \(FocusFilterLog.process)")
        log = FocusFilterLog.tail(20)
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
