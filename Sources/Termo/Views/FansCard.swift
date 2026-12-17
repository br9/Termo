import SwiftUI

/// Fan speeds and the system / manual / maximum mode switch.
struct FansCard: View {
  let fans: [FanReading]
  @Bindable var controller: FanController
  @Environment(\.appearsActive) private var panelIsOpen

  var body: some View {
    Card {
      HStack {
        CardTitle("Fans", symbol: "fanblades")
        Spacer()
        // Always laid out so the panel keeps its height; the menu bar window
        // grows with its content but does not shrink back.
        ProgressView()
          .controlSize(.mini)
          .opacity(controller.isBusy ? 1 : 0)
      }
      FanControls(fans: fans, controller: controller)
      ForEach(fans) { fan in
        HStack {
          Image(systemName: "fan")
            // The menu bar window stays alive when closed; a running symbol
            // effect would keep redrawing it at full frame rate.
            .symbolEffect(.rotate, isActive: fan.rpm > 0 && panelIsOpen)
            .foregroundStyle(.secondary)
          Text("Fan \(fan.id + 1)")
            .frame(width: 44, alignment: .leading)
          Bar(fraction: fan.fraction, color: .cyan)
          FanSpeedText(fan: fan)
        }
        .font(.callout)
        .help("Min \(Format.rpm(fan.minimum)) · Max \(Format.rpm(fan.maximum))")
      }
    }
  }
}

struct FanControls: View {
  let fans: [FanReading]
  @Bindable var controller: FanController

  var body: some View {
    if controller.isHelperInstalled {
      Picker("Fan mode", selection: modeBinding) {
        ForEach(FanController.Mode.allCases) { Text($0.title).tag($0) }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .disabled(controller.isBusy)
      if let range {
        // Shown in every mode, enabled only in manual, to keep the height fixed.
        HStack {
          Slider(value: $controller.manualRPM, in: range, step: 100) { editing in
            if !editing { Task { await controller.applyManualRPM() } }
          }
          Text(Format.rpm(controller.manualRPM))
            .font(.callout.monospacedDigit())
            .frame(width: 72, alignment: .trailing)
        }
        .disabled(controller.mode != .manual || controller.isBusy)
        .opacity(controller.mode == .manual ? 1 : 0.45)
      }
    } else {
      Button {
        Task { await controller.installHelper() }
      } label: {
        Label("Enable fan control", systemImage: "lock.open")
      }
      .disabled(controller.isBusy)
      Text("Changing fan speed asks for an administrator password once.")
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
    if let error = controller.errorMessage {
      Text(error).font(.caption2).foregroundStyle(.red)
    }
  }

  private var modeBinding: Binding<FanController.Mode> {
    Binding { controller.mode } set: { mode in
      Task { await controller.select(mode) }
    }
  }

  /// Speeds every fan can reach.
  private var range: ClosedRange<Double>? {
    guard let low = fans.map(\.minimum).max(),
          let high = fans.map(\.maximum).min(), low < high else { return nil }
    return low...high
  }
}

/// Current speed, "Stopped" when off, and the target while speed is changing.
struct FanSpeedText: View {
  let fan: FanReading

  var body: some View {
    VStack(alignment: .trailing, spacing: 0) {
      Text(fan.isStopped ? String(localized: "Stopped") : Format.rpm(fan.rpm))
        .foregroundStyle(fan.isStopped ? .secondary : .primary)
      if fan.isChangingSpeed, let target = fan.target {
        Text("→ \(Format.rpm(target))")
          .font(.caption2)
          .foregroundStyle(.cyan)
      }
    }
    .monospacedDigit()
    .frame(width: 84, alignment: .trailing)
  }
}
