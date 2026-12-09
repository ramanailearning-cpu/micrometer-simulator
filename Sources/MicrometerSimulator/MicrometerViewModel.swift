import Foundation
import MicrometerCore
import SwiftUI

@MainActor
@Observable
final class MicrometerViewModel {
    // Instrument configuration
    var kind: MicrometerType = .outside {
        didSet {
            guard oldValue != kind else { return }
            let maxIdx = kind == .depth ? 5 : (kind == .inside ? 4 : 0)
            if extensionRod.index > maxIdx {
                extensionRod = ExtensionRod(index: 0)
            }
            if activeWorkpiece?.kind != kind {
                activeWorkpiece = nil
            }
            // Sensible default opening when switching tool categories
            if oldValue.isCaliper != kind.isCaliper || oldValue.isDialIndicator != kind.isDialIndicator {
                if kind.isCaliper {
                    rawUnits = system == .metric ? 34_680 : 13_680
                } else if kind == .dialIndicator {
                    rawUnits = 3_640 // 3.64 mm or 0.364"
                } else {
                    rawUnits = system == .metric ? 12_347 : 3_749
                }
            }
            rawUnits = spec.clampAndSnap(rawUnits)
            if isPracticeActive {
                startNewPracticeQuestion()
            }
        }
    }

    var system: MeasurementSystem = .metric {
        didSet {
            guard oldValue != system else { return }
            convertMeasurement(fromSystem: oldValue, toSystem: system)
        }
    }

    var scaleType: ScaleType = .vernier {
        didSet {
            guard oldValue != scaleType else { return }
            rawUnits = spec.clampAndSnap(rawUnits)
            if isPracticeActive {
                startNewPracticeQuestion()
            }
        }
    }

    var extensionRod: ExtensionRod = ExtensionRod(index: 0) {
        didSet {
            guard oldValue != extensionRod else { return }
            if let wp = activeWorkpiece, kind.usesRods {
                let total = spec.totalRawUnits(fromMillimeters: wp.thicknessMm)
                if total < spec.minTotalRawUnits || total > spec.maxTotalRawUnits {
                    activeWorkpiece = nil
                } else {
                    rawUnits = min(rawUnits, spec.headRawUnits(fromTotalRawUnits: total))
                }
            }
            if isPracticeActive {
                startNewPracticeQuestion()
            }
        }
    }

    /// Head screw travel in finest base units (0...25,000 for metric, 0...10,000 for imperial).
    var rawUnits: Int = 12_347

    /// Lock nut state — prevents rotation when engaged.
    var isLocked: Bool = false

    /// Active physical workpiece (external part for Outside, internal bore for Inside, blind hole/step for Depth).
    var activeWorkpiece: Workpiece? = nil

    /// Visual & training toggles
    var hideReadout: Bool = false
    var showAlignmentGuides: Bool = true
    var showLoupe: Bool = true
    var soundEnabled: Bool = true

    /// Feedback animation pulse when locked or contacting workpiece/bore/bottom
    var lockWarningPulse: Bool = false
    var ratchetContactPulse: Bool = false

    /// Direct input text field for jumping to an exact measurement
    var directInputText: String = ""

    // Practice / Quiz Mode
    var isPracticeActive: Bool = false
    var practiceKind: PracticeModeKind = .readScale
    var practiceTargetRawUnits: Int = 0
    var quizInputText: String = ""
    var lastEvaluation: QuizEvaluation? = nil
    var quizCorrectCount: Int = 0
    var quizAttemptCount: Int = 0
    var quizStreak: Int = 0

    // Fractional drag accumulator so slow drags feel smooth
    private var dragAccumulator: Double = 0

    var spec: MicrometerSpec {
        MicrometerSpec(kind: kind, system: system, scaleType: scaleType, extensionRod: extensionRod)
    }

    var breakdown: ReadingBreakdown {
        ReadingBreakdown(spec: spec, rawUnits: rawUnits)
    }

    /// Head-travel raw unit position where the measuring face makes contact with the active workpiece, bore wall, or hole floor.
    var workpieceStopRawUnits: Int {
        guard let workpiece = activeWorkpiece else {
            return (kind == .outside || kind.isCaliper || kind == .dialIndicator) ? 0 : spec.maxRawUnits
        }
        return spec.rawUnits(fromMillimeters: workpiece.thicknessMm)
    }

    var isClampedOnWorkpiece: Bool {
        guard activeWorkpiece != nil else { return false }
        switch kind {
        case .outside, .vernierCaliper, .dialCaliper, .dialIndicator:
            return rawUnits <= workpieceStopRawUnits
        case .inside, .depth:
            return rawUnits >= workpieceStopRawUnits
        }
    }

    var effectiveReadoutHidden: Bool {
        hideReadout || (isPracticeActive && practiceKind == .readScale && lastEvaluation == nil)
    }

