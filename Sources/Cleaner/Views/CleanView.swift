import SwiftUI

@MainActor
final class CleanModel: ObservableObject {
    @Published var preview: String = ""
    @Published var error: String?
    @Published var loading = false

    private let service = MoleService()

    func runDryRun() async {
        loading = true
        defer { loading = false }
        do {
            preview = try await service.cleanDryRun()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func openInTerminal() async {
        do {
            try await service.openCleanInTerminal(dryRun: false)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct CleanView: View {
    @StateObject private var model = CleanModel()
    @State private var confirmClean = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Clean").font(.largeTitle.bold())
                    Text("Preview reclaimable space before removing anything")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    Task { await model.runDryRun() }
                } label: { Label("Preview (Dry Run)", systemImage: "eye") }
                    .buttonStyle(.bordered)
                    .disabled(model.loading)
                Button {
                    confirmClean = true
                } label: { Label("Clean in Terminal…", systemImage: "sparkles") }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.loading)
            }
            .confirmationDialog(
                "Open Terminal to run Mole cleanup?",
                isPresented: $confirmClean,
                titleVisibility: .visible
            ) {
                Button("Open Terminal") { Task { await model.openInTerminal() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This launches Terminal running `mo clean`. Mole will ask for confirmation and your password before deleting anything — you stay in control. Lemo never deletes files itself.")
            }

            noticeBanner

            if let error = model.error {
                ErrorBanner(message: error)
            }

            if model.loading {
                ProgressView("Computing what can be cleaned…")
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
    }

    private var noticeBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill").foregroundStyle(.blue)
            Text("Actual cleaning runs Mole's interactive tool and may need your password for system caches. This preview never deletes anything.")
                .font(.callout)
            Spacer()
        }
        .padding(14)
        .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
            Text("Run a dry-run preview to see what Mole would clean.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 260)
    }
}
