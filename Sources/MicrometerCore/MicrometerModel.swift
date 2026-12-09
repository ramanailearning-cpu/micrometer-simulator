import Foundation

public enum MicrometerType: String, CaseIterable, Identifiable, Sendable {
    case outside
    case inside
    case depth
    case vernierCaliper
    case dialCaliper
    case dialIndicator

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .outside: return "Outside"
        case .inside: return "Inside"
        case .depth: return "Depth"
        case .vernierCaliper: return "Vernier Caliper"
        case .dialCaliper: return "Dial Caliper"
        case .dialIndicator: return "Dial Indicator"
        }
    }

    public var shortTabName: String {
        switch self {
        case .outside: return "Outside"
        case .inside: return "Inside"
        case .depth: return "Depth"
        case .vernierCaliper: return "Vernier Cal."
        case .dialCaliper: return "Dial Cal."
        case .dialIndicator: return "Dial Ind."
        }
    }

    public var isCaliper: Bool {
        self == .vernierCaliper || self == .dialCaliper
    }

    public var isDialIndicator: Bool {
        self == .dialIndicator
    }

    public var isMicrometer: Bool {
        self == .outside || self == .inside || self == .depth
    }

    public var usesRods: Bool {
        self == .inside || self == .depth
    }
}

public enum MeasurementSystem: String, CaseIterable, Identifiable, Sendable {
    case metric
    case imperial

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .metric: return "Metric (mm)"
        case .imperial: return "Imperial (in)"
        }
    }

    public var shortName: String {
        switch self {
        case .metric: return "Metric"
        case .imperial: return "Imperial"
        }
    }

    public var unitSymbol: String {
        switch self {
        case .metric: return "mm"
        case .imperial: return "in"
        }
    }
}

public enum ScaleType: String, CaseIterable, Identifiable, Sendable {
    case standard
    case vernier

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standard: return "Standard"
        case .vernier: return "Vernier"
        }
    }
}

/// Interchangeable rod option for Tubular Inside Micrometers (indices 0...4 -> 25–150 mm / 1–6")
/// and Depth Micrometers (indices 0...5 -> 0–150 mm / 0–6").
public struct ExtensionRod: Identifiable, Hashable, Sendable {
    public let index: Int

    public var id: Int { index }

    public init(index: Int) {
        self.index = max(0, min(index, 5))
    }

    public static let allOptions: [ExtensionRod] = (0...4).map(ExtensionRod.init)
    public static let depthOptions: [ExtensionRod] = (0...5).map(ExtensionRod.init)

    public static func options(for kind: MicrometerType) -> [ExtensionRod] {
        switch kind {
        case .inside: return allOptions
        case .depth: return depthOptions
        case .outside, .vernierCaliper, .dialCaliper, .dialIndicator: return [ExtensionRod(index: 0)]
        }
    }

    public func baseOffsetRawUnits(for system: MeasurementSystem, kind: MicrometerType = .inside) -> Int {
        let span = system == .metric ? 25_000 : 10_000
        switch kind {
        case .inside: return (min(index, 4) + 1) * span
        case .depth: return min(index, 5) * span
        case .outside, .vernierCaliper, .dialCaliper, .dialIndicator: return 0
        }
    }

    public func rodLengthRawUnits(for system: MeasurementSystem) -> Int {
        switch system {
        case .metric: return index * 25_000
        case .imperial: return index * 10_000
        }
    }

    public func rangeLabel(for system: MeasurementSystem, kind: MicrometerType = .inside) -> String {
        switch (kind, system) {
        case (.outside, .metric):
            return "0–25 mm"
        case (.outside, .imperial):
            return "0–1\""
        case (.dialIndicator, .metric):
            return "0–10 mm"
        case (.dialIndicator, .imperial):
            return "0–1\""
        case (.vernierCaliper, .metric), (.dialCaliper, .metric):
            return "0–150 mm"
        case (.vernierCaliper, .imperial), (.dialCaliper, .imperial):
            return "0–6\""
        case (.inside, .metric):
            let start = (min(index, 4) + 1) * 25
            return "\(start)–\(start + 25) mm"
        case (.inside, .imperial):
            let start = min(index, 4) + 1
            return "\(start)–\(start + 1)\""
        case (.depth, .metric):
            let start = min(index, 5) * 25
            return "\(start)–\(start + 25) mm"
        case (.depth, .imperial):
            let start = min(index, 5)
            return "\(start)–\(start + 1)\""
        }
    }

    public func rodName(for system: MeasurementSystem, kind: MicrometerType = .inside) -> String {
        let range = rangeLabel(for: system, kind: kind)
        switch kind {
        case .outside, .vernierCaliper, .dialCaliper, .dialIndicator:
            return range
        case .inside:
            if index == 0 {
                return "Head Only (\(range))"
            }
            return system == .metric ? "+\(index * 25) mm Rod (\(range))" : "+\(index)\" Rod (\(range))"
        case .depth:
            return "Rod #\(index + 1) (\(range))"
        }
    }

    public func shortStamp(for system: MeasurementSystem, kind: MicrometerType = .inside) -> String {
        switch kind {
        case .outside, .vernierCaliper, .dialCaliper, .dialIndicator:
            return ""
        case .inside:
            if index == 0 { return "HEAD" }
            return system == .metric ? "+\(index * 25) mm" : "+\(index)\""
        case .depth:
            return rangeLabel(for: system, kind: .depth)
        }
    }
}

