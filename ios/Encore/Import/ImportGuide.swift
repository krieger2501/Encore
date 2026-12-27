import SwiftUI
import TrainingCore
import TrainingStore
import UniformTypeIdentifiers

/// Brings the history of another app along: file, gyms, exercises, check. Saved only at the end.
struct ImportGuide: View {
    private enum Step: Int, CaseIterable {
        case source, gyms, exercises, check
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.source
    @State private var draft: ImportDraft?
    @State private var problem: String?
    @State private var isPickingFile = false
    @State private var isAddingGym = false
    @State private var result: ImportSummary?

    var body: some View {
        VStack(spacing: 0) {
            if result == nil { topBar }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let result, let draft {
                        ImportResult(result: result, tonnes: draft.tonnes) { undo(result) }
                    } else if let draft, step != .source {
                        switch step {
                        case .source: EmptyView()
                        case .gyms: ImportGymsStep(draft: binding(draft)) { isAddingGym = true }
                        case .exercises: ImportExercisesStep(draft: binding(draft))
                        case .check: ImportCheckStep(draft: draft)
                        }
                    } else {
                        ImportSourceStep(problem: problem)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
            }
            .id("\(step) \(result != nil)")
            Button(action: next) { Text(buttonTitle) }
                .buttonStyle(.primary)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
        }
        .background(Palette.ground)
        .fileImporter(isPresented: $isPickingFile, allowedContentTypes: [.commaSeparatedText, .plainText]) { picked in
            if case .success(let url) = picked { read(url) }
        }
        .fullScreenCover(isPresented: $isAddingGym) { SetupGuide(mode: .newGym) }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if let previous = Step(rawValue: step.rawValue - 1) {
                Button { step = previous } label: {
                    Image(systemName: "chevron.left").textStyle(.section).frame(
                        width: Metrics.Height.touch, height: Metrics.Height.touch)
                }
                .accessibilityLabel(Text("Back"))
            } else {
                Button("Cancel") { dismiss() }.textStyle(.headline).frame(minHeight: Metrics.Height.touch)
            }
            StepBar(count: Step.allCases.count, current: step.rawValue)
        }
        .foregroundStyle(Palette.ink)
        .frame(minHeight: Metrics.Height.touch)
        .padding(.horizontal, Metrics.screenMargin)
    }

    private var buttonTitle: LocalizedStringKey {
        if result != nil { return "Done" }
        switch step {
        case .source: return "Choose file"
        case .gyms, .exercises: return "Continue"
        case .check: return "Import"
        }
    }

    private func binding(_ draft: ImportDraft) -> Binding<ImportDraft> {
        Binding { self.draft ?? draft } set: { self.draft = $0 }
    }

    private func next() {
        if result != nil { return dismiss() }
        switch step {
        case .source:
            #if DEBUG
            // UI tests cannot use the file picker of iOS.
            if let path = UserDefaults.standard.string(forKey: "importFile") { return read(URL(filePath: path)) }
            #endif
            isPickingFile = true
        case .gyms: step = .exercises
        case .exercises: step = .check
        case .check:
            guard let draft else { return }
            model.save { result = try $0.importHistory(draft.request) }
        }
    }

    private func read(_ url: URL) {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        do {
            draft = try ImportDraft(text: String(contentsOf: url, encoding: .utf8), gyms: model.setup.gyms)
            problem = nil
            step = .gyms
        } catch {
            problem = localized("This file does not come from Alpha Progression, or it is a different export. Choose the one with your workouts.")
        }
    }

    private func undo(_ result: ImportSummary) {
        if model.save({ try $0.undoImport(result.importID) }) { dismiss() }
    }
}
