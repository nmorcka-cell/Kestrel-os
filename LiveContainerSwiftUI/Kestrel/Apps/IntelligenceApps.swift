// Modified for Kestrel OS V2.1 on 2026-12-31.
import SwiftUI
import Translation
import FoundationModels
import ImagePlayground
import AVFoundation

/// Translate: type or paste text and translate it on this device with
/// Apple's Translation framework.
@available(iOS 26.0, *)
struct KTranslateApp: View {
    @State private var input = ""
    @State private var output = ""
    @State private var source = "auto"
    @State private var target = "es"
    @State private var configuration: TranslationSession.Configuration?
    @State private var working = false
    @State private var problem: String?

    private let languages: [(String, String)] = [
        ("auto", "Detect"), ("en", "English"), ("es", "Spanish"), ("fr", "French"), ("de", "German"),
        ("it", "Italian"), ("pt", "Portuguese"), ("ja", "Japanese"), ("ko", "Korean"), ("zh", "Chinese"),
        ("ru", "Russian"), ("ar", "Arabic"), ("hi", "Hindi"), ("tr", "Turkish"), ("nl", "Dutch"), ("pl", "Polish")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack {
                    Picker("From", selection: $source) {
                        ForEach(languages, id: \.0) { Text($0.1).tag($0.0) }
                    }
                    Button {
                        if source != "auto" { swap(&source, &target); swap(&input, &output) }
                    } label: { Image(systemName: "arrow.left.arrow.right") }
                    .buttonStyle(.glass)
                    Picker("To", selection: $target) {
                        ForEach(languages.dropFirst(), id: \.0) { Text($0.1).tag($0.0) }
                    }
                }
                TextEditor(text: $input)
                    .font(.title3)
                    .scrollContentBackground(.hidden)
                    .padding()
                    .frame(minHeight: 160)
                    .kestrelGlass(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        if input.isEmpty {
                            Text("Enter text").foregroundStyle(.secondary).padding(22).allowsHitTesting(false)
                        }
                    }
                Button {
                    translate()
                } label: {
                    Label(working ? "Translating…" : "Translate", systemImage: "character.bubble")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || working)
                ScrollView {
                    Text(output.isEmpty ? (problem ?? "") : output)
                        .font(.title3)
                        .foregroundStyle(output.isEmpty ? .secondary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .frame(minHeight: 160)
                .kestrelGlass(RoundedRectangle(cornerRadius: 22, style: .continuous))
                HStack {
                    Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = output }
                    Button("Speak", systemImage: "speaker.wave.2") { KSpeech.say(output, language: target) }
                }
                .buttonStyle(.glass)
                .disabled(output.isEmpty)
            }
            .padding()
            .navigationTitle("Translate")
            .kPage()
            .translationTask(configuration) { session in
                do {
                    let response = try await session.translate(input)
                    output = response.targetText
                    problem = nil
                } catch {
                    problem = "Couldn't translate: \(error.localizedDescription). The language may need downloading in the Settings app under Apps > Translate."
                }
                working = false
            }
        }
    }

    private func translate() {
        working = true
        output = ""
        let from: Locale.Language? = source == "auto" ? nil : Locale.Language(identifier: source)
        let to = Locale.Language(identifier: target)
        if configuration?.source == from && configuration?.target == to {
            configuration?.invalidate()
        } else {
            configuration = TranslationSession.Configuration(source: from, target: to)
        }
    }
}

@available(iOS 26.0, *)
enum KSpeech {
    static let synthesizer = AVSpeechSynthesizerHolder()

    static func say(_ text: String, language: String? = nil) {
        let utterance = AVSpeechUtterance(string: text)
        if let language { utterance.voice = AVSpeechSynthesisVoice(language: language) }
        synthesizer.speaker.speak(utterance)
    }
}

@available(iOS 26.0, *)
final class AVSpeechSynthesizerHolder: @unchecked Sendable {
    let speaker = AVSpeechSynthesizer()
}

/// One message in Kestrel Assist.
@available(iOS 26.0, *)
struct KChatMessage: Identifiable, Equatable {
    let id = UUID()
    let fromUser: Bool
    var text: String
}

/// Kestrel Assist: a chat with the on-device Apple Intelligence model, through
/// the Foundation Models framework. Nothing leaves the iPad.
@available(iOS 26.0, *)
struct KAssistantApp: View {
    private static let guidance = """
    You are Kestrel Assist, an on-device helper on iPad. Answer briefly. Kestrel Store installs trusted IPA files inside Kestrel from HTTPS AltStore or SideStore sources. Settings → App Manager changes a guest name, icon or bundle ID. Kestrel Sign → Apps edits a copy of an IPA. Kestrel Sign → Home Screen opens embedded SideStore to sign separate iPad apps that require distinct App IDs. Manual refresh is experimental. Check the installed profile expiry. Perch manages guest tweaks only. The JIT edition needs LiveProcess, a matching pairing file, developer files and app support. Never request passwords, authentication codes, pairing contents or private keys. You can describe steps but cannot see installed data or take actions.
    """
    @State private var messages: [KChatMessage] = []
    @State private var reply: Task<Void, Never>?

    @State private var draft = ""
    @State private var session = LanguageModelSession(instructions: KAssistantApp.guidance)
    @State private var thinking = false
    @FocusState private var focused: Bool