    func setInstrument(
        kind newKind: MicrometerType? = nil,
        system newSystem: MeasurementSystem,
        scaleType newScale: ScaleType
    ) {
        if let newKind, kind != newKind {
            kind = newKind
        }
        if system != newSystem {
            system = newSystem
        }
        if scaleType != newScale {
            scaleType = newScale
        }
    }

    private func convertMeasurement(fromSystem oldSystem: MeasurementSystem, toSystem newSystem: MeasurementSystem) {
        let oldSpec = MicrometerSpec(kind: kind, system: oldSystem, scaleType: scaleType, extensionRod: extensionRod)
        let mm = oldSpec.millimeters(fromRawUnits: rawUnits)

        if kind.usesRods {
            let bestRod = MicrometerSpec.bestExtensionRod(forMillimeters: mm, system: newSystem, kind: kind)
            extensionRod = bestRod
        }

        let newSpec = MicrometerSpec(kind: kind, system: newSystem, scaleType: scaleType, extensionRod: extensionRod)
        let converted = newSpec.rawUnits(fromMillimeters: mm)

        if let wp = activeWorkpiece {
            let stop = newSpec.rawUnits(fromMillimeters: wp.thicknessMm)
            switch kind {
            case .outside, .vernierCaliper, .dialCaliper, .dialIndicator:
                rawUnits = max(converted, stop)
            case .inside, .depth:
                rawUnits = min(converted, stop)
            }
        } else {
            rawUnits = converted
        }

        if isPracticeActive {
            startNewPracticeQuestion()
        }
    }

    func setRawUnits(_ newValue: Int, respectLock: Bool = true, playSound: Bool = false) {
        if respectLock && isLocked {
            triggerLockWarning()
            return
        }
        let snapped = spec.clampAndSnap(newValue)

        if activeWorkpiece != nil {
            let stop = workpieceStopRawUnits
            switch kind {
            case .outside, .vernierCaliper, .dialCaliper, .dialIndicator:
                if snapped <= stop {
                    let changed = rawUnits != stop
                    rawUnits = stop
                    if newValue < stop || changed {
                        triggerRatchetContact()
                    }
                    return
                }
            case .inside, .depth:
                if snapped >= stop {
                    let changed = rawUnits != stop
                    rawUnits = stop
                    if newValue > stop || changed {
                        triggerRatchetContact()
                    }
                    return
                }
            }
        }

        if snapped != rawUnits {
            rawUnits = snapped
            if playSound {
                SoundFeedback.shared.playFineTick(enabled: soundEnabled)
            }
        }
    }

    func step(byRawDelta delta: Int) {
        setRawUnits(rawUnits + delta, respectLock: true, playSound: true)
    }

    func stepByThimbleDivisions(_ divisions: Int) {
        step(byRawDelta: divisions * spec.rawUnitsPerThimbleDivision)
    }

    func stepByRevolutions(_ revolutions: Int) {
        step(byRawDelta: revolutions * spec.rawUnitsPerRevolution)
    }

    func stepByFinestUnit(_ steps: Int) {
        step(byRawDelta: steps * spec.stepRawUnits)
    }

    func applyContinuousDelta(_ rawDelta: Double) {
        if isLocked {
            if abs(rawDelta) > 1.5 {
                triggerLockWarning()
            }
            return
        }
        dragAccumulator += rawDelta
        let unitStep = Double(spec.stepRawUnits)
        let wholeSteps = Int((dragAccumulator / unitStep).rounded(.towardZero))
        guard wholeSteps != 0 else { return }
        dragAccumulator -= Double(wholeSteps) * unitStep
        let delta = wholeSteps * spec.stepRawUnits
        setRawUnits(rawUnits + delta, respectLock: true, playSound: true)
    }

    func resetDragAccumulator() {
        dragAccumulator = 0
    }

    func toggleLock() {
        isLocked.toggle()
        SoundFeedback.shared.playLockToggle(enabled: soundEnabled)
    }

    func zeroMicrometer() {
        if isLocked {
            triggerLockWarning()
            return
        }
        activeWorkpiece = nil
        rawUnits = 0
        SoundFeedback.shared.playFineTick(enabled: soundEnabled)
    }

    func selectWorkpiece(_ workpiece: Workpiece?) {
        guard let workpiece else {
            activeWorkpiece = nil
            return
        }

        if kind.usesRods {
            let bestRod = MicrometerSpec.bestExtensionRod(forMillimeters: workpiece.thicknessMm, system: system, kind: kind)
            if extensionRod != bestRod {
                extensionRod = bestRod
            }
        }

        activeWorkpiece = workpiece
        let stop = spec.rawUnits(fromMillimeters: workpiece.thicknessMm)

        switch kind {
        case .outside, .vernierCaliper, .dialCaliper, .dialIndicator:
            let mult = kind.isCaliper ? 8 : (kind == .dialIndicator ? 1 : 3)
            let clearance = min(spec.maxRawUnits, stop + spec.rawUnitsPerRevolution * mult)
            if rawUnits <= stop {
                rawUnits = clearance
            }
        case .inside, .depth:
            let clearance = max(0, stop - spec.rawUnitsPerRevolution * 3)
            if rawUnits >= stop {
                rawUnits = clearance
            }
        }
    }

