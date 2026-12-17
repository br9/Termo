import SwiftUI

/// Display strings and colors shared by the menu bar and the panel.
///
/// Numbers follow the user's locale, so a Turkish system shows `2.317 rpm`
/// and `%45`.
enum Format {
  static func degrees(_ value: Double?) -> String {
    value.map { "\(Int($0.rounded()))°" } ?? "–°"
  }

  static func percent(_ fraction: Double) -> String {
    fraction.formatted(.percent.precision(.fractionLength(0)))
  }

  static func gigabytes(_ bytes: Double) -> String {
    (bytes / 1_073_741_824).formatted(.number.precision(.fractionLength(1))) + " GB"
  }

  static func rpm(_ value: Double) -> String {
    Int(value.rounded()).formatted() + " rpm"
  }

  static func watts(_ value: Double, fractionDigits: Int = 1) -> String {
    value.formatted(.number.precision(.fractionLength(fractionDigits))) + " W"
  }

  static func thermometerSymbol(_ celsius: Double?) -> String {
    switch celsius ?? 0 {
    case ..<55: "thermometer.low"
    case ..<80: "thermometer.medium"
    default: "thermometer.high"
    }
  }

  /// Green while cool, orange when warm, red near throttling.
  static func temperatureColor(_ celsius: Double?) -> Color {
    switch celsius ?? 0 {
    case ..<65: .green
    case ..<85: .orange
    default: .red
    }
  }

  static func loadColor(_ fraction: Double) -> Color {
    switch fraction {
    case ..<0.5: .teal
    case ..<0.8: .orange
    default: .red
    }
  }
}
