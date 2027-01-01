#if DEBUG
import SwiftUI

/// The widgets as they look on the Home Screen, for a UI test. Nobody can reach it in the app.
struct WidgetGallery: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                let entries = model.homeState().entries
                if let first = entries.first {
                    widget(first, isWide: true)
                    HStack(spacing: 20) {
                        widget(first, isWide: false)
                        widget(first, isWide: false, isTinted: true)
                    }
                }
                ForEach(Array([1, 7].enumerated()), id: \.offset) { _, day in
                    if entries.indices.contains(day) { widget(entries[day], isWide: day == 7) }
                }
            }
            .padding(Metrics.screenMargin)
        }
        .frame(maxWidth: .infinity)
        .background(Palette.ground)
        .environment(\.locale, model.settings.language.locale)
        .task { await model.observe() }
    }

    private func widget(_ entry: HomeState.Entry, isWide: Bool, isTinted: Bool = false) -> some View {
        HomeWidgetView(entry: entry, isWide: isWide, isTinted: isTinted)
            .padding(16)
            .frame(width: isWide ? 338 : 158, height: 158)
            .background(HomePalette.card, in: .rect(cornerRadius: Metrics.Radius.card))
    }
}
#endif
