import OSLog
import ServiceManagement
import SwiftUI

/// Menu bar app showing temperatures, load and fan speeds, with fan control.
@main
struct TermoApp: App {
  @State private var monitor = SystemMonitor()
  @State private var fanController = FanController()
  @State private var displayManager = DisplayManager()

  init() { Self.enableLaunchAtLoginOnFirstRun() }

  var body: some Scene {
    MenuBarExtra {
      DashboardView(monitor: monitor, fanController: fanController,
                    displayManager: displayManager)
    } label: {
      MenuBarLabel(monitor: monitor)
    }
    .menuBarExtraStyle(.window)
  }
}

extension TermoApp {
  private static let loginItemKey = "loginItem.configured"
  private static let logger = Logger(subsystem: "local.termo", category: "app")

  /// Turns on launch at login once; a later choice in settings is kept.
  static func enableLaunchAtLoginOnFirstRun() {
    guard !UserDefaults.standard.bool(forKey: loginItemKey) else { return }
    do {
      try SMAppService.mainApp.register()
      UserDefaults.standard.set(true, forKey: loginItemKey)
    } catch {
      logger.error("Could not register login item: \(error.localizedDescription)")
    }
  }
}