public struct MicrometerSpec: Equatable, Sendable {
    public let kind: MicrometerType
    public let system: MeasurementSystem
    public let scaleType: ScaleType
    public let extensionRod: ExtensionRod

    public init(
        kind: MicrometerType = .outside,
        system: MeasurementSystem,
        scaleType: ScaleType = .standard,
        extensionRod: ExtensionRod = ExtensionRod(index: 0)
    ) {
        self.kind = kind
        self.system = system
        self.scaleType = scaleType
        let maxIdx = kind == .depth ? 5 : (kind == .inside ? 4 : 0)
        self.extensionRod = ExtensionRod(index: min(extensionRod.index, maxIdx))
    }

    /// Travel range in base raw units (`0.001 mm` for metric, `0.0001"` for imperial):
    /// - Micrometers: 25,000 (25 mm) / 10,000 (1")
    /// - Calipers: 150,000 (150 mm) / 60,000 (6")
    public var maxRawUnits: Int {
        if kind.isCaliper {
            return system == .metric ? 150_000 : 60_000
        }
        if kind == .dialIndicator {
            return 10_000
        }
        return system == .metric ? 25_000 : 10_000
    }

    public var baseOffsetRawUnits: Int {
        extensionRod.baseOffsetRawUnits(for: system, kind: kind)
    }

    public var isReversedSleeveScale: Bool {
        kind == .depth
    }

    public var minTotalRawUnits: Int { baseOffsetRawUnits }
    public var maxTotalRawUnits: Int { baseOffsetRawUnits + maxRawUnits }

    /// Finest raw-unit step supported by this instrument:
    /// - Micrometer Standard: 10 (0.01 mm / 0.001")
    /// - Micrometer Vernier: 1 (0.001 mm / 0.0001")
    /// - Metric Vernier Caliper: 20 (0.02 mm — 50-division vernier)
    /// - Imperial Vernier Caliper: 10 (0.001" — 25-division vernier)
    /// - Metric Dial Caliper: 10 (0.01 mm — 1 mm/rev, 100 dial divisions)
    /// - Imperial Dial Caliper: 10 (0.001" — 0.100"/rev, 100 dial divisions)
    public var stepRawUnits: Int {
        switch kind {
        case .vernierCaliper:
            return system == .metric ? 20 : 10
        case .dialCaliper, .dialIndicator:
            return 10
        case .outside, .inside, .depth:
            return scaleType == .vernier ? 1 : 10
        }
    }

    public var rawUnitsPerRevolution: Int {
        if kind.isCaliper || kind == .dialIndicator {
            return 1_000
        }
        return system == .metric ? 500 : 250
    }

    public var rawUnitsPerThimbleDivision: Int {
        if kind == .vernierCaliper {
            return system == .metric ? 100 : 50
        }
        if kind == .dialCaliper || kind == .dialIndicator {
            return 100
        }
        return 10
    }

    public var thimbleDivisionCount: Int {
        switch kind {
        case .dialCaliper, .dialIndicator:
            return 100
        case .vernierCaliper:
            return system == .metric ? 50 : 25
        case .outside, .inside, .depth:
            return system == .metric ? 50 : 25
        }
    }

    public var decimalPlaces: Int {
        switch kind {
        case .vernierCaliper, .dialCaliper, .dialIndicator:
            return system == .metric ? 2 : 3
        case .outside, .inside, .depth:
            switch (system, scaleType) {
            case (.metric, .standard): return 2
            case (.metric, .vernier): return 3
            case (.imperial, .standard): return 3
            case (.imperial, .vernier): return 4
            }
        }
    }

    public var rangeBadge: String {
        extensionRod.rangeLabel(for: system, kind: kind)
    }

    public var resolutionBadge: String {
        switch kind {
        case .vernierCaliper:
            return system == .metric ? "0.02 mm" : "0.001\""
        case .dialCaliper, .dialIndicator:
            return system == .metric ? "0.01 mm" : "0.001\""
        case .outside, .inside, .depth:
            switch (system, scaleType) {
            case (.metric, .standard): return "0.01 mm"
            case (.metric, .vernier): return "0.001 mm"
            case (.imperial, .standard): return "0.001\""
            case (.imperial, .vernier): return "0.0001\""
            }
        }
    }

    public var instrumentTitle: String {
        let sys = system.shortName
        switch kind {
        case .vernierCaliper:
            return "\(sys) Vernier Caliper (\(rangeBadge))"
        case .dialCaliper:
            return "\(sys) Dial Caliper (\(rangeBadge))"
        case .dialIndicator:
            return "\(sys) Dial Indicator (\(rangeBadge))"
        case .outside, .inside, .depth:
            let scale = scaleType == .vernier ? "Vernier " : ""
            return "\(sys) \(scale)\(kind.displayName) Micrometer (\(rangeBadge))"
        }
    }

    public func clampAndSnap(_ rawUnits: Int) -> Int {
        let clamped = min(max(rawUnits, 0), maxRawUnits)
        if stepRawUnits == 1 {
            return clamped
        }
        let snapped = Int((Double(clamped) / Double(stepRawUnits)).rounded()) * stepRawUnits
        return min(max(snapped, 0), maxRawUnits)
    }

