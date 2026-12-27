import SwiftUI

/// Settings > Troubleshooter: a checkup, what went wrong lately, and help with
/// each problem. It also works in safe mode.
@available(iOS 26.0, *)
struct KTroubleshooterPage: View {
    @ObservedObject private var store = KProblemStore.shared
    @Environment(\.kPayload) private var payload
    @State private var checks: [KCheck]?
    @State private var shown: KProblem?
    @State private var hasFollowedLink = false
    @State private var isClearing = false

    var body: some View {
        Form {
            Section { KPageHeader(title: "Troubleshooter", text: KSettingsPage.troubleshooter.summary ?? "", symbol: KSettingsPage.troubleshooter.symbol, color: KSettingsPage.troubleshooter.color) }
            sections
        }
        .navigationTitle("Troubleshooter")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(KTroublePageLook())
        .sheet(item: $shown) { KProblemSheet(problem: $0) }
        .onAppear(perform: followLink)
        .task { if checks == nil { await runChecks() } }
    }

    @ViewBuilder private var sections: some View {
        Section {
            if let checks {
                ForEach(checks) { check in KCheckRow(check: check) }
            } else {
                HStack { Text("Checking…"); Spacer(); ProgressView() }
            }
        } header: {
            HStack {
                Text("Checkup")
                Spacer()
                Button("Check Again") { Task { await runChecks() } }.font(.footnote).disabled(checks == nil)
            }
        }

        Section {
            if store.problems.isEmpty {
                Label("Nothing has gone wrong lately", systemImage: "checkmark.circle").foregroundStyle(.secondary)
            }
            ForEach(store.problems) { problem in
                Button { shown = problem } label: { KProblemRow(problem: problem) }
                    .buttonStyle(.plain)
                    .swipeActions { Button("Remove", role: .destructive) { withAnimation { store.remove(problem) } } }
            }
        } header: {
            Text("Problems")
        } footer: {
            Text("Failed installs, signing errors and app crashes show up here by themselves, for 30 days. They stay on this iPad.")
        }

        Section {
            Button("Describe a Problem", systemImage: "text.bubble") {
                var problem = KProblem(area: .other, code: KProblem.noError, message: "There was no error message.")
                problem.doing = nil
                shown = problem
            }
        } footer: {
            Text("For when something doesn't work but shows no error. Kestrel OS writes a message for your AI chatbot with the facts it needs.")
        }

        if !store.pausedTweaks.isEmpty {
            Section("Tweaks Turned Off Here") {
                ForEach(store.pausedTweaks.keys.sorted(), id: \.self) { folder in
                    LabeledContent(KGuest.find(folder: folder).map { KGuest.name(of: $0) } ?? "An app that's gone") {
                        Button("Turn On") { withAnimation { store.resumeTweaks(ofFolder: folder) } }
                    }
                }
            }
        }

        Section {
            KShareLogButton()
            if !store.problems.isEmpty {
                Button("Clear the List", systemImage: "trash", role: .destructive) { isClearing = true }
                    .confirmationDialog("Clear the list of problems?", isPresented: $isClearing, titleVisibility: .visible) {
                        Button("Clear the List", role: .destructive) { withAnimation { store.clear() } }
                    }
            }
        } footer: {
            Text("The log has more lines than fit in a chat. Private details are taken out, and it goes only where you share it.")
        }
    }

    private func runChecks() async {
        checks = nil
        checks = await KCheck.run()
    }

    /// A notification or an alert can open one problem.
    private func followLink() {
        guard !hasFollowedLink else { return }
        hasFollowedLink = true
        guard let payload, payload.hasPrefix("fix:"), let id = UUID(uuidString: String(payload.dropFirst(4))) else { return }
        shown = store.problems.first { $0.id == id }
    }
}

/// Safe mode has no backdrop to let through.
@available(iOS 26.0, *)
private struct KTroublePageLook: ViewModifier {
    func body(content: Content) -> some View {
        if KestrelLaunchGuard.safeMode { content } else { content.kPage() }
    }
}

@available(iOS 26.0, *)
private struct KCheckRow: View {
    let check: KCheck

    private var look: (String, Color, String) {
        switch check.result {
        case .good: ("checkmark.circle.fill", .green, "Fine")
        case .note: ("exclamationmark.circle.fill", .orange, "Worth a look")
        case .bad: ("xmark.circle.fill", .red, "Needs attention")
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: look.0).foregroundStyle(look.1).font(.title3).accessibilityLabel(look.2)
            VStack(alignment: .leading, spacing: 2) {
                Text(check.title)
                Text(check.detail).font(.footnote).foregroundStyle(.secondary)
            }
            if let action = check.action, !KestrelLaunchGuard.safeMode {
                Spacer()
                Button("Open") { Task { _ = await KFixRunner.run(action, for: KProblem(area: .other, code: "", message: "")) } }
                    .buttonStyle(.bordered)
                    .accessibilityLabel(action.title)
            }
        }
    }
}

@available(iOS 26.0, *)
private struct KProblemRow: View {
    let problem: KProblem

