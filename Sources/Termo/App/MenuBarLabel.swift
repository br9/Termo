import SwiftUI

/// Which readings the menu bar shows; stored in user defaults.
enum MenuBarItem: String, CaseIterable, Identifiable {
  case temperature, cpu, fan, power

  var id: String { rawValue }

  var title: String {
    switch self {
    case .temperature: String(localized: "CPU temperature")
    case .cpu: String(localized: "CPU usage")
    case .fan: String(localized: "Fan speed")
    case .power: String(localized: "Power draw")
    }
  }

  var storageKey: String { "menuBar.\(rawValue)" }

  var isOnByDefault: Bool { self != .power }
}

/// The compact readout shown in the menu bar.
struct MenuBarLabel: View {
  let monitor: SystemMonitor
  @AppStorage(MenuBarItem.temperature.storageKey)
  private var showTemperature = MenuBarItem.temperature.isOnByDefault
  @AppStorage(MenuBarItem.cpu.storageKey)
  private var showCPU = MenuBarItem.cpu.isOnByDefault
  @AppStorage(MenuBarItem.fan.storageKey)
  private var showFan = MenuBarItem.fan.isOnByDefault
  @AppStorage(MenuBarItem.power.storageKey)
  private var showPower = MenuBarItem.power.isOnByDefault

  var body: some View {
    HStack(spacing: 4) {
      Image(systemName: Format.thermometerSymbol(monitor.cpuTemperature))
      if !parts.isEmpty { Text(parts.joined(separator: "  ")).monospacedDigit() }
    }
  }

  private var parts: [String] {
    var parts: [String] = []
    if showTemperature { parts.append(Format.degrees(monitor.cpuTemperature)) }
    if showCPU { parts.append(Format.percent(monitor.cpuUsage)) }
    if showFan, let rpm = monitor.fans.map(\.rpm).max() {
      parts.append(Format.rpm(rpm))
    }
    if showPower, let watts = monitor.systemPower {
      parts.append(Format.watts(watts, fractionDigits: 0))
    }
    return parts
  }
}