    public func totalRawUnits(fromHeadRawUnits headRawUnits: Int) -> Int {
        baseOffsetRawUnits + clampAndSnap(headRawUnits)
    }

    public func headRawUnits(fromTotalRawUnits totalRawUnits: Int) -> Int {
        clampAndSnap(totalRawUnits - baseOffsetRawUnits)
    }

    public func value(fromTotalRawUnits totalRawUnits: Int) -> Double {
        switch system {
        case .metric: return Double(totalRawUnits) / 1_000.0
        case .imperial: return Double(totalRawUnits) / 10_000.0
        }
    }

    public func value(fromRawUnits headRawUnits: Int) -> Double {
        value(fromTotalRawUnits: totalRawUnits(fromHeadRawUnits: headRawUnits))
    }

    public func millimeters(fromTotalRawUnits totalRawUnits: Int) -> Double {
        switch system {
        case .metric: return Double(totalRawUnits) / 1_000.0
        case .imperial: return (Double(totalRawUnits) / 10_000.0) * 25.4
        }
    }

    public func millimeters(fromRawUnits headRawUnits: Int) -> Double {
        millimeters(fromTotalRawUnits: totalRawUnits(fromHeadRawUnits: headRawUnits))
    }

    public func inches(fromTotalRawUnits totalRawUnits: Int) -> Double {
        switch system {
        case .metric: return (Double(totalRawUnits) / 1_000.0) / 25.4
        case .imperial: return Double(totalRawUnits) / 10_000.0
        }
    }

    public func inches(fromRawUnits headRawUnits: Int) -> Double {
        inches(fromTotalRawUnits: totalRawUnits(fromHeadRawUnits: headRawUnits))
    }

    public func totalRawUnits(fromMillimeters mm: Double) -> Int {
        let raw: Int
        switch system {
        case .metric:
            raw = Int((mm * 1_000.0).rounded())
        case .imperial:
            raw = Int(((mm / 25.4) * 10_000.0).rounded())
        }
        if stepRawUnits == 1 { return max(0, raw) }
        return max(0, Int((Double(raw) / Double(stepRawUnits)).rounded()) * stepRawUnits)
    }

    public func rawUnits(fromMillimeters mm: Double) -> Int {
        headRawUnits(fromTotalRawUnits: totalRawUnits(fromMillimeters: mm))
    }

    public func rawUnits(fromSystemValue value: Double) -> Int {
        let totalRaw: Int
        switch system {
        case .metric:
            totalRaw = Int((value * 1_000.0).rounded())
        case .imperial:
            totalRaw = Int((value * 10_000.0).rounded())
        }
        return headRawUnits(fromTotalRawUnits: totalRaw)
    }

    public static func bestExtensionRod(
        forMillimeters mm: Double,
        system: MeasurementSystem,
        kind: MicrometerType = .inside
    ) -> ExtensionRod {
        let totalRaw: Int
        let span: Int
        switch system {
        case .metric:
            totalRaw = Int((mm * 1_000.0).rounded())
            span = 25_000
        case .imperial:
            totalRaw = Int(((mm / 25.4) * 10_000.0).rounded())
            span = 10_000
        }

        switch kind {
        case .outside, .vernierCaliper, .dialCaliper, .dialIndicator:
            return ExtensionRod(index: 0)
        case .inside:
            let idx = max(0, min(4, (totalRaw - span) / span))
            if idx > 0 && totalRaw == (idx + 1) * span {
                return ExtensionRod(index: idx - 1)
            }
            return ExtensionRod(index: idx)
        case .depth:
            let idx = max(0, min(5, totalRaw / span))
            if idx > 0 && totalRaw == idx * span {
                return ExtensionRod(index: idx - 1)
            }
            return ExtensionRod(index: idx)
        }
    }

    public func formatTotal(totalRawUnits: Int, includeUnit: Bool = true) -> String {
        let val = value(fromTotalRawUnits: totalRawUnits)
        let numStr = String(format: "%.\(decimalPlaces)f", val)
        guard includeUnit else { return numStr }
        switch system {
        case .metric: return "\(numStr) mm"
        case .imperial: return "\(numStr)\""
        }
    }

    public func format(rawUnits headRawUnits: Int, includeUnit: Bool = true) -> String {
        formatTotal(totalRawUnits: totalRawUnits(fromHeadRawUnits: headRawUnits), includeUnit: includeUnit)
    }

    public func formatSecondary(rawUnits headRawUnits: Int) -> String {
        let total = totalRawUnits(fromHeadRawUnits: headRawUnits)
        switch system {
        case .metric:
            let inches = inches(fromTotalRawUnits: total)
            return String(format: "%.4f\"", inches)
        case .imperial:
            let mm = millimeters(fromTotalRawUnits: total)
            return String(format: "%.3f mm", mm)
        }
    }
}

public enum ComponentAccent: Sendable, Equatable {
    case baseOffset
    case sleeveMajor
    case sleeveMinor
    case thimble
    case vernier
}

