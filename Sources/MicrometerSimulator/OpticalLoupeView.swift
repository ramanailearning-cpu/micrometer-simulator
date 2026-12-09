import MicrometerCore
import SwiftUI

struct OpticalLoupeView: View {
    @Bindable var viewModel: MicrometerViewModel
    @State private var lastDragY: CGFloat? = nil

    var body: some View {
        let breakdown = viewModel.breakdown
        let showGuides = viewModel.showAlignmentGuides && !viewModel.effectiveReadoutHidden

        ZStack {
            Canvas { context, size in
                let junctionX = size.width * 0.57
                let spec = breakdown.spec

                // Background satin metallic surfaces (sleeve on left, beveled thimble on right)
                let sleeveBg = CGRect(x: 0, y: 0, width: junctionX, height: size.height)
                context.fill(
                    Path(sleeveBg),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 0.80, green: 0.82, blue: 0.85),
                            Color(red: 0.95, green: 0.96, blue: 0.97),
                            Color(red: 0.89, green: 0.90, blue: 0.92),
                            Color(red: 0.72, green: 0.74, blue: 0.77)
                        ]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                let thimbleBg = CGRect(x: junctionX, y: 0, width: size.width - junctionX, height: size.height)
                context.fill(
                    Path(thimbleBg),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 0.74, green: 0.76, blue: 0.80),
                            Color(red: 0.92, green: 0.93, blue: 0.95),
                            Color(red: 0.84, green: 0.86, blue: 0.89),
                            Color(red: 0.64, green: 0.66, blue: 0.70)
                        ]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                // Soft bevel shadow along the junction
                let shadowRect = CGRect(x: junctionX - 6, y: 0, width: 6, height: size.height)
                context.fill(
                    Path(shadowRect),
                    with: .linearGradient(
                        Gradient(colors: [.clear, .black.opacity(0.20)]),
                        startPoint: CGPoint(x: junctionX - 6, y: 0),
                        endPoint: CGPoint(x: junctionX, y: 0)
                    )
                )

                let datumY: CGFloat = spec.scaleType == .vernier ? size.height * 0.70 : size.height * 0.50
                let pxPerThimbleDiv: CGFloat = spec.scaleType == .vernier
                    ? (size.height * 0.60) / 9.2
                    : (size.height / 12.5)

                // Draw sleeve ticks + vernier lines clipped to sleeve area
                context.drawLayer { sleeveLayer in
                    sleeveLayer.clip(to: Path(CGRect(x: 0, y: 0, width: junctionX, height: size.height)))
                    drawMagnifiedSleeve(
                        in: &sleeveLayer,
                        size: size,
                        junctionX: junctionX,
                        datumY: datumY,
                        pxPerThimbleDiv: pxPerThimbleDiv,
                        breakdown: breakdown,
                        showGuides: showGuides
                    )
                }

                // Draw thimble bevel edge seam
                let seam = Path { p in
                    p.move(to: CGPoint(x: junctionX, y: 0))
                    p.addLine(to: CGPoint(x: junctionX, y: size.height))
                }
                context.stroke(seam, with: .color(.black.opacity(0.55)), lineWidth: 1.5)

                // Draw thimble graduations clipped to thimble area
                context.drawLayer { thimbleLayer in
                    thimbleLayer.clip(to: Path(thimbleBg))
                    drawMagnifiedThimble(
                        in: &thimbleLayer,
                        size: size,
                        junctionX: junctionX,
                        datumY: datumY,
                        pxPerThimbleDiv: pxPerThimbleDiv,
                        breakdown: breakdown,
                        showGuides: showGuides
                    )
                }

                // Alignment callout highlight bridge across junction in Vernier mode
                if showGuides && spec.scaleType == .vernier {
                    let matchOffset = ReadingBreakdown.vernierLineOffset(line: breakdown.vernierDivision)
                    let matchY = datumY - CGFloat(matchOffset) * pxPerThimbleDiv
                    let glowRect = CGRect(x: junctionX - 38, y: matchY - 4, width: 76, height: 8)
                    context.fill(
                        Path(roundedRect: glowRect, cornerRadius: 4),
                        with: .color(Color.orange.opacity(0.22))
                    )
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if let prev = lastDragY {
                            let dy = value.location.y - prev
                            let isShift = NSEvent.modifierFlags.contains(.shift)
                            let factor: Double = isShift
                                ? (viewModel.scaleType == .vernier ? 0.12 : 0.6)
                                : (viewModel.scaleType == .vernier ? 0.45 : 1.6)
                            viewModel.applyContinuousDelta(Double(dy) * factor)
                        }
                        lastDragY = value.location.y
                    }
                    .onEnded { _ in
                        lastDragY = nil
                        viewModel.resetDragAccumulator()
                    }
            )

