import SwiftUI

/// One line of the settings that leads somewhere and says what is set there.
struct SettingsRow: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    var icon: String?
    var value: String?
    var isDestructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) { SettingsLabel(title: title, detail: detail, icon: icon, value: value, isDestructive: isDestructive) }
            .buttonStyle(.plain)
    }
}

/// The same look for links and menus.
struct SettingsLabel: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    var icon: String?
    var value: String?
    var isDestructive = false
    var isMenu = false

    var body: some View {
        HStack(spacing: 12) {
            if let icon { Image(systemName: icon).textStyle(.headline).frame(width: Metrics.iconWidth).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).textStyle(.headline).foregroundStyle(isDestructive ? Palette.danger : Palette.ink)
                if let detail { Text(detail).textStyle(.caption).foregroundStyle(Palette.quiet) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if let value { Text(value).textStyle(.body).foregroundStyle(Palette.quiet).lineLimit(1).minimumScaleFactor(0.8) }
            if isMenu {
                Image(systemName: "chevron.up.chevron.down").textStyle(.caption).foregroundStyle(Palette.darkSteel).accessibilityHidden(true)
            } else {
                Chevron()
            }
        }
        .foregroundStyle(Palette.ink)
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
        .contentShape(.rect)
    }
}

/// Something that is on or off.
struct SettingsSwitch: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var icon: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                if let icon { Image(systemName: icon).textStyle(.headline).frame(width: Metrics.iconWidth).accessibilityHidden(true) }
                TwoLineLabel(title: Text(title), detail: Text(detail))
            }
        }
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
    }
}

/// Lines that belong together.
struct SettingsCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }.padding(.horizontal, 16).card()
    }
}

/// A page behind the settings.
struct SettingsPage<Content: View>: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageTitle(title: Text(title), detail: detail.map { Text($0) })
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .navigationBarTitleDisplayMode(.inline)
    }
}