    var body: some View {
        let advice = KProblemGuide.advice(for: problem, in: KGuest.situation(for: problem))
        HStack(spacing: 12) {
            Image(systemName: problem.area.symbol).foregroundStyle(.orange).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(advice.title)
                Text([problem.app, problem.last.formatted(.relative(presentation: .named)), problem.count > 1 ? "\(problem.count) times" : nil]
                    .compactMap(\.self).joined(separator: " · "))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// One problem: what happened, what to try, and the message for a chatbot.
@available(iOS 26.0, *)
private struct KProblemSheet: View {
    let problem: KProblem
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var message = ""
    @State private var copied = false
    @State private var asking: KFixAction?
    @State private var running: KFixAction?
    @State private var result: String?

    private var situation: KProblemGuide.Situation { KGuest.situation(for: problem) }
    private var hasError: Bool { problem.code != KProblem.noError }

    var body: some View {
        let advice = KProblemGuide.advice(for: problem, in: situation)
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(advice.title, systemImage: problem.area.symbol).font(.title3.bold())
                        Text(advice.what)
                        if hasError {
                            Text("\(problem.last.formatted(date: .abbreviated, time: .shortened))\(problem.count > 1 ? ", \(problem.count) times" : "")")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                if hasError {
                    Section("Likely Cause") {
                        Text(advice.cause ?? "Kestrel OS doesn't know the cause of this one. Your AI chatbot may.")
                    }
                }
                fixes(advice)
                chatbot
                if hasError { details }
            }
            .scrollContentBackground(.visible)
            .navigationTitle(problem.app ?? problem.area.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .onAppear(perform: write)
        .onChange(of: note, write)
        .alert(asking?.question(app: problem.app ?? "the app") ?? "", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }), presenting: asking) { action in
            Button(action.title) { run(action) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func fixes(_ advice: KAdvice) -> some View {
        Section {
            ForEach(Array(advice.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1).").foregroundStyle(.secondary).monospacedDigit()
                    Text(step)
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(KFixRunner.usable(advice.actions, for: problem), id: \.self) { action in
                Button {
                    if action.question(app: "") == nil { run(action) } else { asking = action }
                } label: {
                    HStack {
                        Label(action.title, systemImage: action.symbol)
                        if running == action { Spacer(); ProgressView() }
                    }
                }
                .disabled(running != nil)
            }
            if let result { Text(result).foregroundStyle(.secondary) }
        } header: {
            Text("Try This")
        }
    }

    private var chatbot: some View {
        Section {
            TextField(hasError ? "What were you doing? (optional)" : "What doesn't work?", text: $note, axis: .vertical)
                .lineLimit(1...4)
            TextEditor(text: $message)
                .font(.footnote)
                .frame(minHeight: 260)
                .accessibilityLabel("Message for your AI chatbot")
            Button {
                UIPasteboard.general.string = message
                copied = true
                KDevice.tap()
            } label: {
                Label(copied ? "Copied. Paste it in your chat." : "Copy for AI", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            ShareLink(item: message) { Label("Share the Message", systemImage: "square.and.arrow.up") }
            KShareLogButton()
        } header: {
            Text("Ask Your AI Chatbot")
        } footer: {
            Text("This is everything that gets copied. You can change it first. Kestrel OS takes out passwords, codes, email addresses, device numbers and certificate details, but read it once yourself. It sends nothing on its own.")
        }
        .onChange(of: message) { copied = false }
    }

    private var details: some View {
        Section("Details") {
            LabeledContent("Part", value: problem.area.title)
            LabeledContent("Code", value: problem.code)
            Text(problem.message).font(.footnote.monospaced()).textSelection(.enabled)
            if !(problem.details + problem.log).isEmpty {
                Text((problem.details + problem.log).joined(separator: "\n")).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
    }

    private func write() {
        message = KChatbotMessage.write(for: problem, advice: KProblemGuide.advice(for: problem, in: situation),
                                        setup: KTroubleSetup.current, note: note, names: KTroubleSetup.privateNames)
    }

    private func run(_ action: KFixAction) {
        if KFixRunner.opensScreen(action) { dismiss() }
        running = action
        Task {
            result = await KFixRunner.run(action, for: problem)
            running = nil
        }
    }
}

/// Writes the longer log when it's tapped, then offers to share it.
@available(iOS 26.0, *)
private struct KShareLogButton: View {
    @State private var file: URL?
    @State private var isWriting = false
    @State private var failure: String?

    var body: some View {
        if let file {
            ShareLink(item: file) { Label("Share the Log File", systemImage: "doc.text") }
        } else {
            Button {
                isWriting = true
                let setup = KTroubleSetup.current
                let heading = [setup.kestrel, "\(setup.device), \(setup.system)", "JIT: \(setup.jit)", "Certificate: \(setup.certificate)", "Free storage: \(setup.storage ?? "not known")"].joined(separator: "\n")
                let problems = KProblemStore.shared.problems, names = KTroubleSetup.privateNames
                Task {
                    do {
                        file = try await Task.detached(priority: .userInitiated) { try KTroubleLog.export(heading: heading, problems: problems, names: names) }.value
                    } catch {
                        failure = error.localizedDescription
                    }
                    isWriting = false
                }
            } label: {
                HStack {
                    Label(failure.map { "Couldn't write the log: \($0)" } ?? "Prepare a Log File", systemImage: "doc.text")
                    if isWriting { Spacer(); ProgressView() }
                }
            }
            .disabled(isWriting)
        }
    }
}