public struct ReadingComponent: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let formattedValue: String
    public let accent: ComponentAccent

    public init(id: String, title: String, detail: String, formattedValue: String, accent: ComponentAccent) {
        self.id = id
        self.title = title
        self.detail = detail
        self.formattedValue = formattedValue
        self.accent = accent
    }
}

public struct ReadingBreakdown: Equatable, Sendable {
    public let spec: MicrometerSpec
    public let rawUnits: Int
    public let totalRawUnits: Int

    /// Major beam/sleeve count:
    /// - Metric Micrometer / Metric Caliper: whole millimeters
    /// - Imperial Micrometer: 0.100" marks
    /// - Imperial Caliper: whole inches (0...6)
    public let sleeveMajorCount: Int

    /// Minor beam/sleeve subdivision count:
    /// - Metric Micrometer: 0 or 1 (0.5 mm)
    /// - Imperial Micrometer: 0...3 (0.025")
    /// - Metric Calipers: 0
    /// - Imperial Vernier Caliper: 0...39 (0.025" subdivisions within the inch; tenths = minor/4, quarters = minor%4)
    /// - Imperial Dial Caliper: 0...9 (0.100" tenths within the inch)
    public let sleeveMinorCount: Int

    /// Micrometer thimble division (0...49 / 0...24), OR Dial Caliper needle division (0...99).
    public let thimbleDivision: Int

    /// Micrometer vernier line (0...9), OR Vernier Caliper coinciding vernier index (0...49 metric, 0...24 imperial).
    public let vernierDivision: Int

    public var exactThimblePosition: Double {
        if spec.kind.isCaliper || spec.kind == .dialIndicator {
            return Double(thimbleDivision)
        }
        return Double(thimbleDivision) + Double(vernierDivision) / 10.0
    }

    /// For micrometers: thimble mark aligned with vernier line.
    /// For Vernier Caliper: main beam graduation index aligned with `vernierDivision`:
    /// - Metric: `sleeveMajorCount + vernierDivision` (in mm)
    /// - Imperial: `(sleeveMajorCount * 40 + sleeveMinorCount) + 2 * vernierDivision` (in 0.025" beam ticks)
    public var coincidingThimbleMark: Int {
        if spec.kind == .vernierCaliper {
            if spec.system == .metric {
                return sleeveMajorCount + vernierDivision
            } else {
                return (sleeveMajorCount * 40 + sleeveMinorCount) + 2 * vernierDivision
            }
        }
        return (thimbleDivision + vernierDivision) % spec.thimbleDivisionCount
    }

    public var normalizedOpening: Double {
        Double(rawUnits) / Double(spec.maxRawUnits)
    }

    public var totalRevolutions: Double {
        Double(rawUnits) / Double(spec.rawUnitsPerRevolution)
    }

    public let components: [ReadingComponent]
    public let formattedTotal: String
    public let formattedNumberOnly: String
    public let formattedSecondary: String

