import SwiftUI

struct GPUTile: View {
  let monitor: SystemMonitor

  var body: some View {
    let reading = monitor.reading(.gpu)
    Card {
      CardTitle("GPU", symbol: "cube.transparent")
      BigValue(Format.degrees(reading?.average),
               color: Format.temperatureColor(reading?.maximum))
      if let usage = monitor.gpuUsage {
        LoadBar(fraction: usage, caption: String(localized: "Usage \(Format.percent(usage))"))
      }
    }
  }
}

struct MemoryTile: View {
  let monitor: SystemMonitor

  var body: some View {
    let fraction = (monitor.memoryUsed ?? 0) / SystemStats.memoryTotal
    Card {
      CardTitle("Memory", symbol: "memorychip")
      BigValue(Format.percent(fraction), color: Format.loadColor(fraction))
      LoadBar(fraction: fraction, caption: caption)
    }
  }

  private var caption: String {
    let used = Format.gigabytes(monitor.memoryUsed ?? 0)
    return "\(used) / \(Format.gigabytes(SystemStats.memoryTotal))"
  }
}

struct SensorsCard: View {
  let readings: [TemperatureReading]

  var body: some View {
    Card {
      CardTitle("Sensors", symbol: "sensor")
      ForEach(readings) { reading in
        HStack {
          Image(systemName: reading.symbol)
            .foregroundStyle(.secondary)
            .frame(width: 20)
          Text(reading.name)
          Spacer()
          Text(Format.degrees(reading.average))
            .monospacedDigit()
            .fontWeight(.semibold)
            .foregroundStyle(Format.temperatureColor(reading.maximum))
        }
        .font(.callout)
      }
    }
  }
}
