import SwiftUI
import TrainingCore
import TrainingStore
import UniformTypeIdentifiers

/// Brings the data of another app along: files, selection, gyms, exercises, check. Saved only at the end.
struct ImportGuide: View {
    private enum Step: Int, CaseIterable {
        case source, selection, gyms, exercises, check
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.source
    @State private var source = ImportSource.alphaProgression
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
                        ImportResult(result: result, tonnes: draft.tonnes, plan: draft.takesPlan ? draft.plan : nil) { undo(result) }
                    } else if let draft, step != .source {
                        switch step {
                        case .source: EmptyView()
                        case .selection: ImportSelectionStep(draft: binding(draft))
                        case .gyms: ImportGymsStep(draft: binding(draft)) { isAddingGym = true }
                        case .exercises: ImportExercisesStep(draft: binding(draft))
                        case .check: ImportCheckStep(draft: draft)
                        }
                    } else {
                        ImportSourceStep(source: $source, problem: problem)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.screenMargin)
            }
            .id("\(step) \(result != nil)")
            Button(action: next) { Text(buttonTitle) }
                .buttonStyle(.primary)
                .disabled(step == .selection && draft?.takesSomething == false)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
        }
        .background(Palette.ground)
        .fileImporter(
            isPresented: $isPickingFile, allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: source.hasSeveralFiles
        ) { picked in
            if case .success(let urls) = picked, !urls.isEmpty { read(urls) }
        }
        .fullScreenCover(isPresented: $isAddingGym) { SetupGuide(mode: .newGym) }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if let previous = neighbour(-1) {
                Button { step = previous } label: {
                    Image(systemName: "chevron.left").textStyle(.section).frame(
                        width: Metrics.Height.touch, height: Metrics.Height.touch).contentShape(.rect)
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
        case .source: return source.hasSeveralFiles ? "Choose files" : "Choose file"
        case .selection, .gyms, .exercises: return "Continue"
        case .check: return "Import"
        }
    }

    /// The step before or behind. Only questions that matter for the selection are asked.
    private func neighbour(_ direction: Int) -> Step? {
        var next = Step(rawValue: step.rawValue + direction)
        while let candidate = next, let draft {
            switch candidate {
            case .gyms where !draft.takesHistory, .exercises where !draft.takesHistory && !draft.takesPlan:
                next = Step(rawValue: candidate.rawValue + direction)
            default: return candidate
            }
        }
        return next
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
            if let path = UserDefaults.standard.string(forKey: "importFile") { 
                return read(path.split(separator: ",").map { URL(filePath: String($0)) })
            }
            #endif
            isPickingFile = true
        case .selection, .gyms, .exercises: step = neighbour(1) ?? .check
        case .check:
            guard let draft else { return }
            model.save { result = try $0.importHistory(draft.request) }
        }
    }

    private func read(_ urls: [URL]) {
        do {
            let texts = try urls.map { url in
                let isScoped = url.startAccessingSecurityScopedResource()
                defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
                return try String(contentsOf: url, encoding: .utf8)
            }
            draft = try ImportDraft(texts: texts, gyms: model.setup.gyms, knowsWeights: model.settings.usesHealth)
            problem = nil
            step = .selection
        } catch {
            problem = localized("Encore does not know this file. For the export, set Strong to English and Alpha Progression to German.")
        }
    }

    private func undo(_ result: ImportSummary) {
        if model.save({ try $0.undoImport(result.importID) }) { dismiss() }
    }
}
