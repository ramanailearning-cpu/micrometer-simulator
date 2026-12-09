import MicrometerCore
import SwiftUI

struct InspectorSidebarView: View {
    @Bindable var viewModel: MicrometerViewModel
    @FocusState private var isQuizFieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if viewModel.isPracticeActive {
                    practiceCard
                }

                readoutCard
                breakdownCard

                if viewModel.kind.usesRods {
                    extensionRodCard
                }

                if !viewModel.isPracticeActive {
                    workpieceCard
                }

                howToReadCard
            }
            .padding(14)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Digital Readout Card

    private var readoutCard: some View {
        let breakdown = viewModel.breakdown
        let hidden = viewModel.effectiveReadoutHidden

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                let heading: String = {
                    switch viewModel.kind {
                    case .outside: return "OUTSIDE MEASUREMENT"
                    case .inside: return "INSIDE BORE DIAMETER"
                    case .depth: return "DEPTH MEASUREMENT"
                    case .vernierCaliper: return "VERNIER CALIPER READING"
                    case .dialCaliper: return "DIAL CALIPER READING"
                    case .dialIndicator: return "DIAL INDICATOR LIFT"
                    }
                }()
                Text(heading)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Spacer()
                Text(viewModel.spec.resolutionBadge)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())
            }

            if hidden {
                VStack(spacing: 6) {
                    Text(viewModel.system == .metric ? "•••.••• mm" : "•.••••\"")
                        .font(.system(size: 30, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(viewModel.isPracticeActive ? "Read the scales and submit your answer above" : "Hidden for self-testing")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(breakdown.formattedTotal)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())

                    HStack(spacing: 8) {
                        Label(breakdown.formattedSecondary, systemImage: "arrow.left.arrow.right")
                            .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)

                        Spacer()

                        if viewModel.isClampedOnWorkpiece {
                            let cLabel: String = {
                                switch viewModel.kind {
                                case .outside: return "Contact"
                                case .inside: return "Bore Contact"
                                case .depth: return "Bottom Contact"
                                case .vernierCaliper, .dialCaliper: return "Jaw Contact"
                                case .dialIndicator: return "Tip Contact"
                                }
                            }()
                            Label(cLabel, systemImage: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
        )
    }

    // MARK: - Step-by-Step Breakdown Card

    private var breakdownCard: some View {
        let breakdown = viewModel.breakdown
        let hidden = viewModel.effectiveReadoutHidden

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SCALE BREAKDOWN")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Spacer()
                Toggle("Guides", isOn: $viewModel.showAlignmentGuides)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
                    .help("Highlight matching graduations in the optical loupe")
            }

            if hidden {
                Text("Reading breakdown is hidden while testing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 6) {
                    ForEach(breakdown.components) { item in
                        HStack(alignment: .center, spacing: 8) {
                            Circle()
                                .fill(color(for: item.accent))
                                .frame(width: 8, height: 8)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                Text(item.detail)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Text(item.formattedValue)
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(color(for: item.accent))
                        }
                        .padding(.vertical, 3)
                    }

                    Divider()

                    HStack {
                        Text("Total")
                            .font(.system(size: 12, weight: .bold))
                        Spacer()
                        Text(breakdown.formattedTotal)
                            .font(.system(size: 13.5, weight: .heavy, design: .monospaced))
                    }
                }
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
        )
    }

    // MARK: - Extension / Depth Rod Card

    private var extensionRodCard: some View {
        let isDepth = viewModel.kind == .depth
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(isDepth ? "INTERCHANGEABLE DEPTH RODS" : "EXTENSION ROD SET")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Spacer()
                Text(viewModel.spec.rangeBadge)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.indigo)
            }

            Picker("Rod", selection: $viewModel.extensionRod) {
                ForEach(ExtensionRod.options(for: viewModel.kind)) { rod in
                    Text(rod.rodName(for: viewModel.system, kind: viewModel.kind)).tag(rod)
                }
            }
            .labelsHidden()
            .controlSize(.regular)

            Text(isDepth
                 ? "Depth micrometers use interchangeable rods (0–150 mm / 0–6\") and a REVERSED sleeve scale covered by the thimble as depth increases."
                 : "Tubular inside micrometers add the head minimum + attached extension rod to the sleeve & thimble reading.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
        )
    }

    // MARK: - Workpiece / Bore / Depth Block Card

    private var workpieceCard: some View {
        let kind = viewModel.kind
        let presets = Workpiece.presets(for: kind)
        let cardTitle: String = {
            switch kind {
            case .outside, .vernierCaliper, .dialCaliper: return "WORKPIECE / GAGE PART"
            case .inside: return "INTERNAL BORE / RING GAGE"
            case .depth: return "BLIND HOLE / STEP BLOCK"
            case .dialIndicator: return "SURFACE GAGE / STEP BLOCK"
            }
        }()
        let noneTitle: String = {
            switch kind {
            case .outside: return "None (Free Spindle)"
            case .inside: return "None (Free Head)"
            case .depth: return "None (Free Depth Rod)"
            case .vernierCaliper, .dialCaliper: return "None (Free Jaws)"
            case .dialIndicator: return "None (Surface Plate Datum)"
            }
        }()
        let mysteryTitle: String = {
            switch kind {
            case .outside, .vernierCaliper, .dialCaliper: return "Random Mystery Part"
            case .inside: return "Random Mystery Bore"
            case .depth: return "Random Mystery Depth"
            case .dialIndicator: return "Random Mystery Gage Block"
            }
        }()
        let placeholderTitle: String = {
            switch kind {
            case .outside, .vernierCaliper, .dialCaliper: return "Insert Sample Part…"
            case .inside: return "Insert Ring Gage / Bore…"
            case .depth: return "Place Blind Hole / Step…"
            case .dialIndicator: return "Place Gage Block / Step…"
            }
        }()
        let clampTitle: String = {
            switch kind {
            case .outside: return "Clamp Ratchet to Part"
            case .inside: return "Expand to Bore Wall"
            case .depth: return "Plunge Rod to Bottom"
            case .vernierCaliper, .dialCaliper: return "Close Jaws onto Part"
            case .dialIndicator: return "Seat Tip on Gage Block"
            }
        }()
        let clampIcon: String = {
            switch kind {
            case .outside, .vernierCaliper, .dialCaliper: return "arrow.right.to.line.compact"
            case .inside: return "arrow.left.and.right.circle"
            case .depth: return "arrow.left.to.line.compact"
            case .dialIndicator: return "arrow.down.to.line.compact"
            }
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(cardTitle)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Spacer()
                if viewModel.activeWorkpiece != nil {
                    Button("Remove") {
                        viewModel.selectWorkpiece(nil)
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }

            Menu {
                Button(noneTitle) {
                    viewModel.selectWorkpiece(nil)
                }
                Divider()
                ForEach(presets) { part in
                    Button(part.name) {
                        viewModel.selectWorkpiece(part)
                    }
                }
                Divider()
                Button(mysteryTitle) {
                    viewModel.selectWorkpiece(Workpiece.randomMystery(for: viewModel.spec))
                }
            } label: {
                HStack {
                    Image(systemName: viewModel.activeWorkpiece == nil ? "cube.transparent" : "cube.fill")
                    Text(viewModel.activeWorkpiece?.name ?? placeholderTitle)
                        .lineLimit(1)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
            .controlSize(.regular)

            if let part = viewModel.activeWorkpiece {
                HStack(spacing: 8) {
                    Button {
                        viewModel.clampToWorkpiece()
                    } label: {
                        Label(clampTitle, systemImage: clampIcon)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(viewModel.isClampedOnWorkpiece || viewModel.isLocked)
                }

                if part.isMystery {
                    let hint: String = {
                        switch kind {
                        case .outside: return "Close the spindle until the ratchet stops, then read the micrometer scale!"
                        case .inside: return "Expand outward until both tips touch the bore walls, then read Base + Rod + Scale!"
                        case .depth: return "Plunge the depth rod until it contacts the floor, then read Rod Offset + Covered Reversed Scale!"
                        case .vernierCaliper: return "Slide the jaws snugly onto the part, then read the main beam + coinciding vernier line!"
                        case .dialCaliper: return "Slide the jaws snugly onto the part, then read the main beam edge + dial needle!"
                        case .dialIndicator: return "Seat the carbide ball on the gage block, then read the Revolution Counter + Main Dial Hand!"
                        }
                    }()
                    Text(hint)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
        )
    }

    // MARK: - Practice / Quiz Card

    private var practiceCard: some View {
        let exampleHead = viewModel.system == .metric ? 12_345 : 3_748
        let placeholder = viewModel.spec.format(rawUnits: exampleHead, includeUnit: false)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("PRACTICE MODE", systemImage: "graduationcap.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.blue)
                Spacer()
                Text("\(viewModel.quizCorrectCount)/\(viewModel.quizAttemptCount)  •  🔥 \(viewModel.quizStreak)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Picker("Mode", selection: $viewModel.practiceKind) {
                ForEach(PracticeModeKind.allCases) { kind in
                    Text(kind.rawValue).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .onChange(of: viewModel.practiceKind) { _, _ in
                viewModel.startNewPracticeQuestion()
            }

            switch viewModel.practiceKind {
            case .readScale:
                let extra: String = {
                    switch viewModel.kind {
                    case .outside:
                        return "Inspect the sleeve, thimble\(viewModel.scaleType == .vernier ? ", and vernier lines" : "") and enter the exact reading:"
                    case .inside:
                        return "Remember to include Base + Rod (\(viewModel.spec.formatTotal(totalRawUnits: viewModel.spec.baseOffsetRawUnits)))!"
                    case .depth:
                        return "Reversed scale! Read the last COVERED mark + Rod Offset (\(viewModel.spec.formatTotal(totalRawUnits: viewModel.spec.baseOffsetRawUnits))) + thimble\(viewModel.scaleType == .vernier ? " + vernier" : "")."
                    case .vernierCaliper:
                        return "Read the main beam at the Vernier 0-mark, then add the exact coinciding Vernier line!"
                    case .dialCaliper:
                        return "Read the last passed beam division at the slider edge, then add the dial needle reading!"
                    case .dialIndicator:
                        return "Read the small Revolution Counter sub-dial first, then add the large Main Dial hand!"
                    }
                }()
                Text(extra)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    TextField(placeholder, text: $viewModel.quizInputText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, design: .monospaced))
                        .focused($isQuizFieldFocused)
                        .onSubmit {
                            viewModel.submitPracticeAnswer()
                        }

                    Text(viewModel.system == .metric ? "mm" : "in")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

            case .dialTarget:
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dial the \(viewModel.kind == .inside ? "inside " : "")micrometer to match:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(viewModel.spec.format(rawUnits: viewModel.practiceTargetRawUnits))
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundStyle(.blue)
                }
            }

            HStack(spacing: 8) {
                Button("Check Answer") {
                    viewModel.submitPracticeAnswer()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(viewModel.practiceKind == .readScale && viewModel.quizInputText.trimmingCharacters(in: .whitespaces).isEmpty)

                Button("Next Challenge") {
                    viewModel.startNewPracticeQuestion()
                    isQuizFieldFocused = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if let eval = viewModel.lastEvaluation {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: eval.isCorrect ? "checkmark.seal.fill" : "xmark.octagon.fill")
                        .foregroundStyle(eval.isCorrect ? .green : .red)
                        .font(.system(size: 15))
                    Text(eval.message)
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    (eval.isCorrect ? Color.green : Color.red).opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 8)
                )
            }
        }
        .padding(12)
        .background(Color.blue.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.blue.opacity(0.28), lineWidth: 1)
        )
    }

    // MARK: - Quick Reading Reference Card

    private var howToReadCard: some View {
        let instructionText: String = {
            switch viewModel.kind {
            case .vernierCaliper:
                if viewModel.system == .metric {
                    return "1. Read the last whole millimeter mark on the main beam to the LEFT of the Vernier 0-line.\n2. Scan the 50-division Vernier scale (0–10) to find the single mark aligned collinearly with a beam line.\n3. Add that Vernier division (each small tick = 0.02 mm; numbered ticks = 0.10 mm)."
                } else {
                    return "1. Read whole inches, 0.100\" tenths, and 0.025\" subdivisions to the LEFT of the Vernier 0-line.\n2. Scan the 25-division Vernier scale (0–25) to find the exact mark aligned with a beam line.\n3. Add that Vernier number × 0.001\"."
                }
            case .dialCaliper:
                if viewModel.system == .metric {
                    return "1. Read the last whole millimeter mark exposed to the LEFT of the slider reference edge.\n2. Read the circular dial needle (0–100; 1 full turn = 1.00 mm, each tick = 0.01 mm).\n3. Add Beam mm + Dial (× 0.01 mm)."
                } else {
                    return "1. Read whole inches and 0.100\" tenths exposed to the LEFT of the slider reference edge.\n2. Read the circular dial needle (0–100; 1 full turn = 0.100\", each tick = 0.001\").\n3. Add Beam + Dial (× 0.001\")."
                }
            case .dialIndicator:
                if viewModel.system == .metric {
                    return "1. Read the small Revolution Counter sub-dial (0–10; each whole number = 1.00 mm of plunger lift).\n2. Read the large Main Dial hand (0–100; each graduation = 0.01 mm).\n3. Add Revolution Counter + Main Dial (e.g., 3 rev + 64 = 3.64 mm)."
                } else {
                    return "1. Read the small Revolution Counter sub-dial (0–10; each whole number = 0.100\" of plunger lift).\n2. Read the large Main Dial hand (0–100; each graduation = 0.001\").\n3. Add Revolution Counter + Main Dial (e.g., 3 rev + 68 = 0.368\")."
                }
            case .outside, .inside, .depth:
                let basePrefix: String = {
                    switch viewModel.kind {
                    case .inside:
                        return "0. Start with Base Head + Extension Rod (\(viewModel.spec.formatTotal(totalRawUnits: viewModel.spec.baseOffsetRawUnits))).\n"
                    case .depth:
                        return "0. REVERSED SCALE: Start with Depth Rod Offset (\(viewModel.spec.formatTotal(totalRawUnits: viewModel.spec.baseOffsetRawUnits))), and read marks COVERED by the thimble (0 → max from right to left).\n"
                    default:
                        return ""
                    }
                }()
                switch (viewModel.system, viewModel.scaleType) {
                case (.metric, .standard):
                    return "\(basePrefix)1. Read whole millimeters (1 mm) on the sleeve.\n2. Check if a 0.5 mm mark is present.\n3. Read the thimble line aligned with the datum (× 0.01 mm) and sum."
                case (.metric, .vernier):
                    return "\(basePrefix)1. Read whole mm and 0.5 mm marks below the datum line.\n2. Read the thimble mark at or just below the datum (× 0.01 mm).\n3. Find which upper Vernier line (0–9) aligns collinearly with ANY thimble line (× 0.001 mm)."
                case (.imperial, .standard):
                    return "\(basePrefix)1. Read numbered major divisions on the sleeve (each = 0.100\").\n2. Count minor subdivisions past it (each = 0.025\").\n3. Add the thimble graduation aligned with the datum (each = 0.001\")."
                case (.imperial, .vernier):
                    return "\(basePrefix)1. Read major (0.100\") and minor (0.025\") marks below the datum.\n2. Read the thimble line at or just below the datum (× 0.001\").\n3. Find which upper Vernier line (0–9) aligns collinearly with ANY thimble line (× 0.0001\")."
                }
            }
        }()

        return VStack(alignment: .leading, spacing: 6) {
            Text("HOW TO READ THIS INSTRUMENT")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(.secondary)
                .tracking(0.6)

            Text(instructionText)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(2)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
        )
    }

    private func color(for accent: ComponentAccent) -> Color {
        switch accent {
        case .baseOffset: return .indigo
        case .sleeveMajor: return .blue
        case .sleeveMinor: return .purple
        case .thimble: return Color(red: 0.04, green: 0.54, blue: 0.44)
        case .vernier: return .orange
        }
    }
}
