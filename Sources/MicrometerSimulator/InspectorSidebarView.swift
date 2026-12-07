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

                if viewModel.kind == .inside {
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
                Text(viewModel.kind == .outside ? "OUTSIDE MEASUREMENT" : "INSIDE BORE DIAMETER")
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
                            Label(viewModel.kind == .outside ? "Contact" : "Bore Contact", systemImage: "checkmark.circle.fill")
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

    // MARK: - Extension Rod Card (Inside Micrometer Only)

    private var extensionRodCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("EXTENSION ROD SET")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Spacer()
                Text(viewModel.spec.rangeBadge)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.indigo)
            }

            Picker("Extension Rod", selection: $viewModel.extensionRod) {
                ForEach(ExtensionRod.allOptions) { rod in
                    Text(rod.rodName(for: viewModel.system)).tag(rod)
                }
            }
            .labelsHidden()
            .controlSize(.regular)

            Text("Tubular inside micrometers add the head minimum + attached extension rod to the sleeve & thimble reading.")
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

    // MARK: - Workpiece / Bore Card

    private var workpieceCard: some View {
        let isInside = viewModel.kind == .inside
        let presets = Workpiece.presets(for: viewModel.kind)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(isInside ? "INTERNAL BORE / RING GAGE" : "WORKPIECE / GAGE PART")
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
                Button(isInside ? "None (Free Head)" : "None (Free Spindle)") {
                    viewModel.selectWorkpiece(nil)
                }
                Divider()
                ForEach(presets) { part in
                    Button(part.name) {
                        viewModel.selectWorkpiece(part)
                    }
                }
                Divider()
                Button(isInside ? "Random Mystery Bore" : "Random Mystery Part") {
                    viewModel.selectWorkpiece(Workpiece.randomMystery(for: viewModel.spec))
                }
            } label: {
                HStack {
                    Image(systemName: viewModel.activeWorkpiece == nil
                          ? (isInside ? "circle.dashed" : "cube.transparent")
                          : (isInside ? "circle.inset.filled" : "cube.fill"))
                    Text(viewModel.activeWorkpiece?.name ?? (isInside ? "Insert Ring Gage / Bore…" : "Insert Sample Part…"))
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
                        Label(
                            isInside ? "Expand to Bore Wall" : "Clamp Ratchet to Part",
                            systemImage: isInside ? "arrow.left.and.right.circle" : "arrow.right.to.line.compact"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(viewModel.isClampedOnWorkpiece || viewModel.isLocked)
                }

                if part.isMystery {
                    Text(isInside
                         ? "Expand the micrometer outward until both tips touch the bore walls, then read Base + Rod + Scale!"
                         : "Close the spindle until the ratchet stops, then read the micrometer scale!")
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
                let extra = viewModel.kind == .inside
                    ? "Remember to include Base + Rod (\(viewModel.spec.formatTotal(totalRawUnits: viewModel.spec.baseOffsetRawUnits)))!"
                    : "Inspect the sleeve, thimble\(viewModel.scaleType == .vernier ? ", and vernier lines" : "") and enter the exact reading:"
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
        let basePrefix: String = viewModel.kind == .inside
            ? "0. Start with Base Head + Extension Rod (\(viewModel.spec.formatTotal(totalRawUnits: viewModel.spec.baseOffsetRawUnits))).\n"
            : ""

        return VStack(alignment: .leading, spacing: 6) {
            Text("HOW TO READ THIS MICROMETER")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(.secondary)
                .tracking(0.6)

            Group {
                switch (viewModel.system, viewModel.scaleType) {
                case (.metric, .standard):
                    Text("\(basePrefix)1. Read whole millimeters (1 mm) visible on the upper sleeve.\n2. Check if a 0.5 mm mark is visible below the datum line past that whole mm.\n3. Read the thimble line aligned with the datum (× 0.01 mm) and sum.")
                case (.metric, .vernier):
                    Text("\(basePrefix)1. Read the whole mm and 0.5 mm marks visible below the datum line.\n2. Read the thimble mark at or just below the datum line (× 0.01 mm).\n3. Find which upper Vernier line (0–9) aligns collinearly with ANY thimble line (× 0.001 mm).")
                case (.imperial, .standard):
                    Text("\(basePrefix)1. Read numbered major divisions on the sleeve (each = 0.100\").\n2. Count uncovered minor subdivisions past it (each = 0.025\").\n3. Add the thimble graduation aligned with the datum (each = 0.001\").")
                case (.imperial, .vernier):
                    Text("\(basePrefix)1. Read major (0.100\") and minor (0.025\") marks visible below the datum.\n2. Read the thimble line at or just below the datum (× 0.001\").\n3. Find which upper Vernier line (0–9) aligns collinearly with ANY thimble line (× 0.0001\").")
                }
            }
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
