import SwiftUI

@MainActor
final class HistoryModel: ObservableObject {
    @Published var sessions: [History.Session] = []
    @Published var error: String?
    @Published var loading = false

    private let service = MoleService()

    func refresh() async {
        loading = true
        defer { loading = false }
        do {
            sessions = try await service.fetchHistory().sessions
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct HistoryView: View {
    @StateObject private var model = HistoryModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                if let error = model.error {
                    ErrorBanner(message: error)
                }

                if model.loading {
                    ProgressView("Reading cleanup history…")
                        .frame(maxWidth: .infinity, minHeight: 260)
                } else if model.sessions.isEmpty {
                    empty
                } else {
                    ForEach(model.sessions) { session in
                        SessionCard(session: session)
                    }
                }
            }
            .padding(24)
        }
        .background(.background)
        .task { await model.refresh() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("History").font(.largeTitle.bold())
                Text("Past cleanup and optimization sessions")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await model.refresh() }
            } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                .buttonStyle(.borderedProminent)
                .disabled(model.loading)
        }
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 44)).foregroundStyle(.tint)
            Text("No cleanup history yet.").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 260)
    }
}

struct SessionCard: View {
    var session: History.Session

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(.tint)
                    Text(session.command.capitalized).font(.headline)
                    Spacer()
                    if let size = session.size {
                        Text(size)
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .foregroundStyle(.green)
                    }
                }
                if let started = session.startedAt {
                    Label(started, systemImage: "calendar")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let a = session.actions {
                    HStack(spacing: 8) {
                        pill("Removed", a.removed, .green)
                        pill("Trashed", a.trashed, .blue)
                        pill("Skipped", a.skipped, .gray)
                        pill("Failed", a.failed, .red)
                    }
                }
            }
        }
    }

    private var icon: String {
        switch session.command {
        case "clean": return "sparkles"
        case "optimize": return "bolt.fill"
        case "purge": return "trash.fill"
        case "uninstall": return "xmark.bin.fill"
        default: return "checkmark.seal.fill"
        }
    }

    @ViewBuilder
    private func pill(_ label: String, _ value: Int?, _ color: Color) -> some View {
        if let value, value > 0 {
            HStack(spacing: 4) {
                Text("\(value)").font(.caption.bold().monospacedDigit())
                Text(label).font(.caption2)
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
        }
    }
}
