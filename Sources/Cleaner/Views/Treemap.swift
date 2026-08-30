import SwiftUI

/// Squarified treemap layout (Bruls, Huizing & van Wijk).
/// Produces rects for `values` (assumed sorted descending) inside `rect`,
/// aiming for tiles as close to square as possible.
enum Treemap {
    static func layout(values: [Double], in rect: CGRect) -> [CGRect] {
        let positive = values.filter { $0 > 0 }
        let total = positive.reduce(0, +)
        guard total > 0, rect.width > 0, rect.height > 0 else {
            return Array(repeating: .zero, count: values.count)
        }
        let scale = (rect.width * rect.height) / total

        var result: [CGRect] = []
        var remaining = rect
        var row: [Double] = []
        var index = 0
        let areas = positive.map { $0 * scale }

        func side(_ r: CGRect) -> CGFloat { min(r.width, r.height) }

        while index < areas.count {
            let a = areas[index]
            let w = side(remaining)
            if row.isEmpty || worst(row, w) >= worst(row + [a], w) {
                row.append(a)
                index += 1
            } else {
                place(row, in: &remaining, into: &result)
                row = []
            }
        }
        if !row.isEmpty { place(row, in: &remaining, into: &result) }

        // Pad back any zero-value entries that were filtered out.
        if result.count < values.count {
            result.append(contentsOf: Array(repeating: .zero, count: values.count - result.count))
        }
        return result
    }

    private static func worst(_ row: [Double], _ w: CGFloat) -> CGFloat {
        let s = row.reduce(0, +)
        guard s > 0, let rMax = row.max(), let rMin = row.min(), rMin > 0 else { return .infinity }
        let w2 = w * w
        let s2 = s * s
        return max((w2 * CGFloat(rMax)) / s2, s2 / (w2 * CGFloat(rMin)))
    }

    private static func place(_ row: [Double], in remaining: inout CGRect, into result: inout [CGRect]) {
        let s = row.reduce(0, +)
        guard s > 0 else { return }
        let horizontal = remaining.width <= remaining.height
        let sideLen = horizontal ? remaining.width : remaining.height
        let thickness = CGFloat(s) / sideLen

        var offset: CGFloat = 0
        for area in row {
            let length = CGFloat(area) / thickness
            let r: CGRect
            if horizontal {
                r = CGRect(x: remaining.minX + offset, y: remaining.minY, width: length, height: thickness)
            } else {
                r = CGRect(x: remaining.minX, y: remaining.minY + offset, width: thickness, height: length)
            }
            result.append(r)
            offset += length
        }

        if horizontal {
            remaining = CGRect(x: remaining.minX, y: remaining.minY + thickness,
                               width: remaining.width, height: remaining.height - thickness)
        } else {
            remaining = CGRect(x: remaining.minX + thickness, y: remaining.minY,
                               width: remaining.width - thickness, height: remaining.height)
        }
    }
}

struct TreemapView: View {
    var entries: [DiskEntry]
    var onOpen: (DiskEntry) -> Void

    private var maxSize: Int64 { entries.map(\.size).max() ?? 1 }

    var body: some View {
        GeometryReader { geo in
            let rects = Treemap.layout(
                values: entries.map { Double($0.size) },
                in: CGRect(origin: .zero, size: geo.size)
            )
            ZStack(alignment: .topLeading) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                    if idx < rects.count, rects[idx].width > 1, rects[idx].height > 1 {
                        tile(entry, rect: rects[idx])
                    }
                }
            }
        }
        .frame(minHeight: 420)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func tile(_ entry: DiskEntry, rect: CGRect) -> some View {
        let fraction = maxSize > 0 ? Double(entry.size) / Double(maxSize) : 0
        let base: Color = entry.isDir ? .accentColor : .secondary
        let showLabel = rect.width > 64 && rect.height > 30
        return Button {
            if entry.isDir { onOpen(entry) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                if showLabel {
                    Text(entry.name)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Text(Format.bytes(entry.size))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(width: rect.width - 2, height: rect.height - 2, alignment: .topLeading)
            .background(base.opacity(0.30 + 0.55 * fraction), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(.background.opacity(0.5), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!entry.isDir)
        .help("\(entry.name) — \(Format.bytes(entry.size))")
        .position(x: rect.midX, y: rect.midY)
    }
}
