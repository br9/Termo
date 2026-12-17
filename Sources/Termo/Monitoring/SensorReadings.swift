import Foundation

/// What a group of temperature sensors measures.
enum SensorKind: Hashable {
  /// Cores of one performance level; level 0 is the fastest cluster.
  case cpuCluster(level: Int)
  case gpu, soc, ssd, battery, wifi

  var isCPU: Bool {
    if case .cpuCluster = self { true } else { false }
  }
}

/// SMC keys that together measure one ``SensorKind``.
struct SensorGroup {
  let kind: SensorKind
  let name: String
  let symbol: String
  let keys: [String]
}

/// Latest readings of a sensor group, in °C.
struct TemperatureReading: Identifiable {
  let kind: SensorKind
  let name: String
  let symbol: String
  let average: Double
  let maximum: Double

  var id: SensorKind { kind }
}

/// Current and allowed speed of one fan, in RPM.
struct FanReading: Identifiable {
  let id: Int
  let rpm: Double
  /// Speed the SMC is steering towards; a stopped fan needs a few seconds
  /// to start, so this leads `rpm` after a mode change.
  let target: Double?
  let minimum: Double
  let maximum: Double

  var isStopped: Bool { rpm < 1 && (target ?? 0) < 1 }

  /// Whether the fan is still spinning up or down towards its target.
  var isChangingSpeed: Bool {
    guard let target else { return false }
    return abs(target - rpm) > 300
  }

  /// Position of the current speed within the fan's range, 0...1.
  var fraction: Double {
    maximum > minimum ? min(max((rpm - minimum) / (maximum - minimum), 0), 1) : 0
  }
}
