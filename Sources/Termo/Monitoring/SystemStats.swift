import Foundation
import IOKit

/// Per-core CPU load computed from tick deltas between two samples.
struct CPULoad {
  private var previous: [[UInt32]] = []

  /// Busy fraction (0...1) of each core since the last call.
  mutating func sample() -> [Double] {
    let current = Self.ticks()
    defer { previous = current }
    guard previous.count == current.count else {
      return Array(repeating: 0, count: current.count)
    }
    return zip(previous, current).map { old, new in
      let delta = (0..<4).map { Double(new[$0] &- old[$0]) }
      let total = delta.reduce(0, +)
      return total > 0 ? (total - delta[Int(CPU_STATE_IDLE)]) / total : 0
    }
  }

  private static func ticks() -> [[UInt32]] {
    var cpuCount: natural_t = 0
    var info: processor_info_array_t?
    var infoCount: mach_msg_type_number_t = 0
    guard host_processor_info(
      mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount)
      == KERN_SUCCESS, let info else { return [] }
    defer {
      vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                    vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.size))
    }
    let states = Int(CPU_STATE_MAX)
    return (0..<Int(cpuCount)).map { core in
      (0..<states).map { UInt32(bitPattern: info[core * states + $0]) }
    }
  }
}

/// A group of cores with the same performance level.
struct CoreCluster: Identifiable {
  let id: Int
  let name: String
  let cores: Range<Int>

  /// Clusters in core-index order.
  ///
  /// The kernel numbers the slowest performance level first, so level 0
  /// (the fastest) holds the highest core indices.
  static func current() -> [CoreCluster] {
    let levels = Sysctl.int("hw.nperflevels") ?? 1
    var start = 0
    return (0..<levels).reversed().map { level in
      let count = Sysctl.int("hw.perflevel\(level).logicalcpu") ?? 0
      defer { start += count }
      let name = Sysctl.string("hw.perflevel\(level).name") ?? "CPU"
      return CoreCluster(id: level, name: name, cores: start..<start + count)
    }
  }
}

/// Point-in-time system readings that need no state between samples.
enum SystemStats {
  /// Memory in use the way Activity Monitor counts it: app, wired and
  /// compressed pages.
  static func memoryUsed() -> Double? {
    var stats = vm_statistics64()
    var count = mach_msg_type_number_t(
      MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
    let status = withUnsafeMutablePointer(to: &stats) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
      }
    }
    guard status == KERN_SUCCESS else { return nil }
    let pages = UInt64(stats.internal_page_count) - UInt64(stats.purgeable_count)
      + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
    return Double(pages) * Double(getpagesize())
  }

  /// Installed memory in bytes.
  static let memoryTotal = Double(ProcessInfo.processInfo.physicalMemory)

  /// GPU busy fraction (0...1) reported by the graphics driver.
  static func gpuUsage() -> Double? {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(
      kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator)
      == kIOReturnSuccess else { return nil }
    defer { IOObjectRelease(iterator) }
    var result: Double?
    while case let service = IOIteratorNext(iterator), service != 0 {
      defer { IOObjectRelease(service) }
      let property = IORegistryEntryCreateCFProperty(
        service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)
      let stats = property?.takeRetainedValue() as? [String: Any]
      if let percent = stats?["Device Utilization %"] as? Int {
        result = max(result ?? 0, Double(percent) / 100)
      }
    }
    return result
  }
}

/// Typed wrappers around `sysctlbyname`.
enum Sysctl {
  static func int(_ name: String) -> Int? {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
  }

  static func string(_ name: String) -> String? {
    var size = 0
    guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
    var buffer = [CChar](repeating: 0, count: size)
    guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
    let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
    return String(decoding: bytes, as: UTF8.self)
  }
}
