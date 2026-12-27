import SwiftUI
import TrainingStore

/// Saves everything into one file and brings it back.
struct BackupRows: View {
    @Environment(AppModel.self) private var model
    @State private var backup: URL?
    @State private var isSaving = false
    @State private var isPicking = false
    @State private var picked: URL?
    @State private var isConfirming = false

    var body: some View {
        VStack(spacing: 0) {
            SettingsRow(title: "Save a backup", icon: "square.and.arrow.up") {
                let day = Date.now.formatted(.iso8601.year().month().day())
                let file = FileManager.default.temporaryDirectory.appending(path: "Encore \(day).encore")
                guard model.save({ try $0.exportBackup(to: file) }) else { return }
                backup = file
                isSaving = true
            }
            .fileMover(isPresented: $isSaving, file: backup) { result in
                if case .failure(let error) = result { model.failure = error.localizedDescription }
            }
            Divider()
            SettingsRow(title: "Restore a backup", icon: "clock.arrow.circlepath") { isPicking = true }
                .fileImporter(isPresented: $isPicking, allowedContentTypes: [.data]) { result in
                    switch result {
                    case .success(let url):
                        picked = url
                        isConfirming = true
                    case .failure(let error):
                        model.failure = error.localizedDescription
                    }
                }
                .confirmationDialog("Replace everything?", isPresented: $isConfirming, titleVisibility: .visible) {
                    Button("Replace with the backup", role: .destructive) { restore() }
                } message: {
                    Text("What is in Encore now is lost. Save a backup of it first if you still need it.")
                }
        }
    }

    private func restore() {
        guard let picked else { return }
        let hasAccess = picked.startAccessingSecurityScopedResource()
        defer { if hasAccess { picked.stopAccessingSecurityScopedResource() } }
        model.restore(from: picked)
    }
}

/// One line of the settings that leads somewhere.
struct SettingsRow: View {
    let title: LocalizedStringKey
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).textStyle(.headline).frame(width: Metrics.iconWidth)
                Text(title).textStyle(.headline)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
            }
            .foregroundStyle(Palette.ink)
            .frame(minHeight: Metrics.Height.row)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
