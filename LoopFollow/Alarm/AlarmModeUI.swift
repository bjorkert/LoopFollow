// LoopFollow
// AlarmModeUI.swift

import SwiftUI
import UIKit

/// A white symbol on a colored rounded square, as in the Settings app.
struct SettingsIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 29, height: 29)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A Settings-style row: icon, title and an optional trailing value.
struct SettingsValueRow: View {
    let symbol: String
    let color: Color
    let title: String
    var value: String?
    var warning = false

    var body: some View {
        HStack(spacing: 12) {
            SettingsIcon(symbol: symbol, color: color)
            Text(title)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            if warning {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityLabel("Differs from this phone")
            }
            if let value {
                Text(value)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

extension AlarmMode {
    private static let palette: [Color] = [.blue, .orange, .green, .pink, .purple, .teal, .red, .mint, .cyan, .brown]

    /// The mode's color: gray for Default, indigo for Night, else a fixed color per mode.
    var tint: Color {
        switch id {
        case AlarmMode.defaultID: return .gray
        case AlarmMode.nightID: return .indigo
        default:
            let sum = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            return Self.palette[sum % Self.palette.count]
        }
    }

    /// The filled variant of the mode's symbol when there is one.
    var filledIcon: String {
        let filled = icon.hasSuffix(".fill") ? icon : icon + ".fill"
        return UIImage(systemName: filled) != nil ? filled : icon
    }
}

/// Explains how to add LoopFollow's filter to an iOS Focus, in the style of Apple's
/// feature introductions.
struct FocusSetupSheet: View {
    /// The Focus page of the Settings app. An undocumented URL that iOS may stop
    /// supporting; opening it falls back to LoopFollow's page in Settings.
    static let focusSettingsURL = URL(string: "App-prefs:FOCUS")

    @Environment(\.dismiss) private var dismiss

    private let steps: [(symbol: String, text: String)] = [
        ("moon.fill", "Open Focus in Settings and choose a Focus, such as Sleep."),
        ("line.3.horizontal.decrease.circle.fill", "Under Focus Filters, tap Add Filter and choose LoopFollow."),
        ("bell.badge.fill", "Pick the alarm mode for that Focus."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    VStack(spacing: 12) {
                        Image(systemName: "moon.circle.fill")
                            .font(.system(size: 72))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.indigo)
                            .accessibilityHidden(true)
                        Text("Add LoopFollow to a Focus")
                            .font(.largeTitle.bold())
                            .multilineTextAlignment(.center)
                        Text("When the Focus turns on, LoopFollow's alarms follow the mode you pick for it.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 24)

                    VStack(alignment: .leading, spacing: 22) {
                        ForEach(steps, id: \.text) { step in
                            HStack(alignment: .center, spacing: 16) {
                                Image(systemName: step.symbol)
                                    .font(.title2)
                                    .foregroundStyle(.indigo)
                                    .frame(width: 36)
                                    .accessibilityHidden(true)
                                Text(step.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    Text("LoopFollow is not a medical device. Talk to your care team about how you use alarms.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    Self.openFocusSettings()
                } label: {
                    Text("Open Settings")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, 32)
                .padding(.bottom, 12)
                .background(.bar)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
    }

    static func openFocusSettings() {
        let fallback = URL(string: UIApplication.openSettingsURLString)
        guard let url = focusSettingsURL else {
            if let fallback { UIApplication.shared.open(fallback) }
            return
        }
        UIApplication.shared.open(url) { opened in
            if !opened, let fallback { UIApplication.shared.open(fallback) }
        }
    }
}

#Preview("Focus setup") {
    FocusSetupSheet()
}

#Preview("Settings rows") {
    Form {
        Section {
            SettingsValueRow(symbol: AlarmMode.night.filledIcon, color: AlarmMode.night.tint, title: "Current Mode", value: "Night")
            SettingsValueRow(symbol: "server.rack", color: .blue, title: "LF Hub", value: "Night · 13:08", warning: true)
            SettingsValueRow(symbol: "square.stack.3d.up.fill", color: .purple, title: "Modes", value: "3")
        }
    }
}
