// LoopFollow
// AlarmSettingsView.swift

import SwiftUI

struct AlarmSettingsView: View {
    @ObservedObject private var cfgStore = Storage.shared.alarmConfiguration
    @ObservedObject private var modeMonitor = AlarmModeMonitor.shared
    @ObservedObject private var hubInfo = HubClient.shared.hubInfo
    @ObservedObject private var backgroundRefreshType = Storage.shared.backgroundRefreshType
    @State private var pendingSource: AlarmModeSource?

    /// Helper to bind an optional Date? into a non‑optional Date for DatePicker
    private func optDateBinding(_ b: Binding<Date?>) -> Binding<Date> {
        Binding(
            get: { b.wrappedValue ?? Date() },
            set: { b.wrappedValue = $0 }
        )
    }

    private var dayBinding: Binding<Date> {
        Binding(
            get: {
                var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                c.hour = cfgStore.value.dayStart.hour
                c.minute = cfgStore.value.dayStart.minute
                return Calendar.current.date(from: c)!
            },
            set: { d in
                let hc = Calendar.current.dateComponents([.hour, .minute], from: d)
                cfgStore.value.dayStart = TimeOfDay(hour: hc.hour!, minute: hc.minute!)
            }
        )
    }

    private var nightBinding: Binding<Date> {
        Binding(
            get: {
                var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                c.hour = cfgStore.value.nightStart.hour
                c.minute = cfgStore.value.nightStart.minute
                return Calendar.current.date(from: c)!
            },
            set: { d in
                let hc = Calendar.current.dateComponents([.hour, .minute], from: d)
                cfgStore.value.nightStart = TimeOfDay(hour: hc.hour!, minute: hc.minute!)
            }
        )
    }

