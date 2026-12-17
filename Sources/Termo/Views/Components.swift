import SwiftUI

struct Card<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 8) { content }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(10)
      .background(.background.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator.opacity(0.5)))
      .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
  }
}

struct CardTitle: View {
  let title: LocalizedStringKey
  let symbol: String

  init(_ title: LocalizedStringKey, symbol: String) {
    self.title = title
    self.symbol = symbol
  }

  var body: some View {
    Label(title, systemImage: symbol)
      .font(.caption.weight(.semibold))
      .foregroundStyle(.secondary)
      .textCase(.uppercase)
  }
}

struct BigValue: View {
  let text: String
  let color: Color

  init(_ text: String, color: Color) {
    self.text = text
    self.color = color
  }

  var body: some View {
    Text(text)
      .font(.system(size: 26, weight: .semibold, design: .rounded).monospacedDigit())
      .foregroundStyle(color.gradient)
      .contentTransition(.numericText())
  }
}

struct Metric: View {
  let label: LocalizedStringKey
  let value: String
  let color: Color

  var body: some View {
    HStack(spacing: 6) {
      Text(label).foregroundStyle(.secondary)
      Text(value)
        .fontWeight(.semibold)
        .monospacedDigit()
        .foregroundStyle(color)
        .contentTransition(.numericText())
    }
    .font(.callout)
  }
}

struct LoadBar: View {
  let fraction: Double
  let caption: String

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Bar(fraction: fraction, color: Format.loadColor(fraction))
      Text(caption).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
    }
  }
}

/// Horizontal fill bar with a soft glow.
struct Bar: View {
  let fraction: Double
  let color: Color

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .leading) {
        Capsule().fill(.quaternary)
        Capsule()
          .fill(color.gradient)
          .frame(width: max(6, proxy.size.width * min(max(fraction, 0), 1)))
          .shadow(color: color.opacity(0.6), radius: 3)
      }
    }
    .frame(height: 6)
    .animation(.easeOut(duration: 0.4), value: fraction)
  }
}

/// Gauge-style ring for the hottest CPU sensor, scaled 20–110 °C.
struct TemperatureRing: View {
  let celsius: Double?

  var body: some View {
    let fraction = min(max(((celsius ?? 20) - 20) / 90, 0), 1)
    let color = Format.temperatureColor(celsius)
    ZStack {
      Circle()
        .trim(from: 0, to: 0.75)
        .stroke(.quaternary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
        .rotationEffect(.degrees(135))
      Circle()
        .trim(from: 0, to: 0.75 * fraction)
        .stroke(color.gradient, style: StrokeStyle(lineWidth: 8, lineCap: .round))
        .shadow(color: color.opacity(0.5), radius: 4)
        .rotationEffect(.degrees(135))
      VStack(spacing: -2) {
        Text(Format.degrees(celsius))
          .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
          .contentTransition(.numericText())
        Text("max").font(.caption2).foregroundStyle(.secondary)
      }
    }
    .frame(width: 78, height: 78)
    .animation(.easeOut(duration: 0.5), value: fraction)
  }
}

/// A filled line chart of recent samples.
struct Sparkline: View {
  let values: [Double]
  let range: ClosedRange<Double>
  let color: Color
  let label: LocalizedStringKey

  var body: some View {
    GeometryReader { proxy in
      let points = Self.points(values, range: range, size: proxy.size)
      ZStack(alignment: .topLeading) {
        if let first = points.first, let last = points.last {
          Path { path in
            path.move(to: CGPoint(x: first.x, y: proxy.size.height))
            points.forEach { path.addLine(to: $0) }
            path.addLine(to: CGPoint(x: last.x, y: proxy.size.height))
          }
          .fill(LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)],
                               startPoint: .top, endPoint: .bottom))
          Path { $0.addLines(points) }
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }
        Text(label).font(.caption2).foregroundStyle(.secondary).padding(2)
      }
    }
    .frame(height: 34)
    .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
    .clipShape(RoundedRectangle(cornerRadius: 6))
  }

  private static func points(
    _ values: [Double], range: ClosedRange<Double>, size: CGSize
  ) -> [CGPoint] {
    let step = size.width / CGFloat(SystemMonitor.historyLength - 1)
    let offset = CGFloat(SystemMonitor.historyLength - values.count) * step
    let span = range.upperBound - range.lowerBound
    return values.enumerated().map { index, value in
      let normalized = min(max((value - range.lowerBound) / span, 0), 1)
      return CGPoint(x: offset + CGFloat(index) * step,
                     y: size.height * (1 - normalized * 0.9))
    }
  }
}