            ScrollWheelOverlay { dy, _, isShift, isOption in
                guard abs(dy) > 0.01 else { return }
                let factor: Double = (isShift || isOption)
                    ? (viewModel.scaleType == .vernier ? 0.12 : 0.5)
                    : (viewModel.scaleType == .vernier ? 0.5 : 1.5)
                viewModel.applyContinuousDelta(Double(dy) * factor)
            }

            // Corner HUD pills inside the optical loupe
            VStack {
                HStack(spacing: 6) {
                    Label("3.5× Optical Scale Loupe", systemImage: "magnifyingglass")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(.black.opacity(0.55), in: Capsule())

                    if breakdown.spec.kind == .inside {
                        let baseStr = breakdown.spec.formatTotal(totalRawUnits: breakdown.spec.baseOffsetRawUnits)
                        Text("Base + Rod: \(baseStr)")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Color.indigo.opacity(0.85), in: Capsule())
                    } else if breakdown.spec.kind == .depth {
                        let baseStr = breakdown.spec.formatTotal(totalRawUnits: breakdown.spec.baseOffsetRawUnits)
                        Text("Reversed Scale • Rod +\(baseStr)")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Color.indigo.opacity(0.85), in: Capsule())
                    }

                    Spacer()

                    if showGuides && breakdown.spec.scaleType == .vernier {
                        let vDigit = breakdown.vernierDivision
                        let tMark = breakdown.coincidingThimbleMark
                        let addStr = breakdown.spec.system == .metric
                            ? String(format: "+0.00%d mm", vDigit)
                            : String(format: "+0.000%d\"", vDigit)
                        Text("Vernier \(vDigit) ↔ Thimble \(tMark)  (\(addStr))")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Color.orange.opacity(0.92), in: Capsule())
                    }
                }
                Spacer()
            }
            .padding(8)
            .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.20), lineWidth: 1)
        )
    }

    // MARK: - Magnified Sleeve

    private func drawMagnifiedSleeve(
        in context: inout GraphicsContext,
        size: CGSize,
        junctionX: CGFloat,
        datumY: CGFloat,
        pxPerThimbleDiv: CGFloat,
        breakdown: ReadingBreakdown,
        showGuides: Bool
    ) {
        let spec = breakdown.spec

        // Horizontal datum line
        let datumPath = Path { p in
            p.move(to: CGPoint(x: 0, y: datumY))
            p.addLine(to: CGPoint(x: junctionX + 2, y: datumY))
        }
        let datumColor: Color = showGuides ? Color(red: 0.04, green: 0.50, blue: 0.42) : Color.black.opacity(0.88)
        context.stroke(datumPath, with: .color(datumColor), lineWidth: showGuides ? 2.0 : 1.6)

        let reversed = spec.isReversedSleeveScale

        switch spec.system {
        case .metric:
            let pxPerRawUnit: CGFloat = 46.0 / 1000.0 // 46 px per 1.0 mm, 23 px per 0.5 mm
            let isVernier = spec.scaleType == .vernier
            let activeWholeMm = breakdown.sleeveMajorCount
            let activeHalfMm = breakdown.sleeveMinorCount

            for mm in 0...25 {
                let raw = mm * 1_000
                let x = reversed
                    ? (junctionX - CGFloat(raw - breakdown.rawUnits) * pxPerRawUnit)
                    : (junctionX - CGFloat(breakdown.rawUnits - raw) * pxPerRawUnit)
                guard x > -30 && x <= junctionX + 0.25 else { continue }

                let isFive = mm % 5 == 0
                let isActiveMajor = showGuides && (reversed ? (mm == activeWholeMm + 1) : (mm == activeWholeMm))
                let dir: CGFloat = isVernier ? 1.0 : -1.0
                let h: CGFloat = isVernier ? (isFive ? 22 : 16) : (isFive ? 32 : 21)

                let tick = Path { p in
                    p.move(to: CGPoint(x: x, y: datumY))
                    p.addLine(to: CGPoint(x: x, y: datumY + dir * h))
                }
                context.stroke(
                    tick,
                    with: .color(isActiveMajor ? Color.blue : Color.black.opacity(0.86)),
                    lineWidth: isActiveMajor ? 2.4 : (isFive ? 1.6 : 1.2)
                )

                let showNumber = isFive || !isVernier || isActiveMajor
                if showNumber {
                    let fontSize: CGFloat = isFive ? 12 : 9.5
                    let lbl = Text("\(mm)")
                        .font(.system(size: fontSize, weight: isFive || isActiveMajor ? .bold : .medium, design: .monospaced))
                        .foregroundStyle(isActiveMajor ? Color.blue : Color.black.opacity(isFive ? 0.90 : 0.62))
                    let labelY = isVernier ? (datumY + (isFive ? 33 : 27)) : (datumY - (isFive ? 44 : 31))
                    context.draw(lbl, at: CGPoint(x: x, y: labelY))
                }

                // Half-millimeter mark
                if mm < 25 {
                    let halfRaw = raw + 500
                    let hx = reversed
                        ? (junctionX - CGFloat(halfRaw - breakdown.rawUnits) * pxPerRawUnit)
                        : (junctionX - CGFloat(breakdown.rawUnits - halfRaw) * pxPerRawUnit)
                    if hx > -20 && hx <= junctionX + 0.25 {
                        let isActiveMinor = showGuides && !reversed && mm == activeWholeMm && activeHalfMm == 1
                        let hh: CGFloat = isVernier ? 11 : 22
                        let hDir: CGFloat = 1.0
                        let hTick = Path { p in
                            p.move(to: CGPoint(x: hx, y: datumY))
                            p.addLine(to: CGPoint(x: hx, y: datumY + hDir * hh))
                        }
                        context.stroke(
                            hTick,
                            with: .color(isActiveMinor ? Color.purple : Color.black.opacity(0.80)),
                            lineWidth: isActiveMinor ? 2.4 : 1.2
                        )
                        if isActiveMinor {
                            let tag = Text(".5")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color.purple)
                            context.draw(tag, at: CGPoint(x: hx, y: datumY + hh + 9))
                        }
                    }
                }
            }

        case .imperial:
            let pxPerRawUnit: CGFloat = 112.0 / 1000.0 // 112 px per 0.100", 28 px per 0.025"
            let isVernier = spec.scaleType == .vernier
            let activeMajorIndex = breakdown.sleeveMajorCount * 4
            let activeMinorIndex = activeMajorIndex + breakdown.sleeveMinorCount

            for i in 0...40 {
                let raw = i * 250
                let x = reversed
                    ? (junctionX - CGFloat(raw - breakdown.rawUnits) * pxPerRawUnit)
                    : (junctionX - CGFloat(breakdown.rawUnits - raw) * pxPerRawUnit)
                guard x > -30 && x <= junctionX + 0.25 else { continue }

                let mod4 = i % 4
                let isMajor = mod4 == 0
                let isMid = mod4 == 2
                let isActiveMajor = showGuides && (reversed ? (i == activeMajorIndex + 4) : (i == activeMajorIndex))
                let isActiveMinor = showGuides && !reversed && breakdown.sleeveMinorCount > 0 && i == activeMinorIndex

                let dir: CGFloat = isVernier ? 1.0 : -1.0
                let h: CGFloat
                if isVernier {
                    h = isMajor ? 22 : (isMid ? 15 : 11)
                } else {
                    h = isMajor ? 34 : (isMid ? 23 : 16)
                }

                let tick = Path { p in
                    p.move(to: CGPoint(x: x, y: datumY))
                    p.addLine(to: CGPoint(x: x, y: datumY + dir * h))
                }
                let tickColor: Color = isActiveMajor ? .blue : (isActiveMinor ? .purple : .black.opacity(0.86))
                let lw: CGFloat = (isActiveMajor || isActiveMinor) ? 2.4 : (isMajor ? 1.7 : 1.2)
                context.stroke(tick, with: .color(tickColor), lineWidth: lw)

                if isMajor {
                    let digit = (i / 4) % 10
                    let lbl = Text("\(digit)")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isActiveMajor ? Color.blue : Color.black.opacity(0.90))
                    let labelY = isVernier ? (datumY + 34) : (datumY - 46)
                    context.draw(lbl, at: CGPoint(x: x, y: labelY))
                } else if isActiveMinor {
                    let subText = String(format: ".%03d", mod4 * 25)
                    let lbl = Text(subText)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.purple)
                    let labelY = isVernier ? (datumY + h + 9) : (datumY - h - 9)
                    context.draw(lbl, at: CGPoint(x: x, y: labelY))
                }
            }
        }

        // Draw Vernier horizontal lines (0..9..0) above datum in Vernier mode
        if spec.scaleType == .vernier {
            let lineStartX: CGFloat = max(46, junctionX - 240)
            for n in 0...10 {
                let offset = ReadingBreakdown.vernierLineOffset(line: n)
                let y = datumY - CGFloat(offset) * pxPerThimbleDiv
                let isMatch = showGuides && (n == breakdown.vernierDivision || (breakdown.vernierDivision == 0 && n == 10))

                let line = Path { p in
                    p.move(to: CGPoint(x: lineStartX, y: y))
                    p.addLine(to: CGPoint(x: junctionX + 2, y: y))
                }
                context.stroke(
                    line,
                    with: .color(isMatch ? Color.orange : Color.black.opacity(0.70)),
                    lineWidth: isMatch ? 2.3 : 1.0
                )

                let digit = n % 10
                let lbl = Text("\(digit)")
                    .font(.system(size: isMatch ? 11.5 : 10, weight: isMatch ? .heavy : .semibold, design: .monospaced))
                    .foregroundStyle(isMatch ? Color.orange : Color.black.opacity(0.84))
                context.draw(lbl, at: CGPoint(x: lineStartX - 13, y: y))
            }
        }
    }

    // MARK: - Magnified Thimble

    private func drawMagnifiedThimble(
        in context: inout GraphicsContext,
        size: CGSize,
        junctionX: CGFloat,
        datumY: CGFloat,
        pxPerThimbleDiv: CGFloat,
        breakdown: ReadingBreakdown,
        showGuides: Bool
    ) {
        let spec = breakdown.spec
        let count = spec.thimbleDivisionCount

        for mark in 0..<count {
            let offset = breakdown.thimbleMarkOffset(mark: mark)
            let y = datumY - CGFloat(offset) * pxPerThimbleDiv
            guard y >= -12 && y <= size.height + 12 else { continue }

            let isFive = mark % 5 == 0
            let isCoinciding = showGuides && spec.scaleType == .vernier && mark == breakdown.coincidingThimbleMark
            let isBase = showGuides && mark == breakdown.thimbleDivision

            let tickLen: CGFloat = isFive ? 48 : 28
            let tick = Path { p in
                p.move(to: CGPoint(x: junctionX, y: y))
                p.addLine(to: CGPoint(x: junctionX + tickLen, y: y))
            }

            let color: Color
            let lw: CGFloat
            if isCoinciding {
                color = .orange
                lw = 2.4
            } else if isBase {
                color = Color(red: 0.04, green: 0.50, blue: 0.42)
                lw = 2.2
            } else {
                color = Color.black.opacity(0.86)
                lw = isFive ? 1.65 : 1.15
            }

            context.stroke(tick, with: .color(color), lineWidth: lw)

            // Show label for multiples of 5, or highlighted base / coinciding marks
            if isFive || isCoinciding || isBase {
                let lbl = Text("\(mark)")
                    .font(.system(size: isFive ? 13 : 10.5, weight: (isFive || isCoinciding || isBase) ? .bold : .medium, design: .monospaced))
                    .foregroundStyle(isCoinciding ? Color.orange : (isBase ? Color(red: 0.04, green: 0.50, blue: 0.42) : Color.black.opacity(0.90)))
                context.draw(lbl, at: CGPoint(x: junctionX + (isFive ? 66 : 44), y: y))
            }
        }
    }
}
