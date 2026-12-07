import Foundation

public enum MicrometerType: String, CaseIterable, Identifiable, Sendable {
    case outside
    case inside

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .outside: return "Outside"
        case .inside: return "Inside"
        }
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

/// Interchangeable extension rod option for tubular inside micrometers.
/// `rodIndex == 0` is the bare micrometer head (25–50 mm or 1–2").
/// Each increment adds 25 mm (metric) or 1.000" (imperial).
public struct ExtensionRod: Identifiable, Hashable, Sendable {
    public let index: Int

    public var id: Int { index }

    public init(index: Int) {
        self.index = max(0, min(index, 4))
    }

    public static let allOptions: [ExtensionRod] = (0...4).map(ExtensionRod.init)

    /// Total base offset in raw units (head minimum length + extension rod length).
    /// - Metric: Head = 25 mm (25,000 raw), each rod adds 25 mm -> 25, 50, 75, 100, 125 mm
    /// - Imperial: Head = 1" (10,000 raw), each rod adds 1" -> 1, 2, 3, 4, 5 in
    public func baseOffsetRawUnits(for system: MeasurementSystem) -> Int {
        switch system {
        case .metric: return (index + 1) * 25_000
        case .imperial: return (index + 1) * 10_000
        }
    }

    /// Extension rod length alone (excluding base head) in raw units.
    public func rodLengthRawUnits(for system: MeasurementSystem) -> Int {
        switch system {
        case .metric: return index * 25_000
        case .imperial: return index * 10_000
        }
    }

    public func rangeLabel(for system: MeasurementSystem) -> String {
        switch system {
        case .metric:
            let start = (index + 1) * 25
            let end = start + 25
            return "\(start)–\(end) mm"
        case .imperial:
            let start = index + 1
            let end = start + 1
            return "\(start)–\(end)\""
        }
    }

    public func rodName(for system: MeasurementSystem) -> String {
        if index == 0 {
            return "Head Only (\(rangeLabel(for: system)))"
        }
        switch system {
        case .metric:
            return "+\(index * 25) mm Rod (\(rangeLabel(for: system)))"
        case .imperial:
            return "+\(index)\" Rod (\(rangeLabel(for: system)))"
        }
    }

