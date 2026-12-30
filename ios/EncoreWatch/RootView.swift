import SwiftUI

struct RootView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        Group {
            if model.isOffline {
                OfflineView()
            } else if let state = model.state {
                switch state.screen {
                case .setup: MessageView(title: localized("Welcome to Encore"), text: localized("Set up your plan on your iPhone first."))
                case .start(let start): StartView(start: start)
                case .set(let next):
                    if let rest = next.rest { RestView(next: next, rest: rest) } else { SetView(next: next).id("\(next.slotID) \(next.number)") }
                case .allDone(let name): AllDoneView(name: name)
                case .needsPhone(let name, let reason): MessageView(title: name, text: reason)
                case .cardio(let cardio): CardioView(cardio: cardio)
                }
            } else {
                ProgressView()
            }
        }
        .environment(\.locale, AppLanguage.current.locale)
    }
}

private struct StartView: View {
    @Environment(WatchModel.self) private var model
    let start: WatchState.Start

    var body: some View {
        WatchScreen {
            if !start.caption.isEmpty { Text(start.caption).watchText(.headline) }
            Text(start.name).watchText(.display).lineLimit(2).minimumScaleFactor(0.6)
            Text(start.detail).watchText(.body).foregroundStyle(Palette.quiet).lineLimit(2)
            Spacer(minLength: WatchMetrics.gap)
            VStack(spacing: WatchMetrics.gap) {
                if start.canStart {
                    Button(localized("Start")) { Task { await model.perform(.startWorkout) } }.buttonStyle(PillStyle())
                }
                if let cardio = start.cardio {
                    Button(cardio) { Task { await model.perform(.startCardio) } }
                        .buttonStyle(PillStyle(isMain: false, height: WatchMetrics.smallButton))
                }
            }
            .disabled(model.isWaiting)
        }
    }
}

private struct AllDoneView: View {
    @Environment(WatchModel.self) private var model
    let name: String

    var body: some View {
        WatchScreen {
            Text(name).watchText(.headline).lineLimit(1)
            Text(localized("All sets done")).watchText(.title).padding(.top, WatchMetrics.gap)
            Text(localized("Your iPhone shows what you achieved.")).watchText(.body).foregroundStyle(Palette.quiet)
                .padding(.top, WatchMetrics.gap)
            Spacer(minLength: WatchMetrics.gap)
            Button(localized("Finish")) { Task { await model.perform(.finishWorkout) } }
                .buttonStyle(PillStyle())
                .disabled(model.isWaiting)
        }
    }
}

private struct OfflineView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        WatchScreen {
            Text(localized("iPhone out of reach")).watchText(.title).minimumScaleFactor(0.7)
            Text(localized("Keep it with you. Everything you finished is saved.")).watchText(.body).foregroundStyle(Palette.quiet)
                .padding(.top, WatchMetrics.gap)
            Spacer(minLength: WatchMetrics.gap)
            Button(localized("Try again")) { model.refresh() }
                .buttonStyle(PillStyle(isMain: false))
                .disabled(model.isWaiting)
        }
    }
}

/// Something that only the iPhone can do.
private struct MessageView: View {
    let title: String
    let text: String

    var body: some View {
        WatchScreen {
            Text(title).watchText(.title).lineLimit(3).minimumScaleFactor(0.6)
            Text(text).watchText(.body).foregroundStyle(Palette.quiet).padding(.top, WatchMetrics.gap)
        }
    }
}
