import SwiftUI

/// Finds something in a long list.
struct SearchField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").textStyle(.headline).accessibilityHidden(true)
            TextField(text: $text, prompt: Text(prompt).foregroundStyle(Palette.quiet)) { Text("Search") }
                .textStyle(.headline)
                .focused(isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("search")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Palette.quiet)
                        .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, text.isEmpty ? 16 : 4)
        .frame(minHeight: Metrics.Height.row)
        .card()
        .selectionLine(isFocused.wrappedValue)
        .foregroundStyle(Palette.ink)
    }
}
