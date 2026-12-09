import MicrometerCore
import Testing

@Suite("Micrometer Core Metrology Tests")
struct MicrometerCoreTests {
    @Test("Metric Standard outside breakdown edge cases (4.99 vs 5.00 vs 25.00)")
    func metricStandardBreakdown() {
        let spec = MicrometerSpec(kind: .outside, system: .metric, scaleType: .standard)

        let bZero = ReadingBreakdown(spec: spec, rawUnits: 0)
        #expect(bZero.sleeveMajorCount == 0)
        #expect(bZero.sleeveMinorCount == 0)
        #expect(bZero.thimbleDivision == 0)
        #expect(bZero.formattedTotal == "0.00 mm")

        let b499 = ReadingBreakdown(spec: spec, rawUnits: 4_990)
        #expect(b499.sleeveMajorCount == 4)
        #expect(b499.sleeveMinorCount == 1)
        #expect(b499.thimbleDivision == 49)
        #expect(b499.vernierDivision == 0)
        #expect(b499.formattedTotal == "4.99 mm")

        let b500 = ReadingBreakdown(spec: spec, rawUnits: 5_000)
        #expect(b500.sleeveMajorCount == 5)
        #expect(b500.sleeveMinorCount == 0)
        #expect(b500.thimbleDivision == 0)
        #expect(b500.formattedTotal == "5.00 mm")

        let bMax = ReadingBreakdown(spec: spec, rawUnits: 25_000)
        #expect(bMax.sleeveMajorCount == 25)
        #expect(bMax.sleeveMinorCount == 0)
        #expect(bMax.thimbleDivision == 0)
        #expect(bMax.formattedTotal == "25.00 mm")
    }

    @Test("Metric Vernier breakdown and exact collinearity across wraparound")
    func metricVernierAlignment() {
        let spec = MicrometerSpec(kind: .outside, system: .metric, scaleType: .vernier)

        let b = ReadingBreakdown(spec: spec, rawUnits: 12_847)
        #expect(b.sleeveMajorCount == 12)
        #expect(b.sleeveMinorCount == 1)
        #expect(b.thimbleDivision == 34)
        #expect(b.vernierDivision == 7)
        #expect(b.coincidingThimbleMark == 41)
        #expect(b.formattedTotal == "12.847 mm")

        for base in [0, 23, 46, 49] {
            for d in 0...9 {
                let raw = 5_000 + base * 10 + d
                let br = ReadingBreakdown(spec: spec, rawUnits: raw)
                let vOffset = ReadingBreakdown.vernierLineOffset(line: br.vernierDivision)
                let tOffset = br.thimbleMarkOffset(mark: br.coincidingThimbleMark)
                #expect(abs(vOffset - tOffset) < 1e-9, "Vernier \(d) at thimble \(base) did not align: v=\(vOffset), t=\(tOffset)")
            }
        }
    }

    @Test("Imperial Standard breakdown edge cases (0.374 vs 0.375 vs 1.000)")
    func imperialStandardBreakdown() {
        let spec = MicrometerSpec(kind: .outside, system: .imperial, scaleType: .standard)

        let b374 = ReadingBreakdown(spec: spec, rawUnits: 3_740)
        #expect(b374.sleeveMajorCount == 3)
        #expect(b374.sleeveMinorCount == 2)
        #expect(b374.thimbleDivision == 24)
        #expect(b374.formattedTotal == "0.374\"")

        let b375 = ReadingBreakdown(spec: spec, rawUnits: 3_750)
        #expect(b375.sleeveMajorCount == 3)
        #expect(b375.sleeveMinorCount == 3)
        #expect(b375.thimbleDivision == 0)
        #expect(b375.formattedTotal == "0.375\"")

        let bMax = ReadingBreakdown(spec: spec, rawUnits: 10_000)
        #expect(bMax.sleeveMajorCount == 10)
        #expect(bMax.sleeveMinorCount == 0)
        #expect(bMax.thimbleDivision == 0)
        #expect(bMax.formattedTotal == "1.000\"")
    }