    func clampToWorkpiece() {
        guard activeWorkpiece != nil else { return }
        if isLocked {
            triggerLockWarning()
            return
        }
        rawUnits = workpieceStopRawUnits
        triggerRatchetContact()
    }

    func applyDirectInput() {
        let cleaned = directInputText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "mm", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "in", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let value = Double(cleaned) else { return }

        if kind.usesRods {
            let mm = system == .metric ? value : value * 25.4
            let bestRod = MicrometerSpec.bestExtensionRod(forMillimeters: mm, system: system, kind: kind)
            if extensionRod != bestRod {
                extensionRod = bestRod
            }
        }

        let target = spec.rawUnits(fromSystemValue: value)
        setRawUnits(target, respectLock: true, playSound: true)
        directInputText = ""
    }

    // MARK: - Practice Mode

    func togglePracticeMode() {
        isPracticeActive.toggle()
        if isPracticeActive {
            startNewPracticeQuestion()
        } else {
            lastEvaluation = nil
            quizInputText = ""
            if activeWorkpiece?.isMystery == true {
                activeWorkpiece = nil
            }
        }
    }

    func startNewPracticeQuestion() {
        isLocked = false
        lastEvaluation = nil
        quizInputText = ""

        let minRaw = Int(Double(spec.maxRawUnits) * 0.08)
        let maxRaw = Int(Double(spec.maxRawUnits) * 0.92)
        var candidate = spec.clampAndSnap(Int.random(in: minRaw...maxRaw))

        if kind.isMicrometer && scaleType == .vernier && candidate % 10 == 0 && Int.random(in: 0..<100) < 85 {
            candidate = spec.clampAndSnap(candidate + Int.random(in: 1...9))
        }

        practiceTargetRawUnits = candidate

        switch practiceKind {
        case .readScale:
            let partName: String
            switch kind {
            case .outside, .vernierCaliper, .dialCaliper: partName = "Mystery Part"
            case .inside: partName = "Mystery Bore"
            case .depth: partName = "Mystery Blind Hole"
            case .dialIndicator: partName = "Mystery Gage Block"
            }
            let mystery = Workpiece(
                id: "quiz-part-\(UUID().uuidString.prefix(5))",
                name: partName,
                thicknessMm: spec.millimeters(fromRawUnits: candidate),
                material: [.steel, .brass, .copper, .anodizedAluminum].randomElement() ?? .steel,
                kind: kind,
                isMystery: true
            )
            activeWorkpiece = mystery
            rawUnits = candidate
        case .dialTarget:
            activeWorkpiece = nil
            rawUnits = 0
        }
    }

    func submitPracticeAnswer() {
        switch practiceKind {
        case .readScale:
            let eval = QuizEvaluation.evaluate(
                userInput: quizInputText,
                expectedRawUnits: practiceTargetRawUnits,
                spec: spec
            )
            lastEvaluation = eval
            quizAttemptCount += 1
            if eval.isCorrect {
                quizCorrectCount += 1
                quizStreak += 1
            } else {
                quizStreak = 0
            }
        case .dialTarget:
            let diff = rawUnits - practiceTargetRawUnits
            let isCorrect = diff == 0
            let multiplier = system == .metric ? 1_000.0 : 10_000.0
            let unit = system == .metric ? "mm" : "\""
            let msg: String
            if isCorrect {
                msg = "Exact! You dialed \(spec.format(rawUnits: practiceTargetRawUnits))."
            } else {
                let sign = diff > 0 ? "+" : "−"
                let absVal = Double(abs(diff)) / multiplier
                let diffStr = String(format: "%.\(spec.decimalPlaces)f", absVal)
                msg = "Currently at \(spec.format(rawUnits: rawUnits)) (off by \(sign)\(diffStr) \(unit)). Target: \(spec.format(rawUnits: practiceTargetRawUnits))."
            }
            lastEvaluation = QuizEvaluation(
                isCorrect: isCorrect,
                expectedRawUnits: practiceTargetRawUnits,
                userRawUnits: spec.totalRawUnits(fromHeadRawUnits: rawUnits),
                errorRawUnits: diff,
                message: msg
            )
            quizAttemptCount += 1
            if isCorrect {
                quizCorrectCount += 1
                quizStreak += 1
            } else {
                quizStreak = 0
            }
        }
    }

    private func triggerLockWarning() {
        SoundFeedback.shared.playLockToggle(enabled: soundEnabled)
        lockWarningPulse = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            lockWarningPulse = false
        }
    }

    private func triggerRatchetContact() {
        SoundFeedback.shared.playRatchetContact(enabled: soundEnabled)
        ratchetContactPulse = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(550))
            ratchetContactPulse = false
        }
    }
}
