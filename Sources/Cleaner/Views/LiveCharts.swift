import SwiftUI
import Charts

struct CPUSample: Identifiable {
    let id: Int
    let value: Double
}

/// Rolling line chart of overall CPU usage over the last N samples.
struct LiveCPUChart: View {
    var samples: [CPUSample]
    var live: Bool

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("CPU Usage").font(.headline)
                    if live { LivePulse() }
                    Spacer()
                    if let last = samples.last {
                        Text(Format.percent(last.value))
                            .font(.system(.headline, design: .rounded).monospacedDigit())
                            .foregroundStyle(usageColor(last.value / 100))
                    }
                }
                Chart(samples) { sample in
                    AreaMark(
                        x: .value("t", sample.id),
                        y: .value("cpu", sample.value)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        .linearGradient(colors: [.accentColor.opacity(0.35), .accentColor.opacity(0.02)],
                                        startPoint: .top, endPoint: .bottom)
                    )
                    LineMark(
                        x: .value("t", sample.id),
                        y: .value("cpu", sample.value)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                }
                .chartYScale(domain: 0...100)
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(values: [0, 50, 100]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let v = value.as(Int.self) { Text("\(v)%") }
                        }
                    }
                }
                .frame(height: 140)
                .animation(.linear(duration: 0.25), value: samples.count)
            }
        }
    }
}

/// Per-core utilization as a compact bar row.
struct PerCoreBars: View {
    var perCore: [Double]

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Per-Core").font(.headline)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(perCore.enumerated()), id: \.offset) { _, usage in
                        let f = max(0.02, min(1, usage / 100))
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(usageColor(usage / 100).gradient)
                                .frame(height: 70 * f)
                                .frame(maxHeight: 70, alignment: .bottom)
                                .animation(.snappy, value: usage)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 70, alignment: .bottom)
            }
        }
    }
}

/// A small green "live" pulsing dot.
struct LivePulse: View {
    @State private var on = false
    var body: some View {
        Circle()
            .fill(.green)
            .frame(width: 8, height: 8)
            .opacity(on ? 1 : 0.3)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: on)
            .onAppear { on = true }
            .accessibilityLabel("Live")
    }
}
