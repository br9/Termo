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
      ForEach(parts, id: \.widest) { part in
        // Sized to the widest value it can show: a status item that changes width
        // makes macOS reshuffle the menu bar and hide icons behind its overflow arrow.
        ZStack(alignment: .trailing) {
          Text(part.widest).hidden()
          Text(part.text)
        }
        .monospacedDigit()
        .padding(.leading, 4)
      }
    }
  }

  private var parts: [(text: String, widest: String)] {
    var parts: [(text: String, widest: String)] = []
    if showTemperature {
      parts.append((Format.degrees(monitor.cpuTemperature), Format.degrees(100)))
    }
    if showCPU { parts.append((Format.percent(monitor.cpuUsage), Format.percent(1))) }
    if showFan, let rpm = monitor.fans.map(\.rpm).max() {
      parts.append((Format.rpm(rpm), Format.rpm(8888)))
    }
    if showPower, let watts = monitor.systemPower {
      parts.append((Format.watts(watts, fractionDigits: 0),
                    Format.watts(888, fractionDigits: 0)))
    }
    return parts
  }
}
