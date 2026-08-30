import SwiftUI

@MainActor
final class DashboardModel: ObservableObject {
    @Published var status: SystemStatus?
    @Published var cpuHistory: [CPUSample] = []
    @Published var error: String?
    @Published var loading = false
    @Published var live = false

    private let service = MoleService()
    private var streamTask: Task<Void, Never>?
    private var savedHardware: SystemStatus.Hardware?
    private var sampleCounter = 0
    private let maxHistory = 60

    /// One-shot fetch — also captures the hardware header the watch stream omits.
    func refresh() async {
        loading = true
        defer { loading = false }
        do {
            let s = try await service.fetchStatus()
            if let hw = s.hardware, !(hw.model ?? "").isEmpty { savedHardware = hw }
            apply(s)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func toggleLive() {
        live ? stopLive() : startLive()
    }

    func startLive() {
        guard streamTask == nil else { return }
        live = true
        streamTask = Task { [weak self] in
            guard let self else { return }
            do {
                for try await tick in service.statusStream(interval: "1s") {
                    if Task.isCancelled { break }
                    await MainActor.run { self.apply(tick) }
                }
            } catch {
                await MainActor.run { self.error = error.localizedDescription; self.stopLive() }
            }
        }
    }

    func stopLive() {
        streamTask?.cancel()
        streamTask = nil
        live = false
    }

    private func apply(_ incoming: SystemStatus) {
        var merged = incoming
        // Watch ticks drop the hardware header — keep the one from the snapshot.
        if (merged.hardware?.model ?? "").isEmpty { merged.hardware = savedHardware }
        status = merged

        let usage = merged.cpu?.usage ?? 0
        sampleCounter += 1
        cpuHistory.append(CPUSample(id: sampleCounter, value: usage))
        if cpuHistory.count > maxHistory {
            cpuHistory.removeFirst(cpuHistory.count - maxHistory)
        }
    }
}

struct DashboardView: View {
    @StateObject private var model = DashboardModel()

    private let columns = [GridItem(.adaptive(minimum: 200), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if let error = model.error {
                    ErrorBanner(message: error)
                }

                if let status = model.status {
                    healthAndGauges(status)
                    LiveCPUChart(samples: model.cpuHistory, live: model.live)
                    if let perCore = status.cpu?.perCore, !perCore.isEmpty {
                        PerCoreBars(perCore: perCore)
                    }
                    tiles(status)
                    disks(status)
                } else if model.loading {
                    ProgressView("Reading system status…")
                        .frame(maxWidth: .infinity, minHeight: 300)
                }
            }
            .padding(24)
        }
        .background(.background)
        .task { await model.refresh() }
        .onDisappear { model.stopLive() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("System Health")
                    .font(.largeTitle.bold())
                if let hw = model.status?.hardware {
                    Text("\(hw.model ?? "Mac") · \(hw.cpuModel ?? "") · \(hw.totalRam ?? "")")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Toggle(isOn: Binding(get: { model.live }, set: { _ in model.toggleLive() })) {
                Label("Live", systemImage: "dot.radiowaves.left.and.right")
            }
            .toggleStyle(.button)
            .tint(.green)

            Button {
                Task { await model.refresh() }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.loading || model.live)
        }
    }

    private func healthAndGauges(_ status: SystemStatus) -> some View {
        HStack(spacing: 14) {
            Card {
                HStack(spacing: 20) {
                    ProgressRing(
                        progress: Double(status.healthScore ?? 0) / 100,
                        label: "\(status.healthScore ?? 0)",
                        caption: "Health",
                        tint: usageColor(1 - Double(status.healthScore ?? 0) / 100)
                    )
                    .frame(width: 120, height: 120)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(status.healthScoreMsg ?? "—")
                            .font(.title2.bold())
                        if let up = status.uptime {
                            Label("Up \(up)", systemImage: "clock")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        if let procs = status.procs {
                            Label("\(procs) processes", systemImage: "cpu")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
            }

            if let cpu = status.cpu {
                Card {
                    ProgressRing(
                        progress: (cpu.usage ?? 0) / 100,
                        label: Format.percent(cpu.usage),
                        caption: "CPU",
                        tint: usageColor((cpu.usage ?? 0) / 100)
                    )
                    .frame(width: 120, height: 120)
                    .frame(maxWidth: .infinity)
                }
                .frame(width: 180)
            }

            if let mem = status.memory {
                Card {
                    ProgressRing(
                        progress: (mem.usedPercent ?? 0) / 100,
                        label: Format.percent(mem.usedPercent),
                        caption: "Memory",
                        tint: usageColor((mem.usedPercent ?? 0) / 100)
                    )
                    .frame(width: 120, height: 120)
                    .frame(maxWidth: .infinity)
                }
                .frame(width: 180)
            }
        }
    }

    private func tiles(_ status: SystemStatus) -> some View {
        LazyVGrid(columns: columns, spacing: 14) {
            if let cpu = status.cpu {
                StatTile(title: "Load (1m)", value: String(format: "%.2f", cpu.load1 ?? 0),
                         subtitle: "\(cpu.coreCount ?? 0) cores", systemImage: "waveform.path.ecg", tint: .blue)
            }
            if let mem = status.memory {
                StatTile(title: "Memory Used", value: Format.bytes(mem.used),
                         subtitle: "of \(Format.bytes(mem.total))", systemImage: "memorychip", tint: .purple)
                StatTile(title: "Cached", value: Format.bytes(mem.cached),
                         subtitle: "reclaimable", systemImage: "arrow.triangle.2.circlepath", tint: .teal)
            }
            if let disk = status.disks?.first(where: { $0.mount == "/" }) {
                StatTile(title: "Purgeable", value: Format.bytes(disk.purgeable),
                         subtitle: "on \(disk.mount)", systemImage: "trash", tint: .pink)
            }
        }
    }

    @ViewBuilder
    private func disks(_ status: SystemStatus) -> some View {
        if let disks = status.disks, !disks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Volumes").font(.title3.bold())
                ForEach(disks) { disk in
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: disk.external == true ? "externaldrive" : "internaldrive")
                                    .foregroundStyle(.secondary)
                                Text(disk.mount).font(.headline)
                                if let fs = disk.fstype {
                                    Text(fs).font(.caption).foregroundStyle(.tertiary)
                                }
                                Spacer()
                                Text("\(Format.bytes(disk.used)) / \(Format.bytes(disk.total))")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            UsageBar(fraction: (disk.usedPercent ?? 0) / 100,
                                     tint: usageColor((disk.usedPercent ?? 0) / 100))
                        }
                    }
                }
            }
        }
    }
}

struct ErrorBanner: View {
    var message: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.callout)
                .textSelection(.enabled)
            Spacer()
        }
        .padding(14)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}
