import SwiftUI

/// The App Library as a list, with a letter strip to jump down it.
@available(iOS 26.0, *)
struct KLibraryList: View {
    let apps: [KLibraryApp]
    let showsLetters: Bool
    let open: (KLibraryApp) -> Void

    @State private var letter: String?

    private struct Group: Identifiable {
        let id: String
        let apps: [KLibraryApp]
    }

    private var groups: [Group] {
        guard showsLetters else { return [Group(id: "", apps: apps)] }
        let byLetter = Dictionary(grouping: apps) { app -> String in
            guard let first = app.name.first, first.isLetter else { return "#" }
            return String(first).uppercased()
        }
        return byLetter.keys.sorted().map { Group(id: $0, apps: byLetter[$0] ?? []) }
    }

    var body: some View {
        let groups = groups
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 4) {
                            if !group.id.isEmpty {
                                Text(group.id).font(.headline).foregroundStyle(.secondary).padding(.top, 12)
                            }
                            ForEach(group.apps) { row($0) }
                        }
                        .id(group.id)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.trailing, showsLetters ? 24 : 0)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .overlay(alignment: .trailing) {
                if showsLetters { strip(groups.map(\.id), reader: reader) }
            }
        }
    }

    private func row(_ app: KLibraryApp) -> some View {
        Button { open(app) } label: {
            HStack(spacing: 14) {
                KLibraryIcon(app: app, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name).font(.body.weight(.medium)).lineLimit(1)
                    Text(app.category).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func strip(_ letters: [String], reader: ScrollViewProxy) -> some View {
        let height = 18.0
        return VStack(spacing: 0) {
            ForEach(letters, id: \.self) { item in
                Text(item)
                    .font(.caption.bold())
                    .foregroundStyle(letter == item ? .primary : .secondary)
                    .frame(width: 30, height: height)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let index = min(max(Int(value.location.y / height), 0), letters.count - 1)
                    guard letters.indices.contains(index), letter != letters[index] else { return }
                    letter = letters[index]
                    KDevice.tap()
                    reader.scrollTo(letters[index], anchor: .top)
                }
                .onEnded { _ in letter = nil }
        )
        .padding(.trailing, 4)
        .accessibilityHidden(true)
    }
}
