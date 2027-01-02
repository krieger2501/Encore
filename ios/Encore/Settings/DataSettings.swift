import SwiftUI
import TrainingStore

/// The backup, and the history from other apps.
struct DataSettings: View {
    @Environment(AppModel.self) private var model
    @State private var backup: URL?
    @State private var isSaving = false
    @State private var isPicking = false
    @State private var picked: URL?
    @State private var isConfirmingRestore = false
    @State private var isImporting = false
    @State private var latestImport: ImportSummary?
    @State private var isConfirmingUndo = false

    var body: some View {
        SettingsPage(title: "Your data", detail: "It lives on your iPhone. A backup is there for emergencies.") {
            SettingsCard {
                saveRow
                Divider()
                restoreRow
            }
            SettingsCard {
                SettingsRow(title: "Import history", detail: "From Alpha Progression, Hevy or Strong") { isImporting = true }
                if let latestImport {
                    Divider()
                    SettingsRow(title: "Remove the last import", detail: LocalizedStringKey(contents(of: latestImport)), isDestructive: true) {
                        isConfirmingUndo = true
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $isImporting) { ImportGuide() }
        .confirmationDialog("Remove the last import?", isPresented: $isConfirmingUndo, titleVisibility: .visible) {
            Button("Remove import", role: .destructive) {
                guard let latestImport else { return }
                model.save { try $0.undoImport(latestImport.importID) }
            }
        } message: {
            Text("This removes \(latestImport.map(contents) ?? ""). What you did in Encore stays, and so does an imported plan.")
        }
        .task(id: model.revision) { latestImport = model.read { try $0.latestImport() } ?? nil }
    }

    /// "84 workouts and 30 body weights"
    private func contents(of summary: ImportSummary) -> String {
        var parts: [String] = []
        if summary.workouts > 0 { parts.append(localized("\(summary.workouts) workouts")) }
        if summary.weights > 0 { parts.append(localized("\(summary.weights) body weights")) }
        return parts.formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }

    private var saveRow: some View {
        SettingsRow(title: "Save a backup", detail: "One file with everything") {
            let day = Date.now.formatted(.iso8601.year().month().day())
            let file = FileManager.default.temporaryDirectory.appending(path: "Encore \(day).encore")
            guard model.save({ try $0.exportBackup(to: file) }) else { return }
            backup = file
            isSaving = true
        }
        .fileMover(isPresented: $isSaving, file: backup) { result in
            if case .failure(let error) = result { model.failure = error.localizedDescription }
        }
    }

    private var restoreRow: some View {
        SettingsRow(title: "Restore a backup", detail: "Replaces what is there now") { isPicking = true }
            .fileImporter(isPresented: $isPicking, allowedContentTypes: [.data]) { result in
                switch result {
                case .success(let url):
                    picked = url
                    isConfirmingRestore = true
                case .failure(let error):
                    model.failure = error.localizedDescription
                }
            }
            .confirmationDialog("Replace everything?", isPresented: $isConfirmingRestore, titleVisibility: .visible) {
                Button("Replace with the backup", role: .destructive, action: restore)
            } message: {
                Text("What is in Encore now is lost. Save a backup of it first if you still need it.")
            }
    }

    private func restore() {
        if let picked { model.restore(from: picked) }
    }
}
