import SwiftUI
import TrainingCore
import TrainingStore
import UniformTypeIdentifiers

/// Brings the data of another app along: files and selection, then only what is not clear. Saved with the last step.
struct ImportGuide: View {
    private enum Step: Int, CaseIterable {
        case source, selection, gyms, exercises
    }

    /// Set during the setup, which goes on with the gym afterwards. Gets how many steps the import had.
    var onFinish: ((Int) -> Void)?

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.source
    @State private var source = ImportSource.alphaProgression
    @State private var draft: ImportDraft?
    @State private var problem: String?
    @State private var isPickingFile = false
    @State private var isAddingGym = false
    @State private var result: ImportSummary?

    /// A step without a question is left out. With one gym, or none yet, Encore asks at the machine.
    private var steps: [Step] {
        Step.allCases.filter { step in
            switch step {
            case .source, .selection: true
            case .gyms: model.setup.gyms.count > 1 && draft?.takesHistory == true && draft?.clues.isEmpty == false
            case .exercises: draft?.asked.isEmpty == false
            }
        }
    }

    private var index: Int { steps.firstIndex(of: step) ?? 0 }
    private var isLast: Bool { step != .source && index == steps.count - 1 }
    private var isInSetup: Bool { onFinish != nil }

    var body: some View {
        VStack(spacing: 0) {
            if result == nil { topBar }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let result, let draft {
                        ImportResult(result: result, draft: draft) { undo(result) }
                    } else if let draft, step != .source {
                        switch step {
                        case .source: EmptyView()
                        case .selection: ImportSelectionStep(draft: binding(draft))
                        case .gyms: ImportGymsStep(draft: binding(draft)) { isAddingGym = true }
                        case .exercises: ImportExercisesStep(draft: binding(draft))
                        }
                    } else {
                        ImportSourceStep(source: $source, sources: ImportSource.otherApps + (isInSetup ? [.encore] : []), problem: problem)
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
            isPresented: $isPickingFile, allowedContentTypes: source == .encore ? [.data] : [.commaSeparatedText, .plainText],
            allowsMultipleSelection: source.hasSeveralFiles
        ) { picked in
            guard case .success(let urls) = picked, let first = urls.first else { return }
            if source == .encore { restore(first) } else { read(urls) }
        }
        .onChange(of: source) { problem = nil }
        .fullScreenCover(isPresented: $isAddingGym) { SetupGuide(mode: .newGym) }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if index > 0 {
                Button { step = steps[index - 1] } label: {
                    Image(systemName: "chevron.left").textStyle(.section).frame(
                        width: Metrics.Height.touch, height: Metrics.Height.touch).contentShape(.rect)
                }
                .accessibilityLabel(Text("Back"))
            } else {
                Button("Cancel") { dismiss() }.textStyle(.headline).frame(minHeight: Metrics.Height.touch)
            }
            stepBar
        }
        .foregroundStyle(Palette.ink)
        .frame(minHeight: Metrics.Height.touch)
        .padding(.horizontal, Metrics.screenMargin)
    }

    private var stepBar: some View {
        // In the setup the gym comes after this, and without a plan in the file also the question how often.
        let rest = !isInSetup ? 0 : draft?.takesPlan == false ? 2 : 1
        return StepBar(count: steps.count + rest, current: index)
    }

    private var buttonTitle: LocalizedStringKey {
        if result != nil { return isInSetup ? "Continue" : "Done" }
        if step == .source { return source.hasSeveralFiles ? "Choose files" : "Choose file" }
        return isLast ? "Import" : "Continue"
    }

    private func binding(_ draft: ImportDraft) -> Binding<ImportDraft> {
        Binding { self.draft ?? draft } set: { self.draft = $0 }
    }

    private func next() {
        if result != nil {
            onFinish?(steps.count)
            return dismiss()
        }
        switch step {
        case .source:
            #if DEBUG
            // UI tests cannot use the file picker of iOS.
            if source != .encore, let path = UserDefaults.standard.string(forKey: "importFile") {
                return read(path.split(separator: ",").map { URL(filePath: String($0)) })
            }
            #endif
            isPickingFile = true
        case .selection, .gyms, .exercises:
            guard isLast else { return step = steps[index + 1] }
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
            draft = try ImportDraft(
                texts: texts, gyms: model.setup.gyms, hasPlan: model.setup.days.contains { !$0.slots.isEmpty },
                knowsWeights: model.settings.usesHealth)
            problem = nil
            step = .selection
        } catch {
            problem = localized("Encore does not know this file. For the export, set Strong to English and Alpha Progression to German.")
        }
    }

    /// A new iPhone gets everything at once, so the setup is over as well.
    private func restore(_ url: URL) {
        guard model.restore(from: url) else {
            // An alert could not appear on top of this screen.
            (problem, model.failure) = (model.failure, nil)
            return
        }
        model.isSettingUp = false
        dismiss()
    }

    private func undo(_ result: ImportSummary) {
        if model.save({ try $0.undoImport(result.importID) }) { dismiss() }
    }
}
