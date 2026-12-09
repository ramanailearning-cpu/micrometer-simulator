import MicrometerCore
import SwiftUI

struct ContentView: View {
    @Bindable var viewModel: MicrometerViewModel

    var body: some View {
        HSplitView {
            mainWorkspace
                .frame(minWidth: 680, maxWidth: .infinity, maxHeight: .infinity)

            InspectorSidebarView(viewModel: viewModel)
                .frame(minWidth: 315, idealWidth: 345, maxWidth: 390, maxHeight: .infinity)
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Picker("Tool", selection: $viewModel.kind) {
                    ForEach(MicrometerType.allCases) { kind in
                        Text(kind.shortTabName).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 455)
                .help("Switch tool: Outside (⌘O), Inside (⌘I), Depth (⌘D), Vernier Caliper (⌘5), Dial Caliper (⌘6), Dial Indicator (⌘7)")

                Picker("System", selection: $viewModel.system) {
                    ForEach(MeasurementSystem.allCases) { sys in
                        Text(sys.shortName).tag(sys)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
                .help("Switch between Metric (mm) and Imperial (in)")

                if viewModel.kind.isMicrometer {
                    Picker("Scale", selection: $viewModel.scaleType) {
                        ForEach(ScaleType.allCases) { scale in
                            Text(scale.displayName).tag(scale)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 145)
                    .help("Switch between Standard and Vernier high-resolution scale")
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    viewModel.toggleLock()
                } label: {
                    Label(viewModel.isLocked ? "Unlock" : "Lock", systemImage: viewModel.isLocked ? "lock.fill" : "lock.open")
                }
                .tint(viewModel.isLocked ? .red : nil)
                .help("Toggle spindle lock nut (⌘L)")

                Button {
                    viewModel.showLoupe.toggle()
                } label: {
                    Label("Loupe", systemImage: viewModel.showLoupe ? "magnifyingglass.circle.fill" : "magnifyingglass.circle")
                }
                .help("Show or hide 3.5× optical reading loupe")

                Button {
                    viewModel.hideReadout.toggle()
                } label: {
                    Label(viewModel.hideReadout ? "Show Readout" : "Hide Readout", systemImage: viewModel.hideReadout ? "eye.slash.fill" : "eye")
                }
                .help("Hide or reveal digital readout for self-practice (⌘E)")

                Button {
                    viewModel.togglePracticeMode()
                } label: {
                    Label("Practice", systemImage: viewModel.isPracticeActive ? "graduationcap.fill" : "graduationcap")
                }
                .tint(viewModel.isPracticeActive ? .blue : nil)
                .help("Toggle interactive reading & dialing quiz")

                Button {
                    viewModel.soundEnabled.toggle()
                } label: {
                    Label("Sound", systemImage: viewModel.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash")
                }
                .help("Toggle mechanical ratchet & tick sound feedback")
            }
        }
        .navigationTitle(viewModel.spec.instrumentTitle)
    }

    // MARK: - Main Workspace (Micrometer + Optical Loupe + Controls)

    private var mainWorkspace: some View {
        VStack(spacing: 12) {
            instrumentCard

            if viewModel.showLoupe {
                OpticalLoupeView(viewModel: viewModel)
                    .frame(height: 215)
            }

            controlsBar
        }
        .padding(14)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var instrumentCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(viewModel.spec.instrumentTitle)
                    .font(.system(size: 13, weight: .semibold))

                if viewModel.isLocked {
                    Label("LOCKED", systemImage: "lock.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.red.opacity(0.88), in: Capsule())
                } else if viewModel.isClampedOnWorkpiece {
                    let contactTitle: String = {
                        switch viewModel.kind {
                        case .outside: return "RATCHET CONTACT"
                        case .inside: return "BORE WALL CONTACT"
                        case .depth: return "BOTTOM CONTACT"
                        case .vernierCaliper, .dialCaliper: return "JAW CONTACT"
                        case .dialIndicator: return "TIP CONTACT"
                        }
                    }()
                    Label(contactTitle, systemImage: "dot.radiowaves.left.and.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.90), in: Capsule())
                }

                Spacer()

                if viewModel.kind.usesRods {
                    Picker("Rod", selection: $viewModel.extensionRod) {
                        ForEach(ExtensionRod.options(for: viewModel.kind)) { rod in
                            Text(rod.rodName(for: viewModel.system, kind: viewModel.kind)).tag(rod)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 200)
                    .help(viewModel.kind == .inside ? "Select interchangeable extension rod" : "Select interchangeable depth rod")
                } else {
                    Text(viewModel.kind.isCaliper
                         ? "Drag slider horizontally or scroll • Hold ⇧ for fine step • Click lock screw"
                         : (viewModel.kind == .dialIndicator
                            ? "Drag plunger up/down or scroll • Hold ⇧ for fine step • Click bezel lock"
                            : "Drag or scroll thimble • Hold ⇧ for micro-step • Click lock nut"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.8))

            Divider()

            MicrometerCanvasView(viewModel: viewModel)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    LinearGradient(
                        colors: [
                            Color(nsColor: .textBackgroundColor).opacity(0.55),
                            Color(nsColor: .controlBackgroundColor).opacity(0.35)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
        )
    }

    private var controlsBar: some View {
        let spec = viewModel.spec
        let isCal = spec.kind.isCaliper
        let isInd = spec.kind == .dialIndicator
        let coarseTitle: String = (isCal || isInd)
            ? (spec.system == .metric ? (isInd ? "1 Rev (1.00 mm)" : "Beam (1.0 mm)") : (isInd ? "1 Rev (0.100\")" : "Beam (0.100\")"))
            : (spec.system == .metric ? "1 Rev (0.5 mm)" : "1 Rev (0.025\")")
        let medTitle: String = (isCal || isInd)
            ? (spec.system == .metric ? "Step (0.10 mm)" : (spec.kind == .vernierCaliper ? "Step (0.005\")" : "Step (0.010\")"))
            : (spec.system == .metric ? "Thimble (0.01 mm)" : "Thimble (0.001\")")
        let fineTitle: String = (isCal || isInd)
            ? "Fine (\(spec.resolutionBadge))"
            : (spec.system == .metric ? "Vernier (0.001 mm)" : "Vernier (0.0001\")")
        let showFineGroup = isCal || isInd || spec.scaleType == .vernier
        let minSliderLabel = spec.formatTotal(totalRawUnits: spec.minTotalRawUnits)
        let maxSliderLabel = spec.formatTotal(totalRawUnits: spec.maxTotalRawUnits)

        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(minSliderLabel)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)

                Slider(
                    value: Binding(
                        get: { Double(viewModel.rawUnits) },
                        set: { viewModel.setRawUnits(Int($0.rounded()), respectLock: true, playSound: false) }
                    ),
                    in: 0...Double(spec.maxRawUnits)
                )
                .disabled(viewModel.isLocked)

                Text(maxSliderLabel)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                stepGroup(title: coarseTitle) {
                    viewModel.stepByRevolutions(-1)
                } onPlus: {
                    viewModel.stepByRevolutions(1)
                }

                stepGroup(title: medTitle) {
                    viewModel.stepByThimbleDivisions(-1)
                } onPlus: {
                    viewModel.stepByThimbleDivisions(1)
                }

                if showFineGroup {
                    stepGroup(title: fineTitle, accent: .orange) {
                        viewModel.stepByFinestUnit(-1)
                    } onPlus: {
                        viewModel.stepByFinestUnit(1)
                    }
                }

                Spacer(minLength: 4)

                if !(viewModel.isPracticeActive && viewModel.practiceKind == .readScale) {
                    HStack(spacing: 4) {
                        TextField("Jump to…", text: $viewModel.directInputText)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(width: 84)
                            .onSubmit {
                                viewModel.applyDirectInput()
                            }
                        Button("Set") {
                            viewModel.applyDirectInput()
                        }
                        .controlSize(.small)
                        .disabled(viewModel.directInputText.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isLocked)
                    }
                }

                Button(viewModel.kind == .depth ? "Flush" : (viewModel.kind == .inside ? "Min" : "Zero")) {
                    viewModel.zeroMicrometer()
                }
                .controlSize(.small)
                .disabled(viewModel.isLocked)
                .help("Reset measurement to minimum (⌘0)")
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private func stepGroup(
        title: String,
        accent: Color = .primary,
        onMinus: @escaping () -> Void,
        onPlus: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(accent == .primary ? .secondary : accent)
            HStack(spacing: 2) {
                Button(action: onMinus) {
                    Image(systemName: "minus")
                        .frame(width: 24, height: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.isLocked)

                Button(action: onPlus) {
                    Image(systemName: "plus")
                        .frame(width: 24, height: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.isLocked)
            }
        }
    }
}
