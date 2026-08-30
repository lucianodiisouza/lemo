import SwiftUI

enum Section: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard"
    case analyzer = "Disk Analyzer"
    case clean = "Clean"
    case purge = "Purge"
    case history = "History"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "gauge.with.dots.needle.67percent"
        case .analyzer: return "chart.pie.fill"
        case .clean: return "sparkles"
        case .purge: return "trash"
        case .history: return "clock.arrow.circlepath"
        }
    }
}

struct ContentView: View {
    @State private var selection: Section = .dashboard

    var body: some View {
        NavigationSplitView {
            List(Section.allCases, selection: $selection) { section in
                Label(section.rawValue, systemImage: section.icon)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
            .safeAreaInset(edge: .top) {
                HStack(spacing: 8) {
                    Image(systemName: "wand.and.stars")
                        .font(.title3)
                        .foregroundStyle(.tint)
                    Text("Cleaner")
                        .font(.title3.bold())
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 6)
            }
        } detail: {
            switch selection {
            case .dashboard: DashboardView()
            case .analyzer: AnalyzerView()
            case .clean: MaintenanceView(command: .clean)
            case .purge: MaintenanceView(command: .purge)
            case .history: HistoryView()
            }
        }
    }
}
