import ServiceManagement
import SwiftUI

/// The panel shown when the menu bar item is clicked.
struct DashboardView: View {
  let monitor: SystemMonitor
  let fanController: FanController
  let displayManager: DisplayManager
  @State private var tab = DashboardTab.system
  @Environment(\.appearsActive) private var panelIsOpen

  var body: some View {
    VStack(spacing: 10) {
      Header(monitor: monitor)
      Picker("Tab", selection: $tab) {
        ForEach(DashboardTab.allCases) { Text($0.title).tag($0) }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      // Both tabs stay laid out so the panel keeps the taller one's height;
      // the menu bar window does not shrink back when content gets shorter.
      ZStack(alignment: .top) {
        VStack(spacing: 10) { systemContent }
          .tabVisible(tab == .system)
        DisplaysCard(manager: displayManager)
          .tabVisible(tab == .displays)
      }
      Footer(monitor: monitor, fanController: fanController)
    }
    .padding(12)
    .frame(width: 340)
    .fixedSize(horizontal: false, vertical: true)
    // The menu bar window keeps updating after it closes; animating each
    // sample there would redraw it for every frame of the transition.
    .transaction { transaction in
      guard !panelIsOpen else { return }
      transaction.animation = nil
      transaction.disablesAnimations = true
    }
  }

  @ViewBuilder private var systemContent: some View {
    if monitor.smcAvailable {
      CPUCard(monitor: monitor)
      HStack(spacing: 10) {
        GPUTile(monitor: monitor)
        MemoryTile(monitor: monitor)
      }
      if !monitor.fans.isEmpty {
        FansCard(fans: monitor.fans, controller: fanController)
      }
      SensorsCard(readings: monitor.temperatures.filter {
        !$0.kind.isCPU && $0.kind != .gpu
      })
    } else {
      Card { Label("The SMC is unavailable; temperatures cannot be read.",
                   systemImage: "exclamationmark.triangle") }
    }
  }
}

private extension View {
  func tabVisible(_ visible: Bool) -> some View {
    opacity(visible ? 1 : 0)
      .allowsHitTesting(visible)
      .accessibilityHidden(!visible)
  }
}

private enum DashboardTab: CaseIterable, Identifiable {
  case system, displays

  var id: Self { self }

  var title: String {
    switch self {
    case .system: String(localized: "System")
    case .displays: String(localized: "Displays")
    }
  }
}

private struct Header: View {
  let monitor: SystemMonitor

  var body: some View {
    HStack {
      Image(systemName: "thermometer.variable.and.figure")
        .font(.title2)
        .foregroundStyle(.orange.gradient)
      VStack(alignment: .leading, spacing: 0) {
        Text("Termo").font(.headline)
        Text(monitor.chipName).font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      if let watts = monitor.systemPower {
        Label(Format.watts(watts), systemImage: "bolt.fill")
          .font(.callout.weight(.semibold).monospacedDigit())
          .padding(.horizontal, 8).padding(.vertical, 4)
          .background(.yellow.opacity(0.18), in: Capsule())
          .help("Total system power (SMC PSTR)")
      }
    }
  }
}

private struct Footer: View {
  @Bindable var monitor: SystemMonitor
  let fanController: FanController
  @State private var launchError: String?

  var body: some View {
    HStack {
      Menu {
        Section("Show in menu bar") {
          ForEach(MenuBarItem.allCases) { MenuBarToggle(item: $0) }
        }
        Picker("Refresh every", selection: $monitor.interval) {
          ForEach([1.0, 2, 5], id: \.self) { Text("\(Int($0)) sec").tag($0) }
        }
        Toggle("Launch at login", isOn: launchAtLogin)
        if fanController.isHelperInstalled {
          Button("Remove fan helper") {
            Task { await fanController.uninstallHelper() }
          }
        }
      } label: {
        Label("Settings", systemImage: "gearshape")
      }
      .menuStyle(.borderlessButton)
      .fixedSize()
      if let launchError {
        Text(launchError).font(.caption2).foregroundStyle(.red).lineLimit(2)
      }
      Spacer()
      Button("Quit") { NSApplication.shared.terminate(nil) }
        .keyboardShortcut("q")
    }
    .font(.callout)
  }

  private var launchAtLogin: Binding<Bool> {
    Binding {
      SMAppService.mainApp.status == .enabled
    } set: { enabled in
      do {
        try enabled ? SMAppService.mainApp.register()
          : SMAppService.mainApp.unregister()
        launchError = nil
      } catch {
        launchError = error.localizedDescription
      }
    }
  }
}

private struct MenuBarToggle: View {
  let item: MenuBarItem
  @AppStorage private var isOn: Bool

  init(item: MenuBarItem) {
    self.item = item
    _isOn = AppStorage(wrappedValue: item.isOnByDefault, item.storageKey)
  }

  var body: some View { Toggle(item.title, isOn: $isOn) }
}
