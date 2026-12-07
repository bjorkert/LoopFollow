// LoopFollow
// AlarmModesView.swift

import SwiftUI

/// The alarm modes: add, rename and delete. Default is built in and cannot be deleted.
struct AlarmModesView: View {
    @ObservedObject private var cfgStore = Storage.shared.alarmConfiguration
    @ObservedObject private var modeMonitor = AlarmModeMonitor.shared

    @State private var adding = false
    @State private var nameText = ""
    @State private var deleting: AlarmMode?

    private var modes: [AlarmMode] { cfgStore.value.allModes }

    var body: some View {
        Form {
            Section(footer: Text("Default applies when no Focus selects a mode. Set each alarm's level per mode in the alarm's settings.")) {
                ForEach(modes) { mode in
                    NavigationLink {
                        AlarmModeDetailView(modeID: mode.id)
                    } label: {
                        SettingsValueRow(symbol: mode.filledIcon, color: mode.tint, title: mode.name,
                                         value: mode.isDefault ? "Built in" : nil)
                    }
                    .deleteDisabled(mode.isDefault)
                }
                .onDelete { offsets in
                    deleting = offsets.map { modes[$0] }.first { !$0.isDefault }
                }
            }

            if modes.count < AlarmMode.maxCount {
                Section {
                    Button {
                        nameText = ""
                        adding = true
                    } label: {
                        Label("Add Mode", systemImage: "plus")
                    }
                }
            }
        }
        .navigationBarTitle("Modes", displayMode: .inline)
        .alert("New Mode", isPresented: $adding) {
            TextField("Name", text: $nameText)
            Button("Add") { add() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The new mode starts with the levels of Default.")
        }
        .deleteModeAlert(deleting: $deleting, focusModeID: modeMonitor.focusModeID)
    }

    private func add() {
        guard let name = AlarmModeEditing.trimmedName(nameText) else { return }
        var config = cfgStore.value
        var alarms = Storage.shared.alarms.value
        guard AlarmModeEditing.addMode(named: name, config: &config, alarms: &alarms) != nil else { return }
        Storage.shared.alarms.value = alarms
        cfgStore.value = config
    }
}

/// One mode: its name, each alarm's level in it, and deleting it.
struct AlarmModeDetailView: View {
    let modeID: String

    @ObservedObject private var cfgStore = Storage.shared.alarmConfiguration
    @ObservedObject private var alarmStore = Storage.shared.alarms
    @ObservedObject private var modeMonitor = AlarmModeMonitor.shared
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var deleting: AlarmMode?

    private var mode: AlarmMode? { cfgStore.value.mode(withID: modeID) }

    private var alarms: [Alarm] {
        alarmStore.value.filter { $0.type != .temporary }.sorted(by: Alarm.byPriorityThenSpec)
    }

    var body: some View {
        Form {
            Section(footer: mode?.isDefault == true
                ? Text("Default applies when no Focus selects a mode. It cannot be deleted.") : nil)
            {
                TextField("Name", text: $name)
                    .submitLabel(.done)
                    .onSubmit(saveName)
            }

            if !alarms.isEmpty {
                Section(header: Text("Alarms")) {
                    ForEach(alarms) { alarm in
                        HStack {
                            Text(alarm.name)
                            Spacer()
                            Text(alarm.level(inMode: modeID).displayName)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if let mode, !mode.isDefault {
                Section {
                    Button("Delete Mode", role: .destructive) { deleting = mode }
                }
            }
        }
        .navigationTitle(mode?.name ?? "Mode")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { name = mode?.name ?? "" }
        .onDisappear(perform: saveName)
        .deleteModeAlert(deleting: $deleting, focusModeID: modeMonitor.focusModeID) { dismiss() }
    }

    private func saveName() {
        guard let trimmed = AlarmModeEditing.trimmedName(name), trimmed != mode?.name, mode != nil else { return }
        AlarmModeEditing.renameMode(modeID, to: trimmed, config: &cfgStore.value)
    }
}

private extension View {
    /// Confirms deleting a mode, with what happens to a Focus that uses it.
    func deleteModeAlert(deleting: Binding<AlarmMode?>, focusModeID: String?, onDelete: @escaping () -> Void = {}) -> some View {
        alert(
            "Delete \(deleting.wrappedValue?.name ?? "")?",
            isPresented: Binding(get: { deleting.wrappedValue != nil }, set: { if !$0 { deleting.wrappedValue = nil } }),
            presenting: deleting.wrappedValue
        ) { mode in
            Button("Delete", role: .destructive) {
                deleting.wrappedValue = nil
                let store = Storage.shared
                var config = store.alarmConfiguration.value
                var alarms = store.alarms.value
                AlarmModeEditing.deleteMode(mode.id, config: &config, alarms: &alarms)
                store.alarms.value = alarms
                store.alarmConfiguration.value = config
                onDelete()
            }
            Button("Cancel", role: .cancel) { deleting.wrappedValue = nil }
        } message: { mode in
            Text((focusModeID == mode.id ? "A Focus on this iPhone uses this mode." : "A Focus may use this mode.")
                + " After deleting it, that Focus will use Default. Remove or change the LoopFollow filter in iOS Settings → Focus.")
        }
    }
}