    public init(spec: MicrometerSpec, rawUnits: Int) {
        let validRaw = spec.clampAndSnap(rawUnits)
        let totalRaw = spec.totalRawUnits(fromHeadRawUnits: validRaw)
        self.spec = spec
        self.rawUnits = validRaw
        self.totalRawUnits = totalRaw

        let places = spec.decimalPlaces
        var items: [ReadingComponent] = []

        switch spec.kind {
        case .vernierCaliper:
            if spec.system == .metric {
                let wholeMm = validRaw / 1_000
                let vIdx = (validRaw % 1_000) / 20 // 0...49 (0.02 mm each)
                self.sleeveMajorCount = wholeMm
                self.sleeveMinorCount = 0
                self.thimbleDivision = 0
                self.vernierDivision = vIdx

                let alignedBeamMm = wholeMm + vIdx
                items = [
                    ReadingComponent(
                        id: "major",
                        title: "Main Beam (1 mm)",
                        detail: "0-mark past \(wholeMm) mm",
                        formattedValue: String(format: "%.2f mm", Double(wholeMm)),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "vernier",
                        title: "Vernier Scale (0.02 mm)",
                        detail: "Div \(vIdx) (\(String(format: "%.2f", Double(vIdx) * 0.02))) ↔ \(alignedBeamMm) mm",
                        formattedValue: String(format: "%.2f mm", Double(vIdx) * 0.02),
                        accent: .vernier
                    )
                ]
            } else {
                // Imperial Vernier Caliper: 0.001" resolution (25 vernier divs spanning 49 × 0.025" = 1.225")
                let wholeInches = validRaw / 10_000
                let remInch = validRaw % 10_000
                let tenths = remInch / 1_000
                let remTenth = remInch % 1_000
                let quarters = remTenth / 250
                let vIdx = (remTenth % 250) / 10 // 0...24 (0.001" each)

                self.sleeveMajorCount = wholeInches
                self.sleeveMinorCount = tenths * 4 + quarters
                self.thimbleDivision = 0
                self.vernierDivision = vIdx

                items = [
                    ReadingComponent(
                        id: "major",
                        title: "Main Beam (1.000\")",
                        detail: "\(wholeInches) × 1.000\"",
                        formattedValue: String(format: "%.3f\"", Double(wholeInches)),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "minor-tenth",
                        title: "Beam Tenths (0.100\")",
                        detail: "\(tenths) × 0.100\"",
                        formattedValue: String(format: "%.3f\"", Double(tenths) * 0.1),
                        accent: .sleeveMinor
                    ),
                    ReadingComponent(
                        id: "minor-qtr",
                        title: "Beam Sub (0.025\")",
                        detail: "\(quarters) × 0.025\"",
                        formattedValue: String(format: "%.3f\"", Double(quarters) * 0.025),
                        accent: .thimble
                    ),
                    ReadingComponent(
                        id: "vernier",
                        title: "Vernier Scale (0.001\")",
                        detail: "Line \(vIdx) × 0.001\"",
                        formattedValue: String(format: "%.3f\"", Double(vIdx) * 0.001),
                        accent: .vernier
                    )
                ]
            }

        case .dialCaliper:
            if spec.system == .metric {
                // Metric Dial Caliper: 1 mm per dial revolution, 100 divisions of 0.01 mm
                let wholeMm = validRaw / 1_000
                let dialDiv = (validRaw % 1_000) / 10 // 0...99 (0.01 mm each)
                self.sleeveMajorCount = wholeMm
                self.sleeveMinorCount = 0
                self.thimbleDivision = dialDiv
                self.vernierDivision = 0

                items = [
                    ReadingComponent(
                        id: "major",
                        title: "Main Beam (1 mm)",
                        detail: "Edge past \(wholeMm) mm",
                        formattedValue: String(format: "%.2f mm", Double(wholeMm)),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "dial",
                        title: "Dial Needle (0.01 mm)",
                        detail: "Needle at \(dialDiv) × 0.01 mm",
                        formattedValue: String(format: "%.2f mm", Double(dialDiv) * 0.01),
                        accent: .vernier
                    )
                ]
            } else {
                // Imperial Dial Caliper: 0.100" per dial revolution, 100 divisions of 0.001"
                let wholeInches = validRaw / 10_000
                let remInch = validRaw % 10_000
                let tenths = remInch / 1_000
                let dialDiv = (remInch % 1_000) / 10 // 0...99 (0.001" each)

                self.sleeveMajorCount = wholeInches
                self.sleeveMinorCount = tenths
                self.thimbleDivision = dialDiv
                self.vernierDivision = 0

                items = [
                    ReadingComponent(
                        id: "major",
                        title: "Main Beam (1.000\")",
                        detail: "\(wholeInches) × 1.000\"",
                        formattedValue: String(format: "%.3f\"", Double(wholeInches)),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "minor",
                        title: "Beam Tenths (0.100\")",
                        detail: "\(tenths) × 0.100\"",
                        formattedValue: String(format: "%.3f\"", Double(tenths) * 0.1),
                        accent: .sleeveMinor
                    ),
                    ReadingComponent(
                        id: "dial",
                        title: "Dial Needle (0.001\")",
                        detail: "Needle at \(dialDiv) × 0.001\"",
                        formattedValue: String(format: "%.3f\"", Double(dialDiv) * 0.001),
                        accent: .vernier
                    )
                ]
            }

        case .dialIndicator:
            let revCount = validRaw / 1_000
            let dialDiv = (validRaw % 1_000) / 10
            self.sleeveMajorCount = revCount
            self.sleeveMinorCount = 0
            self.thimbleDivision = dialDiv
            self.vernierDivision = 0

            if spec.system == .metric {
                items = [
                    ReadingComponent(
                        id: "rev",
                        title: "Rev Counter (1.00 mm)",
                        detail: "\(revCount) full rev × 1.00 mm",
                        formattedValue: String(format: "%.2f mm", Double(revCount)),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "dial",
                        title: "Main Dial (0.01 mm)",
                        detail: "Hand at \(dialDiv) × 0.01 mm",
                        formattedValue: String(format: "%.2f mm", Double(dialDiv) * 0.01),
                        accent: .vernier
                    )
                ]
            } else {
                items = [
                    ReadingComponent(
                        id: "rev",
                        title: "Rev Counter (0.100\")",
                        detail: "\(revCount) full rev × 0.100\"",
                        formattedValue: String(format: "%.3f\"", Double(revCount) * 0.1),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "dial",
                        title: "Main Dial (0.001\")",
                        detail: "Hand at \(dialDiv) × 0.001\"",
                        formattedValue: String(format: "%.3f\"", Double(dialDiv) * 0.001),
                        accent: .vernier
                    )
                ]
            }

        case .outside, .inside, .depth:
            if spec.kind == .inside {
                let offsetVal = spec.value(fromTotalRawUnits: spec.baseOffsetRawUnits)
                let unit = spec.system == .metric ? " mm" : "\""
                let rodDetail: String
                if spec.extensionRod.index == 0 {
                    rodDetail = "Micrometer head minimum"
                } else {
                    let headMin = spec.system == .metric ? "25 mm" : "1\""
                    rodDetail = "Head (\(headMin)) \(spec.extensionRod.shortStamp(for: spec.system, kind: .inside)) rod"
                }
                items.append(
                    ReadingComponent(
                        id: "base",
                        title: "Base Head + Rod",
                        detail: rodDetail,
                        formattedValue: String(format: "%.\(places)f\(unit)", offsetVal),
                        accent: .baseOffset
                    )
                )
            } else if spec.kind == .depth {
                let offsetVal = spec.value(fromTotalRawUnits: spec.baseOffsetRawUnits)
                let unit = spec.system == .metric ? " mm" : "\""
                let rodDetail = "Rod #\(spec.extensionRod.index + 1) (\(spec.rangeBadge))"
                items.append(
                    ReadingComponent(
                        id: "base",
                        title: "Depth Rod Offset",
                        detail: rodDetail,
                        formattedValue: String(format: "%.\(places)f\(unit)", offsetVal),
                        accent: .baseOffset
                    )
                )
            }

            let coveredHint = spec.kind == .depth ? " covered" : ""

            switch spec.system {
            case .metric:
                let halfMmTotal = validRaw / 500
                let wholeMm = halfMmTotal / 2
                let halfMm = halfMmTotal % 2
                let rem = validRaw % 500
                let thimble = rem / 10
                let vernier = spec.scaleType == .vernier ? (rem % 10) : 0

                self.sleeveMajorCount = wholeMm
                self.sleeveMinorCount = halfMm
                self.thimbleDivision = thimble
                self.vernierDivision = vernier

                items.append(contentsOf: [
                    ReadingComponent(
                        id: "major",
                        title: spec.kind == .depth ? "Sleeve Covered (1 mm)" : "Sleeve Main (1 mm)",
                        detail: "\(wholeMm) × 1.0 mm\(coveredHint)",
                        formattedValue: String(format: "%.\(places)f mm", Double(wholeMm)),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "minor",
                        title: "Sleeve Half (0.5 mm)",
                        detail: halfMm == 1
                            ? (spec.kind == .depth ? "Covered (+0.5 mm)" : "Visible (+0.5 mm)")
                            : (spec.kind == .depth ? "Still exposed" : "Not visible"),
                        formattedValue: String(format: "%.\(places)f mm", Double(halfMm) * 0.5),
                        accent: .sleeveMinor
                    ),
                    ReadingComponent(
                        id: "thimble",
                        title: "Thimble (0.01 mm)",
                        detail: "\(thimble) × 0.01 mm",
                        formattedValue: String(format: "%.\(places)f mm", Double(thimble) * 0.01),
                        accent: .thimble
                    )
                ])
                if spec.scaleType == .vernier {
                    let coinciding = (thimble + vernier) % 50
                    items.append(
                        ReadingComponent(
                            id: "vernier",
                            title: "Vernier (0.001 mm)",
                            detail: "Line \(vernier) ↔ Thimble \(coinciding)",
                            formattedValue: String(format: "%.3f mm", Double(vernier) * 0.001),
                            accent: .vernier
                        )
                    )
                }

            case .imperial:
                let majorTenths = validRaw / 1_000
                let remAfterTenth = validRaw % 1_000
                let minorQuarters = remAfterTenth / 250
                let remAfterQuarter = remAfterTenth % 250
                let thimble = remAfterQuarter / 10
                let vernier = spec.scaleType == .vernier ? (remAfterQuarter % 10) : 0

                self.sleeveMajorCount = majorTenths
                self.sleeveMinorCount = minorQuarters
                self.thimbleDivision = thimble
                self.vernierDivision = vernier

                items.append(contentsOf: [
                    ReadingComponent(
                        id: "major",
                        title: spec.kind == .depth ? "Sleeve Covered (0.100\")" : "Sleeve Major (0.100\")",
                        detail: "\(majorTenths) × 0.100\"\(coveredHint)",
                        formattedValue: String(format: "%.\(places)f\"", Double(majorTenths) * 0.1),
                        accent: .sleeveMajor
                    ),
                    ReadingComponent(
                        id: "minor",
                        title: "Sleeve Sub (0.025\")",
                        detail: "\(minorQuarters) × 0.025\"\(coveredHint)",
                        formattedValue: String(format: "%.\(places)f\"", Double(minorQuarters) * 0.025),
                        accent: .sleeveMinor
                    ),
                    ReadingComponent(
                        id: "thimble",
                        title: "Thimble (0.001\")",
                        detail: "\(thimble) × 0.001\"",
                        formattedValue: String(format: "%.\(places)f\"", Double(thimble) * 0.001),
                        accent: .thimble
                    )
                ])
                if spec.scaleType == .vernier {
                    let coinciding = (thimble + vernier) % 25
                    items.append(
                        ReadingComponent(
                            id: "vernier",
                            title: "Vernier (0.0001\")",
                            detail: "Line \(vernier) ↔ Thimble \(coinciding)",
                            formattedValue: String(format: "%.4f\"", Double(vernier) * 0.0001),
                            accent: .vernier
                        )
                    )
                }
            }
        }

        self.components = items
        self.formattedTotal = spec.formatTotal(totalRawUnits: totalRaw, includeUnit: true)
        self.formattedNumberOnly = spec.formatTotal(totalRawUnits: totalRaw, includeUnit: false)
        self.formattedSecondary = spec.formatSecondary(rawUnits: validRaw)
    }

