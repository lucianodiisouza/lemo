import SwiftUI

/// A Mole maintenance command exposed as a preview + Terminal hand-off flow.
enum MaintenanceCommand {
    case clean
    case purge

    var command: String {
        switch self {
        case .clean: return "clean"
        case .purge: return "purge"
        }
    }
    var title: String {
        switch self {
        case .clean: return "Clean"
        case .purge: return "Purge"
        }
    }
    var subtitle: String {
        switch self {
        case .clean: return "Preview reclaimable caches, logs, and leftovers"
        case .purge: return "Preview old project build artifacts (node_modules, target, …)"
        }
    }
    var actionLabel: String {
        switch self {
        case .clean: return "Clean in Terminal…"
        case .purge: return "Purge in Terminal…"
        }
    }
    var icon: String {
        switch self {
        case .clean: return "sparkles"
        case .purge: return "trash"
        }
    }
    var dialogTitle: String {
        switch self {
        case .clean: return "Open Terminal to run Mole cleanup?"
        case .purge: return "Open Terminal to purge project artifacts?"
        }
    }
    var dialogMessage: String {
        "This launches Terminal running `mo \(command)`. Mole asks for confirmation (and your password where needed) before deleting anything — you stay in control. Lemo never deletes files itself."
    }
}

@MainActor
final class MaintenanceModel: ObservableObject {
    @Published var preview = ""
    @Published var error: String?
    @Published var loading = false

    private let service = MoleService()

    func runDryRun(_ command: MaintenanceCommand) async {
        loading = true
        defer { loading = false }
        do {
            preview = try await service.dryRunPreview(command: command.command)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func openInTerminal(_ command: MaintenanceCommand) async {
        do {
            try await service.openInTerminal(command: command.command)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct MaintenanceView: View {
    let command: MaintenanceCommand
    @StateObject private var model = MaintenanceModel()
    @State private var confirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            noticeBanner

            if let error = model.error {
                ErrorBanner(message: error)
            }

            if model.loading {
                ProgressView("Computing preview…")
                    .frame(maxWidth: .infinity, minHeight: 260)
            } else if model.preview.isEmpty {
                emptyState
            } else {
                ScrollView {
                    Text(model.preview)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                }
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(24)
        .background(.background)
        // Reset preview when switching between maintenance sections.
        .id(command.command)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(command.title).font(.largeTitle.bold())
                Text(command.subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await model.runDryRun(command) }
            } label: { Label("Preview (Dry Run)", systemImage: "eye") }
                .buttonStyle(.bordered)
                .disabled(model.loading)
            Button {
                confirm = true
            } label: { Label(command.actionLabel, systemImage: command.icon) }
                .buttonStyle(.borderedProminent)
                .disabled(model.loading)
        }
        .confirmationDialog(command.dialogTitle, isPresented: $confirm, titleVisibility: .visible) {
            Button("Open Terminal") { Task { await model.openInTerminal(command) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(command.dialogMessage)
        }
    }

    private var noticeBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill").foregroundStyle(.blue)
            Text("Previews never delete anything. Actual removal runs Mole's interactive tool in Terminal, where you confirm each step.")
                .font(.callout)
            Spacer()
        }
        .padding(14)
        .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: command.icon)
                .font(.system(size: 44)).foregroundStyle(.tint)
            Text("Run a dry-run preview to see what Mole would \(command.command).")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 260)
    }
}
