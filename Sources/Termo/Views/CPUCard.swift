import SwiftUI

/// CPU temperature gauge, history charts and per-core load.
struct CPUCard: View {
  let monitor: SystemMonitor

  var body: some View {
    Card {
      HStack(spacing: 14) {
        TemperatureRing(celsius: monitor.cpuTemperature)
        VStack(alignment: .leading, spacing: 6) {
          CardTitle("CPU", symbol: "cpu")
          Metric(label: "Usage", value: Format.percent(monitor.cpuUsage),
                 color: Format.loadColor(monitor.cpuUsage))
          Metric(label: "Average",
                 value: Format.degrees(monitor.cpuAverageTemperature),
                 color: Format.temperatureColor(monitor.cpuAverageTemperature))
        }
        Spacer(minLength: 0)
      }
      Sparkline(values: monitor.temperatureHistory, range: 30...110,
                color: Format.temperatureColor(monitor.cpuTemperature),
                label: "Temperature")
      Sparkline(values: monitor.usageHistory, range: 0...1,
                color: .teal, label: "Usage")
      ForEach(monitor.clusters) { cluster in
        ClusterRow(cluster: cluster, usages: monitor.coreUsages,
                   reading: monitor.reading(.cpuCluster(level: cluster.id)))
      }
    }
  }
}

/// Load bars and temperatures for one core cluster.
struct ClusterRow: View {
  let cluster: CoreCluster
  let usages: [Double]
  let reading: TemperatureReading?

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Text("\(cluster.name) · \(cluster.cores.count) cores")
          .font(.caption.weight(.medium))
        Spacer()
        if let reading {
          Text("avg \(Format.degrees(reading.average))  max \(Format.degrees(reading.maximum))")
            .font(.caption.monospacedDigit())
            .foregroundStyle(Format.temperatureColor(reading.maximum))
        }
      }
      HStack(alignment: .bottom, spacing: 3) {
        ForEach(cluster.cores, id: \.self) { core in
          CoreBar(usage: core < usages.count ? usages[core] : 0)
        }
      }
      .frame(height: 26)
    }
  }
}

struct CoreBar: View {
  let usage: Double

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .bottom) {
        RoundedRectangle(cornerRadius: 2).fill(.quaternary)
        RoundedRectangle(cornerRadius: 2)
          .fill(Format.loadColor(usage).gradient)
          .frame(height: max(2, proxy.size.height * usage))
      }
    }
    .help(Format.percent(usage))
    .animation(.easeOut(duration: 0.4), value: usage)
  }
}