    @Test("Imperial Vernier breakdown and exact collinearity across wraparound")
    func imperialVernierAlignment() {
        let spec = MicrometerSpec(kind: .outside, system: .imperial, scaleType: .vernier)

        let b = ReadingBreakdown(spec: spec, rawUnits: 3_749)
        #expect(b.sleeveMajorCount == 3)
        #expect(b.sleeveMinorCount == 2)
        #expect(b.thimbleDivision == 24)
        #expect(b.vernierDivision == 9)
        #expect(b.coincidingThimbleMark == (24 + 9) % 25)
        #expect(b.formattedTotal == "0.3749\"")

        for base in [0, 12, 21, 24] {
            for d in 0...9 {
                let raw = 2_000 + base * 10 + d
                let br = ReadingBreakdown(spec: spec, rawUnits: raw)
                let vOffset = ReadingBreakdown.vernierLineOffset(line: br.vernierDivision)
                let tOffset = br.thimbleMarkOffset(mark: br.coincidingThimbleMark)
                #expect(abs(vOffset - tOffset) < 1e-9, "Imperial Vernier \(d) at thimble \(base) mismatch: v=\(vOffset), t=\(tOffset)")
            }
        }
    }

    @Test("Inside Metric & Imperial micrometers with extension rods")
    func insideMicrometerExtensionRods() {
        // Metric Inside Vernier with +50 mm rod (75–100 mm)
        let metricInside = MicrometerSpec(
            kind: .inside,
            system: .metric,
            scaleType: .vernier,
            extensionRod: ExtensionRod(index: 2)
        )
        #expect(metricInside.rangeBadge == "75–100 mm")
        #expect(metricInside.baseOffsetRawUnits == 75_000)

        let mb = ReadingBreakdown(spec: metricInside, rawUnits: 13_427)
        #expect(mb.totalRawUnits == 88_427)
        #expect(mb.sleeveMajorCount == 13)
        #expect(mb.sleeveMinorCount == 0)
        #expect(mb.thimbleDivision == 42)
        #expect(mb.vernierDivision == 7)
        #expect(mb.formattedTotal == "88.427 mm")
        #expect(mb.components.first?.accent == .baseOffset)

        // Imperial Inside Vernier with +2" rod (3–4")
        let imperialInside = MicrometerSpec(
            kind: .inside,
            system: .imperial,
            scaleType: .vernier,
            extensionRod: ExtensionRod(index: 2)
        )
        #expect(imperialInside.rangeBadge == "3–4\"")
        #expect(imperialInside.baseOffsetRawUnits == 30_000)

        let ib = ReadingBreakdown(spec: imperialInside, rawUnits: 6_245)
        #expect(ib.totalRawUnits == 36_245)
        #expect(ib.formattedTotal == "3.6245\"")

        // Automatic extension rod selection for bore diameters
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 38.0, system: .metric, kind: .inside).index == 0)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 63.5, system: .metric, kind: .inside).index == 1)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 136.842, system: .metric, kind: .inside).index == 4)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 63.5, system: .imperial, kind: .inside).index == 1)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 114.3, system: .imperial, kind: .inside).index == 3)
    }

    @Test("Depth Metric & Imperial micrometers with reversed scale and depth rods")
    func depthMicrometerRodsAndReadings() {
        // Depth Metric Vernier Rod #1 (0–25 mm)
        let depthMetric0 = MicrometerSpec(kind: .depth, system: .metric, scaleType: .vernier, extensionRod: ExtensionRod(index: 0))
        #expect(depthMetric0.isReversedSleeveScale)
        #expect(depthMetric0.rangeBadge == "0–25 mm")
        #expect(depthMetric0.baseOffsetRawUnits == 0)
        let b499 = ReadingBreakdown(spec: depthMetric0, rawUnits: 4_990)
        #expect(b499.sleeveMajorCount == 4)
        #expect(b499.sleeveMinorCount == 1)
        #expect(b499.thimbleDivision == 49)
        #expect(b499.formattedTotal == "4.990 mm")

        // Depth Metric Vernier Rod #3 (50–75 mm)
        let depthMetric2 = MicrometerSpec(kind: .depth, system: .metric, scaleType: .vernier, extensionRod: ExtensionRod(index: 2))
        #expect(depthMetric2.rangeBadge == "50–75 mm")
        #expect(depthMetric2.baseOffsetRawUnits == 50_000)
        let bDepth = ReadingBreakdown(spec: depthMetric2, rawUnits: 13_507)
        #expect(bDepth.formattedTotal == "63.507 mm")
        #expect(bDepth.components.first?.accent == .baseOffset)

        // Depth Imperial Vernier Rod #2 (1–2")
        let depthImp1 = MicrometerSpec(kind: .depth, system: .imperial, scaleType: .vernier, extensionRod: ExtensionRod(index: 1))
        #expect(depthImp1.rangeBadge == "1–2\"")
        #expect(depthImp1.baseOffsetRawUnits == 10_000)
        let biDepth = ReadingBreakdown(spec: depthImp1, rawUnits: 3_749)
        #expect(biDepth.formattedTotal == "1.3749\"")

        // Automatic depth rod selection (0–150 mm / 0–6")
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 12.5, system: .metric, kind: .depth).index == 0)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 25.0, system: .metric, kind: .depth).index == 0)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 34.925, system: .metric, kind: .depth).index == 1)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 118.435, system: .metric, kind: .depth).index == 4)
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 34.925, system: .imperial, kind: .depth).index == 1) // 1.375" -> 1–2"
        #expect(MicrometerSpec.bestExtensionRod(forMillimeters: 88.9, system: .imperial, kind: .depth).index == 3) // 3.5" -> 3–4"

        // Quiz grading for depth micrometer
        let quizOk = QuizEvaluation.evaluate(userInput: "63.507 mm", expectedRawUnits: 13_507, spec: depthMetric2)
        #expect(quizOk.isCorrect)
        let quizForgotRod = QuizEvaluation.evaluate(userInput: "13.507", expectedRawUnits: 13_507, spec: depthMetric2)
        #expect(!quizForgotRod.isCorrect)
        #expect(quizForgotRod.errorRawUnits == -50_000)
    }

    @Test("Vernier Caliper Metric (0.02 mm) & Imperial (0.001 in) exact vernier collinearity")
    func vernierCaliperAlignment() {
        // Metric Vernier Caliper (0–150 mm, 0.02 mm resolution, 50 vernier divs spanning 49 mm)
        let mv = MicrometerSpec(kind: .vernierCaliper, system: .metric)
        #expect(mv.maxRawUnits == 150_000)
        #expect(mv.stepRawUnits == 20)
        #expect(mv.rangeBadge == "0–150 mm")
        #expect(mv.resolutionBadge == "0.02 mm")

        let mb = ReadingBreakdown(spec: mv, rawUnits: 34_680)
        #expect(mb.sleeveMajorCount == 34)
        #expect(mb.vernierDivision == 34) // 34 * 0.02 = 0.68 mm
        #expect(mb.coincidingThimbleMark == 68) // 34 + 34 = 68 mm on main beam!
        #expect(mb.formattedTotal == "34.68 mm")
        #expect(abs(mb.caliperVernierMarkPosition(index: mb.vernierDivision) - 68.0) < 1e-9)

        // Verify ALL 50 vernier divisions align with an exact integer mm mark on the main beam
        for k in 0..<50 {
            let br = ReadingBreakdown(spec: mv, rawUnits: 27_000 + k * 20)
            let vPos = br.caliperVernierMarkPosition(index: k)
            let beamPos = Double(br.coincidingThimbleMark)
            #expect(abs(vPos - beamPos) < 1e-9, "Metric vernier caliper div \(k) mismatch: \(vPos) vs \(beamPos)")
        }

        // Imperial Vernier Caliper (0–6", 0.001" resolution, 25 vernier divs spanning 1.225" = 49 × 0.025")
        let iv = MicrometerSpec(kind: .vernierCaliper, system: .imperial)
        #expect(iv.maxRawUnits == 60_000)
        #expect(iv.stepRawUnits == 10)
        #expect(iv.rangeBadge == "0–6\"")
        #expect(iv.resolutionBadge == "0.001\"")

        let ib = ReadingBreakdown(spec: iv, rawUnits: 13_680) // 1.368"
        #expect(ib.sleeveMajorCount == 1)
        #expect(ib.sleeveMinorCount == 3 * 4 + 2) // 0.350" = 14 × 0.025"
        #expect(ib.vernierDivision == 18) // +0.018"
        #expect(ib.formattedTotal == "1.368\"")
        let alignedBeamInch = Double(ib.coincidingThimbleMark) * 0.025
        #expect(abs(ib.caliperVernierMarkPosition(index: 18) - alignedBeamInch) < 1e-9)

        for k in 0..<25 {
            let br = ReadingBreakdown(spec: iv, rawUnits: 21_250 + k * 10)
            let vPos = br.caliperVernierMarkPosition(index: k)
            let beamPos = Double(br.coincidingThimbleMark) * 0.025
            #expect(abs(vPos - beamPos) < 1e-9, "Imperial vernier caliper div \(k) mismatch: \(vPos) vs \(beamPos)")
        }
    }

    @Test("Dial Caliper Metric (0.01 mm, 1 mm/rev) & Imperial (0.001 in, 0.100 in/rev)")
    func dialCaliperBreakdowns() {
        let md = MicrometerSpec(kind: .dialCaliper, system: .metric)
        #expect(md.resolutionBadge == "0.01 mm")
        let mb = ReadingBreakdown(spec: md, rawUnits: 48_640)
        #expect(mb.sleeveMajorCount == 48)
        #expect(mb.thimbleDivision == 64)
        #expect(mb.formattedTotal == "48.64 mm")

        let id = MicrometerSpec(kind: .dialCaliper, system: .imperial)
        #expect(id.resolutionBadge == "0.001\"")
        let ib = ReadingBreakdown(spec: id, rawUnits: 23_680) // 2.368"
        #expect(ib.sleeveMajorCount == 2)
        #expect(ib.sleeveMinorCount == 3)
        #expect(ib.thimbleDivision == 68)
        #expect(ib.formattedTotal == "2.368\"")

        #expect(QuizEvaluation.evaluate(userInput: "48.64 mm", expectedRawUnits: 48_640, spec: md).isCorrect)
        #expect(QuizEvaluation.evaluate(userInput: "2.368\"", expectedRawUnits: 23_680, spec: id).isCorrect)
    }

    @Test("Dial Indicator Metric (0-10 mm, 0.01 mm) & Imperial (0-1 in, 0.001 in) rev counter + main dial")
    func dialIndicatorBreakdowns() {
        let mi = MicrometerSpec(kind: .dialIndicator, system: .metric)
        #expect(mi.maxRawUnits == 10_000)
        #expect(mi.rangeBadge == "0–10 mm")
        #expect(mi.resolutionBadge == "0.01 mm")

        let mb = ReadingBreakdown(spec: mi, rawUnits: 3_640)
        #expect(mb.sleeveMajorCount == 3)
        #expect(mb.thimbleDivision == 64)
        #expect(mb.formattedTotal == "3.64 mm")

        let mMax = ReadingBreakdown(spec: mi, rawUnits: 10_000)
        #expect(mMax.sleeveMajorCount == 10)
        #expect(mMax.thimbleDivision == 0)
        #expect(mMax.formattedTotal == "10.00 mm")

        let ii = MicrometerSpec(kind: .dialIndicator, system: .imperial)
        #expect(ii.maxRawUnits == 10_000)
        #expect(ii.rangeBadge == "0–1\"")
        #expect(ii.resolutionBadge == "0.001\"")

        let ib = ReadingBreakdown(spec: ii, rawUnits: 3_680)
        #expect(ib.sleeveMajorCount == 3)
        #expect(ib.thimbleDivision == 68)
        #expect(ib.formattedTotal == "0.368\"")

        #expect(QuizEvaluation.evaluate(userInput: "3.64 mm", expectedRawUnits: 3_640, spec: mi).isCorrect)
        #expect(QuizEvaluation.evaluate(userInput: "0.368\"", expectedRawUnits: 3_680, spec: ii).isCorrect)
    }

    @Test("Quiz evaluation grades outside and inside readings accurately")
    func quizEvaluation() {
        let metricVernier = MicrometerSpec(kind: .outside, system: .metric, scaleType: .vernier)
        let exact = QuizEvaluation.evaluate(userInput: "14.376 mm", expectedRawUnits: 14_376, spec: metricVernier)
        #expect(exact.isCorrect)

        let off = QuizEvaluation.evaluate(userInput: "14.375", expectedRawUnits: 14_376, spec: metricVernier)
        #expect(!off.isCorrect)
        #expect(off.errorRawUnits == -1)

        // Inside Metric Vernier with +25 mm rod (50–75 mm): head = 12.347 -> total = 62.347 mm
        let insideMetric = MicrometerSpec(kind: .inside, system: .metric, scaleType: .vernier, extensionRod: ExtensionRod(index: 1))
        let insideExact = QuizEvaluation.evaluate(userInput: "62.347 mm", expectedRawUnits: 12_347, spec: insideMetric)
        #expect(insideExact.isCorrect)

        let forgotRod = QuizEvaluation.evaluate(userInput: "12.347", expectedRawUnits: 12_347, spec: insideMetric)
        #expect(!forgotRod.isCorrect)
        #expect(forgotRod.errorRawUnits == -50_000)

        let imperialVernier = MicrometerSpec(kind: .outside, system: .imperial, scaleType: .vernier)
        let impExact = QuizEvaluation.evaluate(userInput: "0.4867\"", expectedRawUnits: 4_867, spec: imperialVernier)
        #expect(impExact.isCorrect)

        let invalid = QuizEvaluation.evaluate(userInput: "abc", expectedRawUnits: 4_867, spec: imperialVernier)
        #expect(!invalid.isCorrect)
        #expect(invalid.userRawUnits == nil)
    }
}