    public func shortStamp(for system: MeasurementSystem) -> String {
        if index == 0 { return "HEAD" }
        switch system {
        case .metric: return "+\(index * 25) mm"
        case .imperial: return "+\(index)\""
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
        scaleType: ScaleType,
        extensionRod: ExtensionRod = ExtensionRod(index: 0)
    ) {
        self.kind = kind
        self.system = system
        self.scaleType = scaleType
        self.extensionRod = extensionRod
    }

    /// Travel range of the micrometer screw head in raw units:
    /// - Metric: 25,000 raw units (25.000 mm, 1 raw unit = 0.001 mm)
    /// - Imperial: 10,000 raw units (1.0000 in, 1 raw unit = 0.0001 in)
    public var maxRawUnits: Int {
        switch system {
        case .metric: return 25_000
        case .imperial: return 10_000
        }
    }

    /// Base offset added to the head reading:
    /// - Outside: 0
    /// - Inside: head minimum length + extension rod length (e.g., 25–125 mm or 1–5 in)
    public var baseOffsetRawUnits: Int {
        switch kind {
        case .outside: return 0
        case .inside: return extensionRod.baseOffsetRawUnits(for: system)
        }
    }

    /// Minimum total measurable dimension in raw units.
    public var minTotalRawUnits: Int { baseOffsetRawUnits }

    /// Maximum total measurable dimension in raw units.
    public var maxTotalRawUnits: Int { baseOffsetRawUnits + maxRawUnits }

    /// Finest raw-unit step supported by this instrument.
    /// Standard: 10 raw units (0.01 mm or 0.001 in)
    /// Vernier: 1 raw unit (0.001 mm or 0.0001 in)
    public var stepRawUnits: Int {
        switch scaleType {
        case .standard: return 10
        case .vernier: return 1
        }
    }

    /// Raw units per full thimble revolution (pitch):
    /// - Metric: 0.50 mm = 500 raw units
    /// - Imperial: 0.025 in = 250 raw units
    public var rawUnitsPerRevolution: Int {
        switch system {
        case .metric: return 500
        case .imperial: return 250
        }
    }

    /// Number of graduation divisions around the thimble circumference.
    /// - Metric: 50 divisions (0.01 mm each)
    /// - Imperial: 25 divisions (0.001 in each)
    public var thimbleDivisionCount: Int {
        switch system {
        case .metric: return 50
        case .imperial: return 25
        }
    }

    /// Raw units per single thimble graduation division (always 10).
    public var rawUnitsPerThimbleDivision: Int { 10 }

    /// Decimal places for display formatting.
    public var decimalPlaces: Int {
        switch (system, scaleType) {
        case (.metric, .standard): return 2
        case (.metric, .vernier): return 3
        case (.imperial, .standard): return 3
        case (.imperial, .vernier): return 4
        }
    }

    /// Range engraving text shown on the instrument body.
    public var rangeBadge: String {
        switch kind {
        case .outside:
            switch system {
            case .metric: return "0–25 mm"
            case .imperial: return "0–1\""
            }
        case .inside:
            return extensionRod.rangeLabel(for: system)
        }
    }

    /// Resolution engraving text shown on the instrument body.
    public var resolutionBadge: String {
        switch (system, scaleType) {
        case (.metric, .standard): return "0.01 mm"
        case (.metric, .vernier): return "0.001 mm"
        case (.imperial, .standard): return "0.001\""
        case (.imperial, .vernier): return "0.0001\""
        }
    }

    /// Full title of the selected instrument.
    public var instrumentTitle: String {
        let sys = system.shortName
        let scale = scaleType == .vernier ? "Vernier " : ""
        let kindStr = kind == .outside ? "Outside" : "Inside"
        return "\(sys) \(scale)\(kindStr) Micrometer (\(rangeBadge))"
    }

    /// Clamps and snaps a head-travel raw unit value to `[0, maxRawUnits]`.
    public func clampAndSnap(_ rawUnits: Int) -> Int {
        let clamped = min(max(rawUnits, 0), maxRawUnits)
        if stepRawUnits == 1 {
            return clamped
        }
        let snapped = Int((Double(clamped) / Double(stepRawUnits)).rounded()) * stepRawUnits
        return min(max(snapped, 0), maxRawUnits)
    }

    /// Converts head travel raw units into total measurement raw units (adding base + rod for inside micrometers).
    public func totalRawUnits(fromHeadRawUnits headRawUnits: Int) -> Int {
        baseOffsetRawUnits + clampAndSnap(headRawUnits)
    }

    /// Converts a total dimension raw unit value into head travel raw units, clamped to `[0, maxRawUnits]`.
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

    /// Converts a physical length in millimeters into total raw units (unclamped to head range, snapped to resolution).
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

    /// Converts a physical length in millimeters into clamped head-travel raw units.
    public func rawUnits(fromMillimeters mm: Double) -> Int {
        headRawUnits(fromTotalRawUnits: totalRawUnits(fromMillimeters: mm))
    }

    /// Converts a user-entered system value (mm or in) into head-travel raw units.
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

    /// Selects the best extension rod for an inside micrometer to measure a given millimeter diameter.
    public static func bestExtensionRod(forMillimeters mm: Double, system: MeasurementSystem) -> ExtensionRod {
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
        // Range for rod i is [(i+1)*span, (i+2)*span].
        let idx = max(0, min(4, (totalRaw - span) / span))
        // If exactly at upper boundary of previous rod (e.g. 50.000 mm -> rod 0 covers 25..50), keep previous rod if valid
        if idx > 0 && totalRaw == (idx + 1) * span {
            return ExtensionRod(index: idx - 1)
        }
        return ExtensionRod(index: idx)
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
    /// Head screw travel in raw units (`0...25_000` metric, `0...10_000` imperial).
    public let rawUnits: Int
    /// Total reading in raw units (`baseOffsetRawUnits + rawUnits`).
    public let totalRawUnits: Int

    /// Sleeve major division count:
    /// - Metric: whole millimeters (0...25)
    /// - Imperial: 0.100" marks (0...10)
    public let sleeveMajorCount: Int

    /// Sleeve minor subdivision count after major mark:
    /// - Metric: 0 or 1 (representing 0.0 or 0.5 mm)
    /// - Imperial: 0, 1, 2, or 3 (representing 0.000", 0.025", 0.050", 0.075")
    public let sleeveMinorCount: Int

    /// Integer thimble graduation division at or just below the datum line:
    /// - Metric: 0...49
    /// - Imperial: 0...24
    public let thimbleDivision: Int

    /// Vernier alignment digit (0...9). Always 0 in standard mode.
    public let vernierDivision: Int

    /// Continuous thimble position in graduation divisions (0.0 ..< thimbleDivisionCount).
    public var exactThimblePosition: Double {
        Double(thimbleDivision) + Double(vernierDivision) / 10.0
    }

    /// Which thimble mark aligns exactly with vernier line `vernierDivision`.
    public var coincidingThimbleMark: Int {
        (thimbleDivision + vernierDivision) % spec.thimbleDivisionCount
    }

    /// Fractional head travel from 0.0 to 1.0.
    public var normalizedOpening: Double {
        Double(rawUnits) / Double(spec.maxRawUnits)
    }

    /// Total revolution count (continuous), useful for animating knurling rotation.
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

        // For inside micrometers, include Base Head + Extension Rod offset first!
        if spec.kind == .inside {
            let offsetVal = spec.value(fromTotalRawUnits: spec.baseOffsetRawUnits)
            let unit = spec.system == .metric ? " mm" : "\""
            let rodDetail: String
            if spec.extensionRod.index == 0 {
                rodDetail = "Micrometer head minimum"
            } else {
                let headMin = spec.system == .metric ? "25 mm" : "1\""
                rodDetail = "Head (\(headMin)) \(spec.extensionRod.shortStamp(for: spec.system)) rod"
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
        }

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
                    title: "Sleeve Main (1 mm)",
                    detail: "\(wholeMm) × 1.0 mm",
                    formattedValue: String(format: "%.\(places)f mm", Double(wholeMm)),
                    accent: .sleeveMajor
                ),
                ReadingComponent(
                    id: "minor",
                    title: "Sleeve Half (0.5 mm)",
                    detail: halfMm == 1 ? "Visible (+0.5 mm)" : "Not visible",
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
                    title: "Sleeve Major (0.100\")",
                    detail: "\(majorTenths) × 0.100\"",
                    formattedValue: String(format: "%.\(places)f\"", Double(majorTenths) * 0.1),
                    accent: .sleeveMajor
                ),
                ReadingComponent(
                    id: "minor",
                    title: "Sleeve Sub (0.025\")",
                    detail: "\(minorQuarters) × 0.025\"",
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

        self.components = items
        self.formattedTotal = spec.formatTotal(totalRawUnits: totalRaw, includeUnit: true)
        self.formattedNumberOnly = spec.formatTotal(totalRawUnits: totalRaw, includeUnit: false)
        self.formattedSecondary = spec.formatSecondary(rawUnits: validRaw)
    }

    /// Exact vertical offset (in thimble-division units above datum line) of vernier line `n` (0...10).
    /// 10 vernier divisions span 9 thimble divisions => 0.9 thimble divisions per vernier line.
    public static func vernierLineOffset(line n: Int) -> Double {
        Double(n) * 0.9
    }

    /// Signed shortest distance (in thimble-division units) from datum line to thimble mark `mark`.
    /// Positive means above the datum line, negative means below.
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

    public static var presets: [Workpiece] { outsidePresets }

    public static func presets(for kind: MicrometerType) -> [Workpiece] {
        switch kind {
        case .outside: return outsidePresets
        case .inside: return insidePresets
        }
    }

    public static func randomMystery(for spec: MicrometerSpec) -> Workpiece {
        let minHead = Int(Double(spec.maxRawUnits) * 0.12)
        let maxHead = Int(Double(spec.maxRawUnits) * 0.88)
        let headRaw = spec.clampAndSnap(Int.random(in: minHead...maxHead))
        let mm = spec.millimeters(fromRawUnits: headRaw)
        let materials: [WorkpieceMaterial] = [.steel, .brass, .copper, .anodizedAluminum]
        return Workpiece(
            id: "mystery-\(UUID().uuidString.prefix(6))",
            name: spec.kind == .outside ? "Mystery Machined Part" : "Mystery Machined Bore",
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
    /// Expected head-travel raw units.
    public let expectedRawUnits: Int
    /// User's entered total raw units (nil if invalid number).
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
