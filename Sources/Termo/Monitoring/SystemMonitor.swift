import Foundation
import Observation
import SMCKit

/// Samples sensors on a timer and publishes the results to SwiftUI.
@MainActor @Observable
final class SystemMonitor {
  /// Number of samples kept for the history charts.
  static let historyLength = 90

  private(set) var temperatures: [TemperatureReading] = []
  /// Hottest CPU sensor.
  private(set) var cpuTemperature: Double?
  private(set) var cpuAverageTemperature: Double?
  private(set) var coreUsages: [Double] = []
  private(set) var cpuUsage: Double = 0
  private(set) var gpuUsage: Double?
  private(set) var memoryUsed: Double?
  private(set) var fans: [FanReading] = []
  /// Total system power in watts.
  private(set) var systemPower: Double?
  private(set) var temperatureHistory: [Double] = []
  private(set) var usageHistory: [Double] = []
  let clusters = CoreCluster.current()
  let chipName = Sysctl.string("machdep.cpu.brand_string") ?? "Mac"
  let smcAvailable: Bool

  /// Seconds between samples; persisted across launches.
  var interval: TimeInterval {
    didSet {
      guard interval != oldValue else { return }
      UserDefaults.standard.set(interval, forKey: Self.intervalKey)
      startTimer()
    }
  }

  private static let intervalKey = "interval"

  @ObservationIgnored private let smc = SMC()
  @ObservationIgnored private var groups: [SensorGroup] = []
  @ObservationIgnored private var fanCount = 0
  @ObservationIgnored private var cpuLoad = CPULoad()
  @ObservationIgnored private var timer: Timer?

  init() {
    let saved = UserDefaults.standard.double(forKey: Self.intervalKey)
    interval = saved > 0 ? saved : 2
    smcAvailable = smc != nil
    if let smc {
      groups = Self.sensorGroups(smc: smc, clusters: clusters)
      fanCount = Int(smc.value("FNum") ?? 0)
    }
    refresh()
    startTimer()
  }

  func reading(_ kind: SensorKind) -> TemperatureReading? {
    temperatures.first { $0.kind == kind }
  }

  private func startTimer() {
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) {
      [weak self] _ in MainActor.assumeIsolated { self?.refresh() }
    }
    timer?.tolerance = interval * 0.1
  }

  private func refresh() {
    coreUsages = cpuLoad.sample()
    cpuUsage = coreUsages.isEmpty
      ? 0 : coreUsages.reduce(0, +) / Double(coreUsages.count)
    gpuUsage = SystemStats.gpuUsage()
    memoryUsed = SystemStats.memoryUsed()
    readSMC()
    Self.append(cpuUsage, to: &usageHistory)
    if let cpuTemperature { Self.append(cpuTemperature, to: &temperatureHistory) }
  }

  private func readSMC() {
    guard let smc else { return }
    temperatures = groups.compactMap { group in
      // Unpowered sensors report sentinel values far outside this range.
      let values = group.keys.compactMap(smc.value).filter { (1...150).contains($0) }
      guard let maximum = values.max() else { return nil }
      return TemperatureReading(
        kind: group.kind, name: group.name, symbol: group.symbol,
        average: values.reduce(0, +) / Double(values.count), maximum: maximum)
    }
    let cpu = temperatures.filter(\.kind.isCPU)
    cpuTemperature = cpu.map(\.maximum).max()
    cpuAverageTemperature = cpu.isEmpty
      ? nil : cpu.map(\.average).reduce(0, +) / Double(cpu.count)
    fans = (0..<fanCount).compactMap { index in
      guard let rpm = smc.value("F\(index)Ac") else { return nil }
      return FanReading(id: index, rpm: rpm, target: smc.value("F\(index)Tg"),
                        minimum: smc.value("F\(index)Mn") ?? 0,
                        maximum: smc.value("F\(index)Mx") ?? 0)
    }
    systemPower = smc.value("PSTR")
  }

  private static func append(_ value: Double, to history: inout [Double]) {
    history.append(value)
    if history.count > historyLength { history.removeFirst() }
  }

  /// Groups the SMC temperature keys this Mac exposes.
  ///
  /// The prefixes were verified on an M5 Pro by loading each core cluster:
  /// `Tp` keys follow the fastest cluster (perflevel 0), `Tm` keys the second
  /// and `Tg` keys the GPU. Other chips may use different prefixes.
  private static func sensorGroups(
    smc: SMC, clusters: [CoreCluster]
  ) -> [SensorGroup] {
    let keys = smc.allKeys().filter { $0.hasPrefix("T") && smc.type(of: $0) == "flt " }
    func clusterName(_ level: Int) -> String {
      let name = clusters.first { $0.id == level }?.name ?? "\(level)"
      return String(localized: "CPU · \(name) cores")
    }
    let specs: [(SensorKind, String, String, (String) -> Bool)] = [
      (.cpuCluster(level: 0), clusterName(0), "cpu", { $0.hasPrefix("Tp") }),
      (.cpuCluster(level: 1), clusterName(1), "cpu", { $0.hasPrefix("Tm") }),
      (.gpu, "GPU", "cube.transparent", { $0.hasPrefix("Tg") }),
      (.soc, "SoC", "square.grid.3x3", { $0.hasPrefix("Ts") }),
      (.ssd, "SSD", "internaldrive", { $0 == "TH0x" }),
      (.battery, String(localized: "Battery"), "battery.75percent", { ["TB0T", "TB1T", "TB2T"].contains($0) }),
      (.wifi, "Wi‑Fi", "wifi", { $0 == "TW0P" }),
    ]
    return specs.compactMap { kind, name, symbol, matches in
      let matched = keys.filter(matches)
      return matched.isEmpty
        ? nil : SensorGroup(kind: kind, name: name, symbol: symbol, keys: matched)
    }
  }
}
