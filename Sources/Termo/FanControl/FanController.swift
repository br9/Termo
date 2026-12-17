import AppKit
import Observation

/// Switches fans between system control, a fixed speed and maximum speed.
///
/// Writes go through the root helper `termo-fan`, run with `sudo -n` under a
/// sudoers rule that allows only that binary. Fans return to system control
/// when the app launches and when it quits.
@MainActor @Observable
final class FanController {
  enum Mode: String, CaseIterable, Identifiable {
    case system, manual, maximum

    var id: String { rawValue }

    var title: String {
      switch self {
      case .system: String(localized: "System")
      case .manual: String(localized: "Manual")
      case .maximum: String(localized: "Max")
      }
    }
  }

  static let helperPath = "/Library/PrivilegedHelperTools/local.termo.fan"
  private static let sudoersPath = "/etc/sudoers.d/termo"
  private static let rpmKey = "fan.manualRPM"

  private(set) var mode: Mode = .system
  private(set) var isHelperInstalled = false
  private(set) var isBusy = false
  private(set) var errorMessage: String?

  /// Target speed for manual mode; persisted across launches.
  var manualRPM: Double {
    didSet { UserDefaults.standard.set(manualRPM, forKey: Self.rpmKey) }
  }

  init() {
    let saved = UserDefaults.standard.double(forKey: Self.rpmKey)
    manualRPM = saved > 0 ? saved : 4000
    isHelperInstalled = Self.helperAllowed()
    if isHelperInstalled { _ = Self.runHelperAndWait(["auto"]) }
    NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        if self?.mode != .system { _ = Self.runHelperAndWait(["auto"]) }
      }
    }
  }

  func select(_ newMode: Mode) async {
    let arguments = switch newMode {
    case .system: ["auto"]
    case .manual: ["set", String(Int(manualRPM.rounded()))]
    case .maximum: ["max"]
    }
    if await perform(Self.sudoHelper(arguments)) { mode = newMode }
  }

  /// Re-sends the manual target after the slider is released.
  func applyManualRPM() async {
    guard mode == .manual else { return }
    await select(.manual)
  }

  /// Installs the helper and sudoers rule; macOS asks for an admin password.
  func installHelper() async {
    guard let source = Bundle.main.path(forResource: "termo-fan", ofType: nil) else {
      errorMessage = String(localized: "The helper is missing from the app bundle.")
      return
    }
    let rule = "\(NSUserName()) ALL=(root) NOPASSWD: \(Self.helperPath)"
    let script = """
      set -e
      mkdir -p /Library/PrivilegedHelperTools
      install -o root -g wheel -m 755 \(Self.quoted(source)) \(Self.helperPath)
      tmp=$(mktemp)
      echo \(Self.quoted(rule)) > "$tmp"
      visudo -cf "$tmp" >/dev/null
      install -o root -g wheel -m 440 "$tmp" \(Self.sudoersPath)
      rm -f "$tmp"
      """
    if await perform(Self.administrator(script)) {
      isHelperInstalled = Self.helperAllowed()
    }
  }

  /// Returns fans to the system and removes the helper and sudoers rule.
  func uninstallHelper() async {
    let script = """
      \(Self.helperPath) auto || true
      rm -f \(Self.sudoersPath) \(Self.helperPath)
      """
    if await perform(Self.administrator(script)) {
      mode = .system
      isHelperInstalled = Self.helperAllowed()
    }
  }

  private func perform(_ command: Command) async -> Bool {
    isBusy = true
    defer { isBusy = false }
    errorMessage = await Task.detached { Self.run(command) }.value
    return errorMessage == nil
  }

  private typealias Command = (executable: String, arguments: [String])

  private static func sudoHelper(_ arguments: [String]) -> Command {
    ("/usr/bin/sudo", ["-n", helperPath] + arguments)
  }

  private static func administrator(_ script: String) -> Command {
    let escaped = script
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "\"", with: "\\\"")
    let prompt = String(localized: "Termo needs administrator permission for fan control.")
    return ("/usr/bin/osascript", [
      "-e",
      "do shell script \"\(escaped)\" with prompt \"\(prompt)\" with administrator privileges",
    ])
  }

  private static func helperAllowed() -> Bool {
    run(("/usr/bin/sudo", ["-n", "-l", helperPath])) == nil
  }

  private static func runHelperAndWait(_ arguments: [String]) -> String? {
    run(sudoHelper(arguments))
  }

  /// Runs a command to completion; returns an error message, or nil on success.
  nonisolated private static func run(_ command: Command) -> String? {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: command.executable)
    process.arguments = command.arguments
    let errorPipe = Pipe()
    process.standardError = errorPipe
    process.standardOutput = FileHandle.nullDevice
    do {
      try process.run()
    } catch {
      return error.localizedDescription
    }
    process.waitUntilExit()
    guard process.terminationStatus != 0 else { return nil }
    let output = String(
      decoding: errorPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    if output.contains("-128") { return String(localized: "Canceled.") }
    let message = output.trimmingCharacters(in: .whitespacesAndNewlines)
    return message.isEmpty ? String(localized: "The command failed.") : message
  }

  private static func quoted(_ text: String) -> String {
    "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }
}
