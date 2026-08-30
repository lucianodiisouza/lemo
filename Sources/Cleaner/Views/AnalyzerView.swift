import SwiftUI

@MainActor
final class AnalyzerModel: ObservableObject {
    @Published var path: String
    @Published var entries: [DiskEntry] = []
    @Published var error: String?
    @Published var loading = false
    @Published var history: [String] = []

    private let service = MoleService()

    init() {
        self.path = FileManager.default.homeDirectoryForCurrentUser.path
    }

    var maxSize: Int64 { entries.map(\.size).max() ?? 1 }

    func scan(_ newPath: String? = nil) async {
        if let newPath { path = newPath }
        loading = true
        defer { loading = false }
        do {
            let result = try await service.analyze(path: path)
            entries = result.entries.sorted { $0.size > $1.size }
            error = nil
            if history.last != path { history.append(path) }
        } catch {
            self.error = error.localizedDescription
            entries = []
        }
    }

    func enter(_ entry: DiskEntry) async {
        guard entry.isDir else { return }
        await scan(entry.path)
    }

    func up() async {
        let parent = (path as NSString).deletingLastPathComponent
        if !parent.isEmpty, parent != path { await scan(parent) }
    }
}

enum AnalyzerViewMode: String, CaseIterable {
    case list = "List"
    case treemap = "Treemap"
    var icon: String { self == .list ? "list.bullet" : "square.grid.3x3.fill" }
}

struct AnalyzerView: View {
    @StateObject private var model = AnalyzerModel()
    @State private var mode: AnalyzerViewMode = .list

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            breadcrumb

            if let error = model.error {
                ErrorBanner(message: error)
            }

            if model.loading {
                ProgressView("Scanning \(model.path)…")
                    .frame(maxWidth: .infinity, minHeight: 300)
            } else {
                switch mode {
                case .list: list
                case .treemap:
                    TreemapView(entries: model.entries) { entry in
                        Task { await model.enter(entry) }
                    }
                }
            }
        }
        .padding(24)
        .background(.background)
        .task { await model.scan() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Disk Analyzer").font(.largeTitle.bold())
                Text("Find what's eating your space").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Picker("", selection: $mode) {
                ForEach(AnalyzerViewMode.allCases, id: \.self) { m in
                    Image(systemName: m.icon).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            Button {
                Task { await model.up() }
            } label: { Label("Up", systemImage: "arrow.up") }
                .disabled(model.loading)
            Button {
                Task { await model.scan() }
            } label: { Label("Rescan", systemImage: "arrow.clockwise") }
                .buttonStyle(.borderedProminent)
                .disabled(model.loading)
        }
    }

    private var breadcrumb: some View {
        HStack(spacing: 6) {
            Image(systemName: "folder")
                .foregroundStyle(.secondary)
            Text(model.path)
                .font(.callout.monospaced())
                .lineLimit(1)
                .truncationMode(.head)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(model.entries) { entry in
                    EntryRow(entry: entry, maxSize: model.maxSize) {
                        Task { await model.enter(entry) }
                    }
                }
                if model.entries.isEmpty {
                    Text("Nothing to show here.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                }
            }
        }
    }
}

struct EntryRow: View {
    var entry: DiskEntry
    var maxSize: Int64
    var onOpen: () -> Void

    private var fraction: Double {
        maxSize > 0 ? Double(entry.size) / Double(maxSize) : 0
    }

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: entry.isDir ? "folder.fill" : "doc")
                    .foregroundStyle(entry.isDir ? Color.accentColor : .secondary)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.name).lineLimit(1)
                    UsageBar(fraction: fraction, tint: .accentColor.opacity(0.8))
                }
                Spacer(minLength: 12)
                Text(Format.bytes(entry.size))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 80, alignment: .trailing)
                if entry.isDir {
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                } else {
                    Color.clear.frame(width: 10)
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!entry.isDir)
        .background(.background.secondary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }
}
