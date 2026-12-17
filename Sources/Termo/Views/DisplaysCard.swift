import SwiftUI

/// Attached displays, each with a switch that connects or disconnects it.
struct DisplaysCard: View {
  let manager: DisplayManager

  var body: some View {
    Card {
      CardTitle("Displays", symbol: "display.2")
      ForEach(manager.displays) { display in
        DisplayRow(display: display, manager: manager)
      }
      if let error = manager.errorMessage {
        Text(error).font(.caption2).foregroundStyle(.red)
      }
    }
    .onAppear { manager.refresh() }
  }
}

private struct DisplayRow: View {
  let display: DisplayInfo
  let manager: DisplayManager

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: display.isBuiltin ? "laptopcomputer" : "display")
        .font(.title3)
        .foregroundStyle(display.isEnabled ? AnyShapeStyle(.blue.gradient)
                                           : AnyShapeStyle(.tertiary))
        .frame(width: 28)
      VStack(alignment: .leading, spacing: 1) {
        Text(display.name).fontWeight(.medium).lineLimit(1)
        Text(details).font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      Toggle("", isOn: isOn)
        .toggleStyle(.switch)
        .labelsHidden()
        .disabled(isLastEnabled)
        .help(isLastEnabled ? String(localized: "The last active display cannot be turned off.") : "")
    }
    .font(.callout)
  }

  private var isLastEnabled: Bool {
    display.isEnabled && manager.enabledCount <= 1
  }

  private var details: String {
    guard display.isEnabled else { return String(localized: "Off") }
    var parts: [String] = []
    if let size = display.pixelSize {
      parts.append("\(Int(size.width))×\(Int(size.height))")
    }
    if let hertz = display.refreshRate { parts.append("\(Int(hertz.rounded())) Hz") }
    if display.isMain { parts.append(String(localized: "Main display")) }
    return parts.joined(separator: " · ")
  }

  private var isOn: Binding<Bool> {
    Binding { display.isEnabled } set: { manager.setEnabled($0, for: display) }
  }
}
