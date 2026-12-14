import SwiftUI
import Charts

struct AssetIcon: View {
    let asset: Asset
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: asset.colorHex))
            Text(asset.short)
                .font(.system(size: size * 0.3, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .padding(4)
        }
        .frame(width: size, height: size)
    }
}

struct ChangePill: View {
    let value: Double
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: value >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.caption2.weight(.bold))
            Text(Fmt.pct(value)).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .foregroundStyle(Theme.color(for: value))
        .background(Theme.color(for: value).opacity(0.15))
        .clipShape(Capsule())
    }
}

struct Tag: View {
    let text: String
    var color: Color = Theme.text2
    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 6).padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

struct InfoRow: View {
    let title: String
    let value: String
    var color: Color = .white
    var body: some View {
        HStack {
            Text(title).foregroundStyle(Theme.text2)
            Spacer()
            Text(value).foregroundStyle(color).monospacedDigit().fontWeight(.medium)
        }
        .font(.subheadline)
    }
}

struct LiveDot: View {
    let on: Bool
    @State private var pulse = false
    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(on ? Theme.accent : Theme.red)
                .frame(width: 7, height: 7)
                .opacity(pulse ? 0.35 : 1)
                .animation(.easeInOut(duration: 0.9).repeatForever(), value: pulse)
            Text(on ? "LIVE" : "Offline").font(.caption2.weight(.bold)).foregroundStyle(Theme.text2)
        }
        .onAppear { pulse = true }
    }
}

/// Bitpanda-ähnlicher Linienchart mit Verlauf und Finger-Scrubbing.
struct PriceChart: View {
    let points: [PricePoint]
    let color: Color
    @Binding var scrub: PricePoint?

    var body: some View {
        let values = points.map(\.p)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 1
        let pad = max((hi - lo) * 0.08, hi * 0.0005)
        let yMin = lo - pad
        let yMax = hi + pad

        Chart {
            ForEach(points) { pt in
                AreaMark(x: .value("Zeit", pt.t),
                         yStart: .value("Min", yMin),
                         yEnd: .value("Preis", pt.p))
                    .foregroundStyle(LinearGradient(colors: [color.opacity(0.35), color.opacity(0.0)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Zeit", pt.t), y: .value("Preis", pt.p))
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .interpolationMethod(.monotone)
            }
            if let s = scrub {
                RuleMark(x: .value("Zeit", s.t))
                    .foregroundStyle(.white.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                PointMark(x: .value("Zeit", s.t), y: .value("Preis", s.p))
                    .foregroundStyle(color)
                    .symbolSize(90)
            }
        }
        .chartYScale(domain: yMin...max(yMax, yMin + 0.0000001))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                guard let plot = proxy.plotFrame else { return }
                                let x = v.location.x - geo[plot].origin.x
                                guard let d: Date = proxy.value(atX: x) else { return }
                                if let nearest = points.min(by: {
                                    abs($0.t.timeIntervalSince(d)) < abs($1.t.timeIntervalSince(d))
                                }), nearest != scrub {
                                    scrub = nearest
                                    UISelectionFeedbackGenerator().selectionChanged()
                                }
                            }
                            .onEnded { _ in scrub = nil }
                    )
            }
        }
    }
}

struct RangePicker: View {
    @Binding var range: ChartRange
    var body: some View {
        HStack(spacing: 6) {
            ForEach(ChartRange.allCases) { r in
                Button { range = r } label: {
                    Text(r.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundStyle(range == r ? .black : Theme.text2)
                        .background(range == r ? Theme.accent : Theme.card)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