    public static func vernierLineOffset(line n: Int) -> Double {
        Double(n) * 0.9
    }

    /// Position in system units (mm or inches) of vernier mark `k` on a Vernier Caliper.
    /// - Metric: `value + k * 0.98 mm` (50 divisions spanning 49 mm)
    /// - Imperial: `value + k * 0.049 in` (25 divisions spanning 1.225" = 49 × 0.025")
    public func caliperVernierMarkPosition(index k: Int) -> Double {
        let baseVal = spec.value(fromTotalRawUnits: totalRawUnits)
        if spec.system == .metric {
            return baseVal + Double(k) * 0.98
        } else {
            return baseVal + Double(k) * 0.049
        }
    }

    public func thimbleMarkOffset(mark: Int) -> Double {
        let count = Double(spec.thimbleDivisionCount)
        var delta = Double(mark) - exactThimblePosition
        while delta > count / 2.0 { delta -= count }
        while delta < -count / 2.0 { delta += count }
        return delta
    }
}

public enum WorkpieceMaterial: String, Sendable, Equatable {
    case steel
    case brass
    case copper
    case ceramic
    case anodizedAluminum
}

public struct Workpiece: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let thicknessMm: Double
    public let material: WorkpieceMaterial
    public let kind: MicrometerType
    public let isMystery: Bool

    public init(
        id: String,
        name: String,
        thicknessMm: Double,
        material: WorkpieceMaterial,
        kind: MicrometerType = .outside,
        isMystery: Bool = false
    ) {
        self.id = id
        self.name = name
        self.thicknessMm = thicknessMm
        self.material = material
        self.kind = kind
        self.isMystery = isMystery
    }

    public static let outsidePresets: [Workpiece] = [
        Workpiece(id: "gage-10", name: "10 mm Gage Block", thicknessMm: 10.000, material: .ceramic, kind: .outside),
        Workpiece(id: "dowel-quarter", name: "1/4\" Steel Dowel Pin", thicknessMm: 6.350, material: .steel, kind: .outside),
        Workpiece(id: "bearing-half", name: "1/2\" Precision Roller", thicknessMm: 12.700, material: .steel, kind: .outside),
        Workpiece(id: "brass-spacer", name: "Brass Spacer Ring", thicknessMm: 15.875, material: .brass, kind: .outside),
        Workpiece(id: "copper-bus", name: "Copper Bar Stock", thicknessMm: 8.437, material: .copper, kind: .outside),
        Workpiece(id: "alu-plate", name: "Anodized Shim Plate", thicknessMm: 18.642, material: .anodizedAluminum, kind: .outside)
    ]

    public static let insidePresets: [Workpiece] = [
        Workpiece(id: "ring-38", name: "38 mm Master Ring Gage", thicknessMm: 38.000, material: .ceramic, kind: .inside),
        Workpiece(id: "bore-42", name: "42.735 mm Bearing Housing", thicknessMm: 42.735, material: .steel, kind: .inside),
        Workpiece(id: "bore-63", name: "2.5\" Hydraulic Cylinder Bore", thicknessMm: 63.500, material: .steel, kind: .inside),
        Workpiece(id: "bore-88", name: "88.420 mm Bronze Bushing Bore", thicknessMm: 88.420, material: .brass, kind: .inside),
        Workpiece(id: "bore-114", name: "4.5\" Pump Casing Bore", thicknessMm: 114.300, material: .anodizedAluminum, kind: .inside),
        Workpiece(id: "bore-136", name: "136.842 mm Engine Liner Bore", thicknessMm: 136.842, material: .copper, kind: .inside)
    ]

    public static let depthPresets: [Workpiece] = [
        Workpiece(id: "step-12", name: "12.500 mm Precision Step Block", thicknessMm: 12.500, material: .ceramic, kind: .depth),
        Workpiece(id: "cbore-18", name: "18.742 mm Blind Counterbore", thicknessMm: 18.742, material: .steel, kind: .depth),
        Workpiece(id: "slot-34", name: "1-3/8\" Machined Keyway Slot", thicknessMm: 34.925, material: .steel, kind: .depth),
        Workpiece(id: "pocket-63", name: "2.5\" Mold Cavity Pocket", thicknessMm: 63.500, material: .brass, kind: .depth),
        Workpiece(id: "manifold-88", name: "3.5\" Valve Manifold Bore", thicknessMm: 88.900, material: .anodizedAluminum, kind: .depth),
        Workpiece(id: "blind-118", name: "118.435 mm Deep Blind Hole", thicknessMm: 118.435, material: .copper, kind: .depth)
    ]

    public static func caliperPresets(for kind: MicrometerType) -> [Workpiece] {
        [
            Workpiece(id: "cal-25", name: "1\" (25.40 mm) 1-2-3 Block", thicknessMm: 25.400, material: .steel, kind: kind),
            Workpiece(id: "cal-38", name: "38.64 mm Brass Coupling", thicknessMm: 38.640, material: .brass, kind: kind),
            Workpiece(id: "cal-50", name: "2\" (50.80 mm) Gage Block", thicknessMm: 50.800, material: .ceramic, kind: kind),
            Workpiece(id: "cal-76", name: "3\" (76.20 mm) Aluminum Bar", thicknessMm: 76.200, material: .anodizedAluminum, kind: kind),
            Workpiece(id: "cal-94", name: "94.36 mm Copper Busbar", thicknessMm: 94.360, material: .copper, kind: kind),
            Workpiece(id: "cal-118", name: "118.72 mm Machined Flange", thicknessMm: 118.720, material: .steel, kind: kind)
        ]
    }

    public static let dialIndicatorPresets: [Workpiece] = [
        Workpiece(id: "ind-125", name: "1.25 mm Precision Shim", thicknessMm: 1.250, material: .steel, kind: .dialIndicator),
        Workpiece(id: "ind-254", name: "0.100\" (2.54 mm) Master Block", thicknessMm: 2.540, material: .ceramic, kind: .dialIndicator),
        Workpiece(id: "ind-368", name: "3.68 mm Machined Step", thicknessMm: 3.680, material: .brass, kind: .dialIndicator),
        Workpiece(id: "ind-500", name: "5.00 mm Ceramic Gage Block", thicknessMm: 5.000, material: .ceramic, kind: .dialIndicator),
        Workpiece(id: "ind-635", name: "1/4\" (6.35 mm) Parallels Step", thicknessMm: 6.350, material: .anodizedAluminum, kind: .dialIndicator),
        Workpiece(id: "ind-842", name: "8.42 mm Cam Lobe Lift", thicknessMm: 8.420, material: .copper, kind: .dialIndicator)
    ]

    public static var presets: [Workpiece] { outsidePresets }

    public static func presets(for kind: MicrometerType) -> [Workpiece] {
        switch kind {
        case .outside: return outsidePresets
        case .inside: return insidePresets
        case .depth: return depthPresets
        case .vernierCaliper, .dialCaliper: return caliperPresets(for: kind)
        case .dialIndicator: return dialIndicatorPresets
        }
    }

    public static func randomMystery(for spec: MicrometerSpec) -> Workpiece {
        let minHead = Int(Double(spec.maxRawUnits) * 0.08)
        let maxHead = Int(Double(spec.maxRawUnits) * 0.85)
        let headRaw = spec.clampAndSnap(Int.random(in: minHead...maxHead))
        let mm = spec.millimeters(fromRawUnits: headRaw)
        let materials: [WorkpieceMaterial] = [.steel, .brass, .copper, .anodizedAluminum]
        let name: String
        switch spec.kind {
        case .outside, .vernierCaliper, .dialCaliper: name = "Mystery Machined Part"
        case .inside: name = "Mystery Machined Bore"
        case .depth: name = "Mystery Blind Hole / Step"
        case .dialIndicator: name = "Mystery Gage Step / Lift"
        }
        return Workpiece(
            id: "mystery-\(UUID().uuidString.prefix(6))",
            name: name,
            thicknessMm: mm,
            material: materials.randomElement() ?? .steel,
            kind: spec.kind,
            isMystery: true
        )
    }
}

