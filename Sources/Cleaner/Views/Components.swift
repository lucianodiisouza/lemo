import SwiftUI

/// A soft card container.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(.quaternary, lineWidth: 1)
            )
    }
}

/// A compact metric tile.
struct StatTile: View {
    var title: String
    var value: String
    var subtitle: String?
    var systemImage: String
    var tint: Color = .accentColor

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: systemImage)
                        .font(.title3)
                        .foregroundStyle(tint)
                    Spacer()
                }
                Text(value)
                    .font(.system(.title, design: .rounded).weight(.semibold))
                    .contentTransition(.numericText())
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}

/// A circular progress ring with a centered label.
struct ProgressRing: View {
    var progress: Double            // 0...1
    var label: String
    var caption: String
    var tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: 12)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(tint.gradient, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.snappy, value: progress)
            VStack(spacing: 2) {
                Text(label)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// A labeled horizontal usage bar.
struct UsageBar: View {
    var fraction: Double            // 0...1
    var tint: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: geo.size.width * max(0, min(1, fraction)))
                    .animation(.snappy, value: fraction)
            }
        }
        .frame(height: 8)
    }
}

func usageColor(_ fraction: Double) -> Color {
    switch fraction {
    case ..<0.7: return .green
    case ..<0.85: return .orange
    default: return .red
    }
}
