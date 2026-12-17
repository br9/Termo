import AppKit
import CoreGraphics
import Observation

/// Private CoreGraphics call that connects or disconnects a display; the same
/// mechanism BetterDisplay uses.
@_silgen_name("CGSConfigureDisplayEnabled")
private func CGSConfigureDisplayEnabled(
  _ config: CGDisplayConfigRef, _ display: CGDirectDisplayID, _ enabled: Bool
) -> CGError

struct DisplayInfo: Identifiable, Equatable {
  let id: CGDirectDisplayID
  let name: String
  let isBuiltin: Bool
  let isMain: Bool
  let isEnabled: Bool
  let pixelSize: CGSize?
  let refreshRate: Double?

  static var builtinName: String { String(localized: "Built-in Display") }
}

/// Lists attached displays and turns them on or off.
@MainActor @Observable
final class DisplayManager {
  private(set) var displays: [DisplayInfo] = []
  private(set) var errorMessage: String?

  /// Disconnected displays leave the online list, so they are remembered,
  /// across launches too, to be shown and turned back on. The built-in display
  /// is always kept, since other apps (BetterDisplay) may disconnect it.
  @ObservationIgnored private var remembered: [CGDirectDisplayID: RememberedDisplay]
  private static let rememberedKey = "displays.remembered"
  @ObservationIgnored private var observers: [NSObjectProtocol] = []
  @ObservationIgnored private var isRestoring = false
  @ObservationIgnored private var restoreAttempts = 0
  private static let maxRestoreAttempts = 10

  init() {
    remembered = Self.loadRemembered()
    refresh()
    // AppKit may not report the last display going away, so CoreGraphics'
    // own reconfiguration callback is watched as well.
    CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
      guard !flags.contains(.beginConfigurationFlag) else { return }
      DispatchQueue.main.async {
        NotificationCenter.default.post(name: .displaysReconfigured, object: nil)
      }
    }, nil)
    let names = [NSApplication.didChangeScreenParametersNotification,
                 .displaysReconfigured]
    observers = names.map { name in
      NotificationCenter.default.addObserver(
        forName: name, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.refresh() }
      }
    }
  }

  var enabledCount: Int { displays.count { $0.isEnabled } }

  func refresh() {
    let online = Self.onlineDisplayIDs().map(info)
    let onlineIDs = Set(online.map(\.id))
    for display in online {
      remembered[display.id] = display.isBuiltin ? RememberedDisplay(display) : nil
    }
    saveRemembered()
    let offline = remembered.values
      .filter { !onlineIDs.contains($0.id) }
      .sorted { $0.id < $1.id }
      .map(\.offlineInfo)
    displays = online + offline
    restoreBuiltinIfNoneEnabled()
  }

  /// Unplugging the last external display while the built-in one is
  /// disconnected leaves the Mac with a black screen; macOS does not bring the
  /// built-in display back by itself, not even when the lid is reopened.
  /// Retries each second for a while, since macOS can refuse the change
  /// while it is still reconfiguring after the display was unplugged.
  private func restoreBuiltinIfNoneEnabled() {
    guard !displays.contains(where: \.isEnabled) else {
      restoreAttempts = 0
      return
    }
    guard !isRestoring, restoreAttempts < Self.maxRestoreAttempts,
          let builtin = displays.first(where: \.isBuiltin) else { return }
    isRestoring = true
    defer { isRestoring = false }
    restoreAttempts += 1
    if !setEnabled(true, for: builtin) {
      Task { [weak self] in
        try? await Task.sleep(for: .seconds(1))
        self?.refresh()
      }
    }
  }

  @discardableResult
  func setEnabled(_ enabled: Bool, for display: DisplayInfo) -> Bool {
    guard enabled || enabledCount > 1 else { return false }
    let result = Self.configure(display.id, enabled: enabled)
    guard result == .success else {
      let failure = enabled
        ? String(localized: "\(display.name) could not be turned on.")
        : String(localized: "\(display.name) could not be turned off.")
      let hint = String(localized: "If a full-screen game is open, quit it and try again.")
      errorMessage = "\(failure) \(hint) (CGError \(result.rawValue))"
      return false
    }
    errorMessage = nil
    if !enabled { remembered[display.id] = RememberedDisplay(display) }
    refresh()
    return true
  }

  private func info(_ id: CGDirectDisplayID) -> DisplayInfo {
    let mode = CGDisplayCopyDisplayMode(id)
    return DisplayInfo(
      id: id,
      name: CGDisplayIsBuiltin(id) != 0 ? DisplayInfo.builtinName
        : Self.screenName(id) ?? remembered[id]?.name ?? String(localized: "Display \(String(id))"),
      isBuiltin: CGDisplayIsBuiltin(id) != 0,
      isMain: CGDisplayIsMain(id) != 0,
      isEnabled: CGDisplayIsActive(id) != 0,
      pixelSize: mode.map { CGSize(width: $0.pixelWidth, height: $0.pixelHeight) },
      refreshRate: mode.map(\.refreshRate).flatMap { $0 > 0 ? $0 : nil }
    )
  }

  private static func onlineDisplayIDs() -> [CGDirectDisplayID] {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16)
    var count: UInt32 = 0
    guard CGGetOnlineDisplayList(16, &ids, &count) == .success else { return [] }
    return Array(ids.prefix(Int(count)))
  }

  private static func screenName(_ id: CGDirectDisplayID) -> String? {
    let key = NSDeviceDescriptionKey("NSScreenNumber")
    return NSScreen.screens.first {
      ($0.deviceDescription[key] as? NSNumber)?.uint32Value == id
    }?.localizedName
  }

  private static func configure(
    _ id: CGDirectDisplayID, enabled: Bool
  ) -> CGError {
    var config: CGDisplayConfigRef?
    let begun = CGBeginDisplayConfiguration(&config)
    guard begun == .success, let config else { return begun }
    let set = CGSConfigureDisplayEnabled(config, id, enabled)
    guard set == .success else {
      CGCancelDisplayConfiguration(config)
      return set
    }
    return CGCompleteDisplayConfiguration(config, .forSession)
  }
}

extension DisplayManager {
  private static func loadRemembered() -> [CGDirectDisplayID: RememberedDisplay] {
    guard let data = UserDefaults.standard.data(forKey: rememberedKey),
          let list = try? JSONDecoder().decode([RememberedDisplay].self, from: data)
    else { return [:] }
    return Dictionary(list.map { ($0.id, $0) }) { first, _ in first }
  }

  private func saveRemembered() {
    let data = try? JSONEncoder().encode(Array(remembered.values))
    UserDefaults.standard.set(data, forKey: Self.rememberedKey)
  }
}

private extension Notification.Name {
  static let displaysReconfigured = Notification.Name("termo.displaysReconfigured")
}

private struct RememberedDisplay: Codable {
  let id: CGDirectDisplayID
  let name: String
  let isBuiltin: Bool

  init(_ display: DisplayInfo) {
    id = display.id
    name = display.name
    isBuiltin = display.isBuiltin
  }

  var offlineInfo: DisplayInfo {
    DisplayInfo(id: id, name: isBuiltin ? DisplayInfo.builtinName : name,
                isBuiltin: isBuiltin, isMain: false, isEnabled: false, pixelSize: nil, refreshRate: nil)
  }
}
