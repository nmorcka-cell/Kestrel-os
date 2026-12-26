import SwiftUI

/// The queue and everything signed before.
@available(iOS 26.0, *)
struct KSignActivityPage: View {
    @ObservedObject private var queue = KSignQueue.shared
    @State private var onlyProblems = false

    private var records: [KSignRecord] { onlyProblems ? queue.history.filter { !$0.succeeded } : queue.history }

    var body: some View {
        List {
            if !queue.jobs.isEmpty {
                Section("Queue") {
                    ForEach(queue.jobs) { KSignJobRow(job: $0) }
                    if queue.pending.isEmpty { Button("Clear") { queue.clearFinished() } }
                }
            }
            if !queue.history.isEmpty {
                Section {
                    Toggle("Only Problems", isOn: $onlyProblems.animation(.smooth))
                    ForEach(records) { record in
                        KSignRecordRow(record: record)
                            .contextMenu {
                                if let message = record.message {
                                    Button("Copy Message", systemImage: "doc.on.doc") { UIPasteboard.general.string = message }
                                }
                            }
                    }
                } header: {
                    Text("History")
                } footer: {
                    Text("The last 200 are kept. Press and hold a problem to copy its message.")
                }
                Section { Button("Clear History", role: .destructive) { queue.clearHistory() } }
            }
        }
        .navigationTitle("Activity")
        .kPage()
        .overlay {
            if queue.jobs.isEmpty && queue.history.isEmpty {
                ContentUnavailableView("Nothing Signed Yet", systemImage: "signature", description: Text("Apps you install and sign show here."))
            }
        }
    }
}

/// Presets, warnings and storage.
@available(iOS 26.0, *)
struct KSignOptionsPage: View {
    @ObservedObject private var queue = KSignQueue.shared
    @ObservedObject private var library = KIPALibrary.shared
    @AppStorage(KSignWarnings.enabledKey) private var warnings = true
    @State private var editing: KSignPreset?
    @State private var storage: KSignStorage?
    @State private var asksToDelete = false

    var body: some View {
        List {
            Section {
                Picker("Use", selection: $queue.presetID) {
                    ForEach(queue.presets) { Text($0.name).tag($0.id) }
                }
                ForEach(queue.presets) { preset in
                    Button { editing = preset } label: {
                        HStack {
                            Label(preset.name, systemImage: "slider.horizontal.below.square.filled.and.square")
                            Spacer()
                            Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .deleteDisabled(preset.id == KSignPreset.standard.id)
                }
                .onDelete { offsets in
                    let gone = offsets.map { queue.presets[$0].id }
                    queue.presets.removeAll { gone.contains($0.id) }
                    if gone.contains(queue.presetID) { queue.presetID = KSignPreset.standard.id }
                }
                Button("New Preset", systemImage: "plus") { editing = KSignPreset(name: "") }
            } header: {
                Text("Signing Presets")
            } footer: {
                Text("A preset is a set of choices used for every install while it's picked.")
            }

            Section {
                Toggle("Warn Me Before Things Expire", isOn: $warnings)
                    .onChange(of: warnings) { KSignWarnings.schedule() }
            } footer: {
                Text("Sends a notification 7, 3 and 1 days before your certificate or Kestrel OS runs out, and a banner when you open Kestrel OS.")
            }

            Section("Storage") {
                LabeledContent("Installed apps", value: storage?.apps.formatted(.byteCount(style: .file)) ?? "…")
                LabeledContent("Imported IPAs", value: storage?.ipas.formatted(.byteCount(style: .file)) ?? "…")
                Button("Delete All Imported IPAs", role: .destructive) { asksToDelete = true }
                    .disabled(library.items.isEmpty || queue.isRunning)
                    .confirmationDialog("Delete \(library.items.count) IPAs?", isPresented: $asksToDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) { for item in library.items { library.remove(item) } }
                    } message: {
                        Text("Installed apps stay. You need the files again to reinstall.")
                    }
            }
        }
        .navigationTitle("Options")
        .kPage()
        .task(id: library.items.count) { storage = await KSignStorage.measure() }
        .sheet(item: $editing) { KSignPresetEditor(preset: $0) }
    }
}

@available(iOS 26.0, *)
struct KSignPresetEditor: View {
    @State var preset: KSignPreset
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = KCertificateStore.shared
    @ObservedObject private var queue = KSignQueue.shared

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $preset.name)
                    Picker("Certificate", selection: $preset.certificateID) {
                        Text("The one in use").tag(UUID?.none)
                        ForEach(store.certificates.filter(\.canSign)) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                }
                Section {
                    Toggle("Replace Without Asking", isOn: $preset.replaces)
                    Toggle("Delete the IPA Afterwards", isOn: $preset.deletesIPA)
                } footer: {
                    Text("Replacing keeps the app's data.")
                }
                Section {
                    Toggle("Fix Opening Files", isOn: $preset.fixesFilePicker)
                    Toggle("Fix Notifications", isOn: $preset.fixesNotifications)
                    Toggle("Use the App's Own iOS Look", isOn: $preset.spoofsSDK)
                    Toggle("Open With JIT", isOn: $preset.needsJIT)
                } header: {
                    Text("New Apps")
                } footer: {
                    Text("Set when an app is installed for the first time. An app that is already installed keeps its own settings.")
                }
            }
            .navigationTitle("Preset")
            .scrollContentBackground(.visible)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let index = queue.presets.firstIndex(where: { $0.id == preset.id }) { queue.presets[index] = preset } else { queue.presets.append(preset) }
                        dismiss()
                    }
                    .disabled(preset.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
