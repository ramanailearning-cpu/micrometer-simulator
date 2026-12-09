import AppKit
import MicrometerCore
import SwiftUI

@main
struct MicrometerSimulatorApp: App {
    @State private var viewModel = MicrometerViewModel()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 1040, minHeight: 680)
        }
        .defaultSize(width: 1260, height: 780)
        .commands {
            CommandMenu("Instrument") {
                Button("Outside Micrometer") {
                    viewModel.kind = .outside
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("Inside Micrometer") {
                    viewModel.kind = .inside
                }
                .keyboardShortcut("i", modifiers: .command)

                Button("Depth Micrometer") {
                    viewModel.kind = .depth
                }
                .keyboardShortcut("d", modifiers: .command)

                Button("Vernier Caliper") {
                    viewModel.kind = .vernierCaliper
                }
                .keyboardShortcut("5", modifiers: .command)

                Button("Dial Caliper") {
                    viewModel.kind = .dialCaliper
                }
                .keyboardShortcut("6", modifiers: .command)

                Button("Dial Indicator") {
                    viewModel.kind = .dialIndicator
                }
                .keyboardShortcut("7", modifiers: .command)

                Divider()

                Button("Metric Standard (0.01 mm)") {
                    viewModel.setInstrument(system: .metric, scaleType: .standard)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Metric Vernier (0.001 mm)") {
                    viewModel.setInstrument(system: .metric, scaleType: .vernier)
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("Imperial Standard (0.001\")") {
                    viewModel.setInstrument(system: .imperial, scaleType: .standard)
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Imperial Vernier (0.0001\")") {
                    viewModel.setInstrument(system: .imperial, scaleType: .vernier)
                }
                .keyboardShortcut("4", modifiers: .command)

                Divider()

                Button("Increase 1 Thimble Division") {
                    viewModel.stepByThimbleDivisions(1)
                }
                .keyboardShortcut(.upArrow, modifiers: .option)

                Button("Decrease 1 Thimble Division") {
                    viewModel.stepByThimbleDivisions(-1)
                }
                .keyboardShortcut(.downArrow, modifiers: .option)

                Button("Increase 1 Finest Unit (Vernier)") {
                    viewModel.stepByFinestUnit(1)
                }
                .keyboardShortcut(.upArrow, modifiers: [.option, .shift])

                Button("Decrease 1 Finest Unit (Vernier)") {
                    viewModel.stepByFinestUnit(-1)
                }
                .keyboardShortcut(.downArrow, modifiers: [.option, .shift])

                Button("Increase 1 Revolution") {
                    viewModel.stepByRevolutions(1)
                }
                .keyboardShortcut(.rightArrow, modifiers: .option)

                Button("Decrease 1 Revolution") {
                    viewModel.stepByRevolutions(-1)
                }
                .keyboardShortcut(.leftArrow, modifiers: .option)

                Divider()

                Button(viewModel.isLocked ? "Unlock Spindle" : "Lock Spindle") {
                    viewModel.toggleLock()
                }
                .keyboardShortcut("l", modifiers: .command)

                Button(viewModel.kind == .outside ? "Zero Micrometer" : "Retract to Minimum") {
                    viewModel.zeroMicrometer()
                }
                .keyboardShortcut("0", modifiers: .command)

                Button(viewModel.hideReadout ? "Show Digital Readout" : "Hide Digital Readout") {
                    viewModel.hideReadout.toggle()
                }
                .keyboardShortcut("e", modifiers: .command)
            }
        }
    }
}
