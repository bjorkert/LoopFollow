// LoopFollow
// AlarmModesView.swift

import SwiftUI

/// The alarm modes: add, rename and delete. Default is built in and cannot be deleted.
struct AlarmModesView: View {
    @ObservedObject private var cfgStore = Storage.shared.alarmConfiguration
    @ObservedObject private var modeMonitor = AlarmModeMonitor.shared

    @State private var adding = false
    @State private var renaming: AlarmMode?
    @State private var nameText = ""
    @State private var deleting: AlarmMode?

    private var modes: [AlarmMode] { cfgStore.value.allModes }

    var body: some View {
        Form {
            Section(
                header: Text("Modes"),
                footer: Text("Default applies when no Focus with a LoopFollow alarm mode is on. Each alarm has a level in every mode; set it in the alarm's settings. A new mode starts with the levels of Default.")
            ) {
                ForEach(modes) { mode in
                    Button {
                        renaming = mode
                        nameText = mode.name
                    } label: {
                        HStack {
                            Label(mode.name, systemImage: mode.icon)
                            Spacer()
                            if mode.isDefault {
                                Text("Built in").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .deleteDisabled(mode.isDefault)
                }
                .onDelete { offsets in
                    deleting = offsets.map { modes[$0] }.first { !$0.isDefault }
                }

                if modes.count < AlarmMode.maxCount {
                    Button {
                        nameText = ""
                        adding = true
                    } label: {
                        Label("Add Mode", systemImage: "plus.circle")
                    }
                }
            }
        }
        .navigationBarTitle("Alarm Modes", displayMode: .inline)
        .alert("New Mode", isPresented: $adding) {
            TextField("Name", text: $nameText)
            Button("Add") { add() }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Rename Mode", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $nameText)
            Button("Save") { rename() }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .alert(
            "Delete \(deleting?.name ?? "")?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { mode in
            Button("Delete", role: .destructive) { delete(mode) }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: { mode in
            Text((modeMonitor.focusModeID == mode.id ? "A Focus on this iPhone uses this mode." : "A Focus may use this mode.")
                + " After deleting it, that Focus will use Default. Remove or change the LoopFollow filter in iOS Settings → Focus.")
        }
    }

    private func trimmed(_ text: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    private func add() {
        guard let name = trimmed(nameText) else { return }
        var config = cfgStore.value
        var alarms = Storage.shared.alarms.value
        guard AlarmModeEditing.addMode(named: name, config: &config, alarms: &alarms) != nil else { return }
        Storage.shared.alarms.value = alarms
        cfgStore.value = config
    }

    private func rename() {
        defer { renaming = nil }
        guard let mode = renaming, let name = trimmed(nameText) else { return }
        AlarmModeEditing.renameMode(mode.id, to: name, config: &cfgStore.value)
    }

    private func delete(_ mode: AlarmMode) {
        deleting = nil
        var config = cfgStore.value
        var alarms = Storage.shared.alarms.value
        AlarmModeEditing.deleteMode(mode.id, config: &config, alarms: &alarms)
        Storage.shared.alarms.value = alarms
        cfgStore.value = config
    }
}
