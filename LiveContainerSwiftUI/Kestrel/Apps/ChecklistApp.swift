import SwiftUI

@available(iOS 26.0, *)
struct ChecklistItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var done: Bool = false
}

@available(iOS 26.0, *)
struct ChecklistApp: View {
    @AppStorage("app.checklist") private var stored = Data()
    @State private var items: [ChecklistItem] = []
    @State private var draft = ""
    @State private var loaded = false
    @FocusState private var typing: Bool

    private var remaining: Int { items.filter { !$0.done }.count }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Image(systemName: "plus.circle.fill").foregroundStyle(Color.accentColor)
                        TextField("Add an item", text: $draft)
                            .focused($typing)
                            .submitLabel(.done)
                            .onSubmit(add)
                    }
                }
                Section(remaining == 0 && !items.isEmpty ? "All done!" : "\(remaining) left") {
                    ForEach($items) { $item in
                        HStack {
                            Button {
                                withAnimation { item.done.toggle() }
                            } label: {
                                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                    .font(.title2)
                                    .foregroundStyle(item.done ? Color.green : Color.secondary)
                            }
                            .buttonStyle(.plain)
                            TextField("Item", text: $item.text)
                                .strikethrough(item.done)
                                .foregroundStyle(item.done ? Color.secondary : Color.primary)
                        }
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                    .onMove { items.move(fromOffsets: $0, toOffset: $1) }
                }
            }
            .navigationTitle("Checklist")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear Done") {
                        withAnimation { items.removeAll { $0.done } }
                    }
                    .disabled(!items.contains { $0.done })
                }
            }
        }
        .onAppear(perform: load)
        .onChange(of: items) { _, newValue in
            guard loaded else { return }
            stored = (try? JSONEncoder().encode(newValue)) ?? Data()
        }
    }

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        withAnimation { items.append(ChecklistItem(text: text)) }
        draft = ""
        typing = true
    }

    private func load() {
        guard !loaded else { return }
        if let decoded = try? JSONDecoder().decode([ChecklistItem].self, from: stored) {
            items = decoded
        } else {
            items = [ChecklistItem(text: "Try every app in Kestrel OS"),
                     ChecklistItem(text: "Change the wallpaper in Settings"),
                     ChecklistItem(text: "Beat your Snake high score")]
        }
        loaded = true
    }
}