    var body: some View {
        NavigationView {
            Form {
                Section(
                    header: Text("Snooze & Mute Options"),
                    footer: Text("""
                    “Snooze All” disables every alarm. \
                    “Mute All” silences phone sounds but still vibrates \
                    and shows iOS notifications.
                    """)
                ) {
                    Toggle("All Alerts Snoozed", isOn: Binding(
                        get: {
                            if let until = cfgStore.value.snoozeUntil { return until > Date() }
                            return false
                        },
                        set: { on in
                            if on {
                                let target = cfgStore.value.snoozeUntil ?? Date()
                                if target <= Date() {
                                    cfgStore.value.snoozeUntil = Date().addingTimeInterval(3600)
                                }
                            } else {
                                cfgStore.value.snoozeUntil = nil
                            }
                        }
                    ))

                    if let until = cfgStore.value.snoozeUntil, until > Date() {
                        DatePicker(
                            "Until",
                            selection: optDateBinding(
                                Binding(
                                    get: { cfgStore.value.snoozeUntil },
                                    set: { cfgStore.value.snoozeUntil = $0 }
                                )
                            ),
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .datePickerStyle(.compact)
                    }

                    Toggle("All Sounds Muted", isOn: Binding(
                        get: {
                            if let until = cfgStore.value.muteUntil { return until > Date() }
                            return false
                        },
                        set: { on in
                            if on {
                                let target = cfgStore.value.muteUntil ?? Date()
                                if target <= Date() {
                                    cfgStore.value.muteUntil = Date().addingTimeInterval(3600)
                                }
                            } else {
                                cfgStore.value.muteUntil = nil
                            }
                        }
                    ))

                    if let until = cfgStore.value.muteUntil, until > Date() {
                        DatePicker(
                            "Until",
                            selection: optDateBinding(
                                Binding(
                                    get: { cfgStore.value.muteUntil },
                                    set: { cfgStore.value.muteUntil = $0 }
                                )
                            ),
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .datePickerStyle(.compact)
                    }
                }

                alarmTimesSection

                if cfgStore.value.usesFocus {
                    focusSections
                } else {
                    dayNightSection
                }

                Section(header: Text("Alarm Settings"), footer: hubFooter) {
                    Toggle(
                        "Override System Volume",
                        isOn: Binding(
                            get: { cfgStore.value.overrideSystemOutputVolume },
                            set: { cfgStore.value.overrideSystemOutputVolume = $0 }
                        )
                    )

                    if cfgStore.value.overrideSystemOutputVolume {
                        Stepper(
                            "Volume Level: \(Int(cfgStore.value.forcedOutputVolume * 100))%",
                            value: Binding(
                                get: { Double(cfgStore.value.forcedOutputVolume) },
                                set: { cfgStore.value.forcedOutputVolume = Float($0) }
                            ),
                            in: 0 ... 1,
                            step: 0.05
                        )
                    }

                    Toggle(
                        "Audio During Calls",
                        isOn: Binding(
                            get: { cfgStore.value.audioDuringCalls },
                            set: { cfgStore.value.audioDuringCalls = $0 }
                        )
                    )

                    Toggle(
                        "Ignore Zero BG",
                        isOn: Binding(
                            get: { cfgStore.value.ignoreZeroBG },
                            set: { cfgStore.value.ignoreZeroBG = $0 }
                        )
                    )

                    Toggle(
                        "Auto‑Snooze CGM Start",
                        isOn: Binding(
                            get: { cfgStore.value.autoSnoozeCGMStart },
                            set: { cfgStore.value.autoSnoozeCGMStart = $0 }
                        )
                    )

                    Toggle(
                        "Volume Buttons Snooze Alarms",
                        isOn: Binding(
                            get: { cfgStore.value.enableVolumeButtonSnooze },
                            set: { cfgStore.value.enableVolumeButtonSnooze = $0 }
                        )
                    )
                }
            }
        }
        .preferredColorScheme(Storage.shared.appearanceMode.value.colorScheme)
        .navigationBarTitle("Alarm Settings", displayMode: .inline)
        .alert(
            pendingSource == .focus ? "Follow a Focus?" : "Follow Day & Night?",
            isPresented: Binding(get: { pendingSource != nil }, set: { if !$0 { pendingSource = nil } }),
            presenting: pendingSource
        ) { source in
            Button(source == .focus ? "Use Focus" : "Use Day & Night") { switchSource(to: source) }
            Button("Cancel", role: .cancel) { pendingSource = nil }
        } message: { source in
            Text(source == .focus
                ? "Your day settings become the Default mode and your night settings the Night mode. Until a Focus selects Night, Default applies at all hours, also at night. Then add LoopFollow's filter to your Sleep Focus and choose Night."
                : "Alarms will follow the day and night times again: your Default settings by day and your Night settings by night. Alarms that are off in both Default and Night become active at all hours. Other modes are kept but not used.")
        }
        .onAppear { modeMonitor.refresh() }
    }

    private var sourceBinding: Binding<AlarmModeSource> {
        Binding(
            get: { cfgStore.value.usesFocus ? .focus : .clock },
            set: { source in
                let current: AlarmModeSource = cfgStore.value.usesFocus ? .focus : .clock
                guard source != current else { return }
                if source == .focus, AlarmModeMonitor.focusUnavailableReason != nil { return }
                pendingSource = source
            }
        )
    }

    private func switchSource(to source: AlarmModeSource) {
        pendingSource = nil
        var config = cfgStore.value
        if source == .focus {
            var alarms = Storage.shared.alarms.value
            AlarmModeEditing.switchToFocus(config: &config, alarms: &alarms)
            Storage.shared.alarms.value = alarms
        } else {
            var alarms = Storage.shared.alarms.value
            AlarmModeEditing.switchToClock(config: &config, alarms: &alarms)
            Storage.shared.alarms.value = alarms
        }
        cfgStore.value = config
        LogManager.shared.log(category: .alarm, message: "Alarm times follow: \(source.rawValue)")
    }

    private var alarmTimesSection: some View {
        Section(header: Text("Alarm Times"), footer: alarmTimesFooter) {
            Picker("Control alarm times with", selection: sourceBinding) {
                ForEach(AlarmModeSource.allCases, id: \.self) { source in
                    Text(source.displayName).tag(source)
                }
            }
            .disabled(AlarmModeMonitor.focusUnavailableReason != nil && !cfgStore.value.usesFocus)
        }
    }

    @ViewBuilder private var alarmTimesFooter: some View {
        if let reason = AlarmModeMonitor.focusUnavailableReason, !cfgStore.value.usesFocus {
            Text("Day & Night uses the day and night times below. \(reason)")
        } else if cfgStore.value.usesFocus {
            Text("An iOS Focus with LoopFollow's filter selects the alarm mode. LoopFollow is not a medical device. Talk to your care team about how you use alarms.")
        } else {
            Text("Day & Night uses the day and night times below. Focus lets an iOS Focus, such as Sleep, select an alarm mode.")
        }
    }

    private var currentModeText: String {
        let config = cfgStore.value
        let id = config.resolvedModeID(modeMonitor.focusModeID)
        let name = config.mode(withID: id)?.name ?? "Default"
        if let focusID = modeMonitor.focusModeID, focusID == id {
            return "\(name), set by an iOS Focus"
        }
        if modeMonitor.focusModeID != nil {
            return "\(name). A Focus points to an alarm mode that no longer exists."
        }
        return "\(name), no Focus with a LoopFollow alarm mode is on"
    }

    @ViewBuilder private var focusSections: some View {
        if AlarmModeMonitor.hubLacksModes(cfgStore.value) {
            Section {
                Label(AlarmModeMonitor.hubLacksModesWarning, systemImage: "exclamationmark.triangle")
                    .foregroundColor(.orange)
            }
        }
        Section(header: Text("Current Mode")) {
            Text(currentModeText)
            if let line = modeMonitor.hubModeLine(cfgStore.value) {
                Text(line)
                if modeMonitor.hubModeDiffers(cfgStore.value) {
                    Label("LF Hub has another alarm mode than this phone.", systemImage: "exclamationmark.triangle")
                        .foregroundColor(.orange)
                }
            }
            NavigationLink("Modes") { AlarmModesView() }
        }
        Section(header: Text("Set Up a Focus")) {
            Text("1. Open iOS Settings → Focus and choose a Focus, such as Sleep.")
            Text("2. Under Focus Filters, tap Add Filter and choose LoopFollow.")
            Text("3. Choose the alarm mode for that Focus.")
        }
    }

    private var dayNightSection: some View {
        Section(
            header: Text("Day / Night Schedule"),
            footer: Text("Pick when your day period begins and when your night period begins. " +
                "Any time from your Day-starts time up until your Night-starts time will count as day; " +
                "from Night-starts until the next Day-starts will count as night.")
        ) {
            DatePicker(
                "Day starts",
                selection: dayBinding,
                displayedComponents: [.hourAndMinute]
            )
            .datePickerStyle(.compact)

            DatePicker(
                "Night starts",
                selection: nightBinding,
                displayedComponents: [.hourAndMinute]
            )
            .datePickerStyle(.compact)
        }
    }

    @ViewBuilder private var hubFooter: some View {
        if HubClient.shared.isHubMode {
            Text("In LF Hub mode, alarms ring as system alarms: at the phone's alarm volume and through silent mode. Override System Volume, Volume Level and Audio During Calls do not apply to them. The alarm's button and the volume buttons both snooze them for their Default Snooze, or acknowledge them when it is 0.")
        }
    }
}