    private var availability: String? {
        switch SystemLanguageModel.default.availability {
        case .available: return nil
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible: return "This iPad can't run Apple Intelligence."
            case .appleIntelligenceNotEnabled: return "Turn on Apple Intelligence in the Settings app to use Kestrel Assist."
            case .modelNotReady: return "Apple Intelligence is still getting ready. Try again in a little while."
            @unknown default: return "Apple Intelligence isn't available right now."
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if messages.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            shortcut("Store", "bag", .store)
                            shortcut("Sign & Refresh", "signature", .sign, "sideload")
                            shortcut("Edit Apps", "square.and.pencil", .settings, "apps")
                            shortcut("JIT", "bolt", .settings, "jit")
                            shortcut("Perch", "puzzlepiece.extension", .perch)
                        }.padding(.horizontal).padding(.vertical, 8)
                    }.scrollIndicators(.hidden)
                }
                if let availability {
                    ContentUnavailableView("Kestrel Assist", systemImage: "sparkles", description: Text(availability))
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: 12) {
                                if messages.isEmpty {
                                    VStack(spacing: 10) {
                                        Image(systemName: "sparkles").font(.system(size: 44)).foregroundStyle(.linearGradient(colors: AppID.assistant.colors, startPoint: .top, endPoint: .bottom))
                                        Text("Ask me anything").font(.title2.bold())
                                        Text("Runs on your iPad with Apple Intelligence.").foregroundStyle(.secondary)
                                        ForEach(["How do I add an app repo?", "How do I refresh Kestrel OS?", "What do I need for JIT?", "Plan a study schedule for this week"], id: \.self) { idea in
                                            Button(idea) { draft = idea; send() }.buttonStyle(.glass)
                                        }
                                    }
                                    .padding(.top, 60)
                                }
                                ForEach(messages) { message in
                                    HStack {
                                        if message.fromUser { Spacer(minLength: 60) }
                                        Text(message.text)
                                            .textSelection(.enabled)
                                            .padding(12)
                                            .background(message.fromUser ? Color.accentColor : Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                            .foregroundStyle(message.fromUser ? .white : .primary)
                                        if !message.fromUser { Spacer(minLength: 60) }
                                    }
                                    .id(message.id)
                                }
                                if thinking {
                                    HStack { ProgressView(); Text("Thinking…").foregroundStyle(.secondary); Spacer() }
                                }
                            }
                            .padding()
                        }
                        .onChange(of: messages) { _, list in
                            if let last = list.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                        }
                    }
                    HStack {
                        TextField("Message", text: $draft, axis: .vertical)
                            .focused($focused)
                            .lineLimit(1...5)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .kestrelGlass(RoundedRectangle(cornerRadius: 22, style: .continuous), interactive: true)
                        Button { send() } label: {
                            Image(systemName: "arrow.up").font(.headline).frame(width: 36, height: 36)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || thinking)
                    }
                    .padding()
                }
            }
            .navigationTitle("Kestrel Assist")
            .kPage()
            .toolbar {
                Button("New Chat", systemImage: "square.and.pencil") {
                    reply?.cancel()
                    reply = nil
                    thinking = false
                    draft = ""
                    messages = []
                    session = LanguageModelSession(instructions: KAssistantApp.guidance)
                }
            }
        }
    }

    private func shortcut(_ name: String, _ icon: String, _ app: AppID, _ payload: String? = nil) -> some View {
        Button(name, systemImage: icon) {
            KestrelBridge.shared.openKestrelApp(app, payload: payload, newWindow: false)
        }.buttonStyle(.glass)
    }

    private func send() {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !thinking else { return }
        draft = ""
        messages.append(KChatMessage(fromUser: true, text: prompt))
        thinking = true
        let chat = session
        reply = Task {
            do {
                let response = try await chat.respond(to: prompt)
                guard !Task.isCancelled else { return }
                messages.append(KChatMessage(fromUser: false, text: response.content))
            } catch {
                guard !Task.isCancelled else { return }
                messages.append(KChatMessage(fromUser: false, text: "I couldn’t answer that. \(error.localizedDescription)"))
            }
            thinking = false
        }
    }
}

/// Image Studio: make pictures and emoji-style art with Apple's Image
/// Playground, saved to Kestrel Photos.
@available(iOS 26.0, *)
struct KStudioApp: View {
    @Environment(\.supportsImagePlayground) private var supported
    @State private var showing = false
    @State private var concept = ""
    @State private var made: [URL] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if !supported {
                        ContentUnavailableView("Image Studio", systemImage: "paintpalette", description: Text("Image Playground needs Apple Intelligence turned on in the Settings app."))
                    } else {
                        TextField("Describe a picture, like \u{201C}a kestrel astronaut\u{201D}", text: $concept)
                            .padding()
                            .kestrelGlass(Capsule(), interactive: true)
                        Button {
                            showing = true
                        } label: {
                            Label("Create", systemImage: "sparkles").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                            ForEach(made, id: \.self) { url in
                                if let image = UIImage(contentsOfFile: url.path) {
                                    Image(uiImage: image).resizable().scaledToFit()
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Image Studio")
            .kPage()
            .imagePlaygroundSheet(isPresented: $showing, concept: concept) { url in
                if let data = try? Data(contentsOf: url), let photo = KPhotoLibrary.shared.add(data: data, ext: url.pathExtension.isEmpty ? "png" : url.pathExtension) {
                    made.insert(photo.url, at: 0)
                }
            }
        }
    }
}
