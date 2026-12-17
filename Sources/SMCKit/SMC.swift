import Foundation
import IOKit

/// A connection to the System Management Controller (AppleSMC).
///
/// Reading works for any user. Writing (for example fan targets) requires
/// root. Values are decoded from the key's SMC data type by ``SMCCoding``.
///
/// ```swift
/// let smc = SMC()
/// let fanSpeed = smc?.value("F0Ac")  // RPM of fan 0
/// ```
public final class SMC {
  /// Mirrors the kernel's `SMCKeyData_t`, which is 80 bytes.
  private struct KeyData {
    var key: UInt32 = 0
    var version = (UInt8(0), UInt8(0), UInt8(0), UInt8(0), UInt16(0))
    var limits = (UInt16(0), UInt16(0), UInt32(0), UInt32(0), UInt32(0))
    // The trailing bytes pad keyInfo to the C struct's 12-byte size.
    var keyInfo = (size: UInt32(0), type: UInt32(0), attributes: UInt8(0),
                   UInt8(0), UInt8(0), UInt8(0))
    var result: UInt8 = 0
    var status: UInt8 = 0
    var command: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: (UInt64, UInt64, UInt64, UInt64) = (0, 0, 0, 0)
  }

  private enum Command: UInt8 {
    case read = 5, write = 6, keyAtIndex = 8, keyInfo = 9
  }

  private static let structMethod: UInt32 = 2

  private var connection: io_connect_t = 0
  private var infoCache: [UInt32: (size: UInt32, type: UInt32)] = [:]

  /// Opens the SMC, or returns nil if the service is unavailable.
  public init?() {
    let service = IOServiceGetMatchingService(
      kIOMainPortDefault, IOServiceMatching("AppleSMC"))
    guard service != 0 else { return nil }
    defer { IOObjectRelease(service) }
    guard IOServiceOpen(service, mach_task_self_, 0, &connection)
      == kIOReturnSuccess else { return nil }
  }

  deinit { IOServiceClose(connection) }

  /// Every key the SMC exposes, such as `TC0P` or `F0Ac`.
  public func allKeys() -> [String] {
    guard let count = value("#KEY") else { return [] }
    return (0..<UInt32(count)).compactMap { index in
      var input = KeyData()
      input.command = Command.keyAtIndex.rawValue
      input.data32 = index
      return call(&input).map { SMCCoding.string($0.key) }
    }
  }

  /// The four-character data type of a key, such as `flt `, or nil if the
  /// key does not exist.
  public func type(of key: String) -> String? {
    info(SMCCoding.code(key)).map { SMCCoding.string($0.type) }
  }

  /// The numeric value of a key, or nil if it is missing or its type is not
  /// numeric.
  public func value(_ key: String) -> Double? {
    let code = SMCCoding.code(key)
    guard let info = info(code) else { return nil }
    var input = KeyData()
    input.key = code
    input.keyInfo.size = info.size
    input.command = Command.read.rawValue
    guard let output = call(&input) else { return nil }
    let bytes = withUnsafeBytes(of: output.bytes) {
      Array($0.prefix(Int(info.size)))
    }
    return SMCCoding.decode(bytes, type: SMCCoding.string(info.type))
  }

  /// Writes a numeric value in the key's data type. Requires root.
  ///
  /// - Returns: `false` if the key is missing, its type cannot be encoded,
  ///   or the SMC rejects the write.
  @discardableResult
  public func write(_ key: String, _ value: Double) -> Bool {
    let code = SMCCoding.code(key)
    guard let info = info(code),
          let bytes = SMCCoding.encode(value, type: SMCCoding.string(info.type)),
          bytes.count == Int(info.size) else { return false }
    var input = KeyData()
    input.key = code
    input.keyInfo.size = info.size
    input.command = Command.write.rawValue
    withUnsafeMutableBytes(of: &input.bytes) { buffer in
      buffer.copyBytes(from: bytes)
    }
    return call(&input) != nil
  }

  private func info(_ code: UInt32) -> (size: UInt32, type: UInt32)? {
    if let cached = infoCache[code] { return cached }
    var input = KeyData()
    input.key = code
    input.command = Command.keyInfo.rawValue
    guard let output = call(&input) else { return nil }
    let info = (output.keyInfo.size, output.keyInfo.type)
    infoCache[code] = info
    return info
  }

  private func call(_ input: inout KeyData) -> KeyData? {
    var output = KeyData()
    var size = MemoryLayout<KeyData>.stride
    let status = IOConnectCallStructMethod(
      connection, Self.structMethod, &input, MemoryLayout<KeyData>.stride,
      &output, &size)
    return status == kIOReturnSuccess && output.result == 0 ? output : nil
  }
}

/// Converts between SMC wire formats and Swift values.
///
/// Integer and fixed-point types are big-endian; `flt ` is a little-endian
/// 32-bit float, the format Apple Silicon uses for most sensors.
public enum SMCCoding {
  /// Decodes raw key bytes, or returns nil for unsupported types.
  public static func decode(_ bytes: [UInt8], type: String) -> Double? {
    let bigEndian = bytes.reduce(0) { $0 << 8 | UInt64($1) }
    switch (type, bytes.count) {
    case ("flt ", 4):
      return Double(bytes.withUnsafeBytes { $0.loadUnaligned(as: Float.self) })
    case ("sp78", 2): return Double(Int16(truncatingIfNeeded: bigEndian)) / 256
    case ("fpe2", 2): return Double(bigEndian) / 4
    case ("ui8 ", 1), ("ui16", 2), ("ui32", 4): return Double(bigEndian)
    default: return nil
    }
  }

  /// Encodes a value for writing, clamping integers to the type's range.
  public static func encode(_ value: Double, type: String) -> [UInt8]? {
    switch type {
    case "flt ": withUnsafeBytes(of: Float(value)) { Array($0) }
    case "ui8 ": [UInt8(clamping: Int(value))]
    case "ui16": withUnsafeBytes(of: UInt16(clamping: Int(value)).bigEndian) { Array($0) }
    default: nil
    }
  }

  /// Packs a four-character key into its numeric code.
  public static func code(_ key: String) -> UInt32 {
    key.utf8.reduce(0) { $0 << 8 | UInt32($1) }
  }

  /// Unpacks a numeric code into its four-character key.
  public static func string(_ code: UInt32) -> String {
    String(decoding: [24, 16, 8, 0].map { UInt8(code >> $0 & 0xff) },
           as: UTF8.self)
  }
}