public enum PracticeModeKind: String, CaseIterable, Identifiable, Sendable {
    case readScale = "Read Scale"
    case dialTarget = "Dial Target"

    public var id: String { rawValue }
}

public struct QuizEvaluation: Equatable, Sendable {
    public let isCorrect: Bool
    public let expectedRawUnits: Int
    public let userRawUnits: Int?
    public let errorRawUnits: Int?
    public let message: String

    public init(
        isCorrect: Bool,
        expectedRawUnits: Int,
        userRawUnits: Int?,
        errorRawUnits: Int?,
        message: String
    ) {
        self.isCorrect = isCorrect
        self.expectedRawUnits = expectedRawUnits
        self.userRawUnits = userRawUnits
        self.errorRawUnits = errorRawUnits
        self.message = message
    }

    public static func evaluate(
        userInput: String,
        expectedRawUnits: Int,
        spec: MicrometerSpec
    ) -> QuizEvaluation {
        let expectedTotal = spec.totalRawUnits(fromHeadRawUnits: expectedRawUnits)
        let cleaned = userInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "mm", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "in", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let parsed = Double(cleaned) else {
            return QuizEvaluation(
                isCorrect: false,
                expectedRawUnits: expectedRawUnits,
                userRawUnits: nil,
                errorRawUnits: nil,
                message: "Enter a valid number (for example: \(spec.formatTotal(totalRawUnits: expectedTotal, includeUnit: false)))."
            )
        }

        let multiplier = spec.system == .metric ? 1_000.0 : 10_000.0
        let userTotalRaw = Int((parsed * multiplier).rounded())
        let diff = userTotalRaw - expectedTotal

        let isCorrect = abs(diff) == 0
        if isCorrect {
            return QuizEvaluation(
                isCorrect: true,
                expectedRawUnits: expectedRawUnits,
                userRawUnits: userTotalRaw,
                errorRawUnits: 0,
                message: "Spot on! Exact reading: \(spec.formatTotal(totalRawUnits: expectedTotal))."
            )
        } else {
            let sign = diff > 0 ? "+" : "−"
            let absDiffVal = Double(abs(diff)) / multiplier
            let diffStr = String(format: "%.\(spec.decimalPlaces)f", absDiffVal)
            let unit = spec.system == .metric ? "mm" : "\""
            return QuizEvaluation(
                isCorrect: false,
                expectedRawUnits: expectedRawUnits,
                userRawUnits: userTotalRaw,
                errorRawUnits: diff,
                message: "Off by \(sign)\(diffStr) \(unit). Actual reading is \(spec.formatTotal(totalRawUnits: expectedTotal))."
            )
        }
    }
}
