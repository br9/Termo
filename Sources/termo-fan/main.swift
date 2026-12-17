import Foundation
import SMCKit

// Root helper that switches fans between system and manual control.
// Usage: termo-fan auto | max | set <rpm>

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data((message + "\n").utf8))
  exit(1)
}

guard getuid() == 0 else { fail("must run as root") }
guard let smc = SMC() else { fail("could not open the SMC") }
let fanCount = Int(smc.value("FNum") ?? 0)
guard fanCount > 0 else { fail("no fans found") }
// Older Apple Silicon chips lock fan writes until test mode is set.
let hasTestMode = smc.type(of: "Ftst") != nil

func setManual(_ target: (_ minimum: Double, _ maximum: Double) -> Double) {
  if hasTestMode { smc.write("Ftst", 1) }
  for fan in 0..<fanCount {
    guard let minimum = smc.value("F\(fan)Mn"),
          let maximum = smc.value("F\(fan)Mx") else { fail("could not read the range of fan \(fan)") }
    let rpm = min(max(target(minimum, maximum), minimum), maximum)
    guard smc.write("F\(fan)md", 1), smc.write("F\(fan)Tg", rpm) else {
      fail("could not set fan \(fan)")
    }
  }
}

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "auto":
  for fan in 0..<fanCount where !smc.write("F\(fan)md", 0) {
    fail("could not return fan \(fan) to the system")
  }
  if hasTestMode { smc.write("Ftst", 0) }
case "max":
  setManual { _, maximum in maximum }
case "set":
  guard arguments.count == 2, let rpm = Double(arguments[1]), rpm.isFinite else {
    fail("usage: termo-fan set <rpm>")
  }
  setManual { _, _ in rpm }
default:
  fail("usage: termo-fan auto | max | set <rpm>")
}
