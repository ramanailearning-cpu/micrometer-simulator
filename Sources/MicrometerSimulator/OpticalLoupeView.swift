import MicrometerCore
import SwiftUI

struct OpticalLoupeView: View {
    @Bindable var viewModel: MicrometerViewModel
    @State private var lastDragPoint: CGPoint? = nil

    var body: some View {
        let breakdown = viewModel.breakdown
        let showGuides = viewModel.showAlignmentGuides && !viewModel.effectiveReadoutHidden

        ZStack {
            Canvas { context, size in
                switch breakdown.spec.kind {
                case .vernierCaliper:
                    drawVernierCaliperLoupe(in: &context, size: size, breakdown: breakdown, showGuides: showGuides)
                case .dialCaliper:
                    drawDialCaliperLoupe(in: &context, size: size, breakdown: breakdown, showGuides: showGuides)
                case .dialIndicator:
                    drawDialIndicatorLoupe(in: &context, size: size, breakdown: breakdown, showGuides: showGuides)
                case .outside, .inside, .depth:
                    drawMicrometerLoupe(in: &context, size: size, breakdown: breakdown, showGuides: showGuides)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if let prev = lastDragPoint {
                            let dx = value.location.x - prev.x
                            let dy = value.location.y - prev.y
                            let isShift = NSEvent.modifierFlags.contains(.shift)
                            if viewModel.kind.isCaliper {
                                let dominant = abs(dx) >= abs(dy) ? dx : dy
                                let factor: Double = isShift
                                    ? Double(viewModel.spec.stepRawUnits) * 0.16
                                    : Double(viewModel.spec.stepRawUnits) * 0.85
                                viewModel.applyContinuousDelta(Double(dominant) * factor)
                            } else if viewModel.kind == .dialIndicator {
                                let factor: Double = isShift ? 2.0 : 10.0
                                viewModel.applyContinuousDelta(Double(-dy) * factor)
                            } else {
                                let factor: Double = isShift
                                    ? (viewModel.scaleType == .vernier ? 0.12 : 0.6)
                                    : (viewModel.scaleType == .vernier ? 0.45 : 1.6)
                                viewModel.applyContinuousDelta(Double(dy) * factor)
                            }
                        }
                        lastDragPoint = value.location
                    }
                    .onEnded { _ in
                        lastDragPoint = nil
                        viewModel.resetDragAccumulator()
                    }
            )

            ScrollWheelOverlay { dy, dx, isShift, isOption in
                let dominant = abs(dy) >= abs(dx) ? dy : dx
                guard abs(dominant) > 0.01 else { return }
                let factor: Double
                if viewModel.kind.isCaliper {
                    factor = (isShift || isOption)
                        ? Double(viewModel.spec.stepRawUnits) * 0.15
                        : Double(viewModel.spec.stepRawUnits) * 0.75
                } else if viewModel.kind == .dialIndicator {
                    factor = (isShift || isOption) ? 2.0 : 10.0
                } else {
                    factor = (isShift || isOption)
                        ? (viewModel.scaleType == .vernier ? 0.12 : 0.5)
                        : (viewModel.scaleType == .vernier ? 0.5 : 1.5)
                }
                viewModel.applyContinuousDelta(Double(dominant) * factor)
            }

            // Corner HUD pills inside the optical loupe
            VStack {
                HStack(spacing: 6) {
                    let loupeTitle: String = {
                        switch breakdown.spec.kind {
                        case .vernierCaliper: return "Magnified Vernier Scale Loupe"
                        case .dialCaliper: return "Magnified Beam & Dial Loupe"
                        case .dialIndicator: return "Magnified Rev Counter & Main Dial Arc"
                        case .outside, .inside, .depth: return "3.5× Optical Scale Loupe"
                        }
                    }()
                    Label(loupeTitle, systemImage: "magnifyingglass")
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

                    if showGuides {
                        if breakdown.spec.kind == .vernierCaliper {
                            let vIdx = breakdown.vernierDivision
                            let addStr = breakdown.spec.system == .metric
                                ? String(format: "+%.2f mm", Double(vIdx) * 0.02)
                                : String(format: "+%.3f\"", Double(vIdx) * 0.001)
                            Text("Vernier Align: Div \(vIdx) (\(addStr))")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Color.orange.opacity(0.92), in: Capsule())
                        } else if breakdown.spec.kind == .dialCaliper || breakdown.spec.kind == .dialIndicator {
                            let dialVal = breakdown.thimbleDivision
                            let addStr = breakdown.spec.system == .metric
                                ? String(format: "+%.2f mm", Double(dialVal) * 0.01)
                                : String(format: "+%.3f\"", Double(dialVal) * 0.001)
                            let prefix = breakdown.spec.kind == .dialIndicator
                                ? "Rev \(breakdown.sleeveMajorCount) • Dial \(dialVal) (\(addStr))"
                                : "Dial: \(dialVal) (\(addStr))"
                            Text(prefix)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Color.orange.opacity(0.92), in: Capsule())
                        } else if breakdown.spec.scaleType == .vernier {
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

    // MARK: - Vernier Caliper Magnified Loupe (Top = Main Beam, Bottom = Full Vernier Scale)

    private func drawVernierCaliperLoupe(
        in context: inout GraphicsContext,
        size: CGSize,
        breakdown: ReadingBreakdown,
        showGuides: Bool
    ) {
        let spec = breakdown.spec
        let seamY = size.height * 0.54

        // Satin steel beam (top) and beveled vernier plate (bottom)
        context.fill(
            Path(CGRect(x: 0, y: 0, width: size.width, height: seamY)),
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.80, green: 0.83, blue: 0.86),
                    Color(red: 0.95, green: 0.96, blue: 0.98),
                    Color(red: 0.87, green: 0.89, blue: 0.92)
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: seamY)
            )
        )
        context.fill(
            Path(CGRect(x: 0, y: seamY, width: size.width, height: size.height - seamY)),
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.93, green: 0.94, blue: 0.96),
                    Color(red: 0.78, green: 0.80, blue: 0.84)
                ]),
                startPoint: CGPoint(x: 0, y: seamY),
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )

        let zeroX = size.width * 0.10
        let val = spec.value(fromTotalRawUnits: breakdown.totalRawUnits)

        if spec.system == .metric {
            // Fit entire 49 mm vernier span cleanly across 82% of loupe width
            let pxPerMm = (size.width * 0.82) / 49.0

            // Top: Main Beam (1 mm ticks)
            let startMm = max(0, Int(floor(val)) - 8)
            let endMm = min(200, Int(ceil(val)) + 58)
            for mm in startMm...endMm {
                let x = zeroX + CGFloat(Double(mm) - val) * pxPerMm
                guard x >= -10 && x <= size.width + 10 else { continue }
                let isTen = mm % 10 == 0
                let isFive = mm % 5 == 0
                let isBase = showGuides && mm == breakdown.sleeveMajorCount
                let isAligned = showGuides && mm == breakdown.coincidingThimbleMark
                let h: CGFloat = isTen ? 46 : (isFive ? 32 : 21)

                let tick = Path { p in
                    p.move(to: CGPoint(x: x, y: seamY))
                    p.addLine(to: CGPoint(x: x, y: seamY - h))
                }
                let color: Color = isAligned ? .orange : (isBase ? .blue : .black.opacity(0.86))
                context.stroke(tick, with: .color(color), lineWidth: (isAligned || isBase) ? 2.4 : (isTen ? 1.7 : 1.1))

                if isTen || isBase {
                    let lbl = Text("\(mm)")
                        .font(.system(size: isTen ? 12 : 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(isBase ? Color.blue : Color.black.opacity(0.90))
                    context.draw(lbl, at: CGPoint(x: x, y: seamY - (isTen ? 58 : 34)))
                }
            }

            // Bottom: 50 Vernier divisions (0...50, each = 0.98 mm)
            for k in 0...50 {
                let x = zeroX + CGFloat(Double(k) * 0.98) * pxPerMm
                let isFive = k % 5 == 0
                let isMatch = showGuides && k == breakdown.vernierDivision
                let isZero = k == 0
                let h: CGFloat = isFive ? 34 : 21

                let tick = Path { p in
                    p.move(to: CGPoint(x: x, y: seamY))
                    p.addLine(to: CGPoint(x: x, y: seamY + h))
                }
                let color: Color = isMatch ? .orange : (isZero && showGuides ? .blue : .black.opacity(0.86))
                context.stroke(tick, with: .color(color), lineWidth: (isMatch || (isZero && showGuides)) ? 2.4 : (isFive ? 1.5 : 1.0))

                if isFive {
                    let digit = (k / 5) % 10
                    let lbl = Text("\(digit)")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isMatch ? Color.orange : Color.black.opacity(0.88))
                    context.draw(lbl, at: CGPoint(x: x, y: seamY + 48))
                }
            }

            if showGuides {
                let matchX = zeroX + CGFloat(Double(breakdown.vernierDivision) * 0.98) * pxPerMm
                let glow = CGRect(x: matchX - 4, y: seamY - 38, width: 8, height: 76)
                context.fill(Path(roundedRect: glow, cornerRadius: 4), with: .color(Color.orange.opacity(0.24)))
            }
        } else {
            // Imperial Vernier Caliper: 25 vernier divisions spanning 1.225" (49 × 0.025")
            let pxPerInch = (size.width * 0.82) / 1.225

            let startQ = max(0, Int(floor(val / 0.025)) - 8)
            let endQ = min(320, Int(ceil((val + 1.35) / 0.025)) + 6)
            let baseQ = breakdown.sleeveMajorCount * 40 + breakdown.sleeveMinorCount

            for q in startQ...endQ {
                let qVal = Double(q) * 0.025
                let x = zeroX + CGFloat(qVal - val) * pxPerInch
                guard x >= -10 && x <= size.width + 10 else { continue }
                let isInch = q % 40 == 0
                let isTenth = q % 4 == 0
                let isBase = showGuides && q == baseQ
                let isAligned = showGuides && q == breakdown.coincidingThimbleMark
                let h: CGFloat = isInch ? 48 : (isTenth ? 33 : 21)

                let tick = Path { p in
                    p.move(to: CGPoint(x: x, y: seamY))
                    p.addLine(to: CGPoint(x: x, y: seamY - h))
                }
                let color: Color = isAligned ? .orange : (isBase ? .blue : .black.opacity(0.86))
                context.stroke(tick, with: .color(color), lineWidth: (isAligned || isBase) ? 2.4 : (isInch ? 1.8 : 1.1))

                if isInch {
                    let lbl = Text("\(q / 40)\"")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundStyle(isBase ? Color.blue : Color.black.opacity(0.92))
                    context.draw(lbl, at: CGPoint(x: x, y: seamY - 60))
                } else if isTenth {
                    let tenth = (q % 40) / 4
                    let lbl = Text("\(tenth)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(isBase ? Color.blue : Color.black.opacity(0.78))
                    context.draw(lbl, at: CGPoint(x: x, y: seamY - 45))
                }
            }

            // Bottom: 25 vernier marks (each = 0.049")
            for k in 0...25 {
                let x = zeroX + CGFloat(Double(k) * 0.049) * pxPerInch
                let isFive = k % 5 == 0
                let isMatch = showGuides && k == breakdown.vernierDivision
                let isZero = k == 0
                let h: CGFloat = isFive ? 34 : 21

                let tick = Path { p in
                    p.move(to: CGPoint(x: x, y: seamY))
                    p.addLine(to: CGPoint(x: x, y: seamY + h))
                }
                let color: Color = isMatch ? .orange : (isZero && showGuides ? .blue : .black.opacity(0.86))
                context.stroke(tick, with: .color(color), lineWidth: (isMatch || (isZero && showGuides)) ? 2.4 : (isFive ? 1.6 : 1.1))

                if isFive {
                    let lbl = Text("\(k)")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isMatch ? Color.orange : Color.black.opacity(0.88))
                    context.draw(lbl, at: CGPoint(x: x, y: seamY + 48))
                }
            }

            if showGuides {
                let matchX = zeroX + CGFloat(Double(breakdown.vernierDivision) * 0.049) * pxPerInch
                let glow = CGRect(x: matchX - 4, y: seamY - 38, width: 8, height: 76)
                context.fill(Path(roundedRect: glow, cornerRadius: 4), with: .color(Color.orange.opacity(0.24)))
            }
        }

        // Crisp horizontal seam line
        let seam = Path { p in
            p.move(to: CGPoint(x: 0, y: seamY))
            p.addLine(to: CGPoint(x: size.width, y: seamY))
        }
        context.stroke(seam, with: .color(.black.opacity(0.55)), lineWidth: 1.5)
    }

    // MARK: - Dial Caliper Magnified Loupe (Left = Beam Edge, Right = Enlarged Precision Dial)

    private func drawDialCaliperLoupe(
        in context: inout GraphicsContext,
        size: CGSize,
        breakdown: ReadingBreakdown,
        showGuides: Bool
    ) {
        let spec = breakdown.spec
        let splitX = size.width * 0.56

        // Left: Magnified main beam + slider reference edge
        let leftRect = CGRect(x: 0, y: 0, width: splitX, height: size.height)
        context.fill(
            Path(leftRect),
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.80, green: 0.83, blue: 0.86),
                    Color(red: 0.95, green: 0.96, blue: 0.98),
                    Color(red: 0.85, green: 0.87, blue: 0.90)
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )

        let edgeX = splitX * 0.72
        let beamMidY = size.height * 0.62
        let val = spec.value(fromTotalRawUnits: breakdown.totalRawUnits)

        context.drawLayer { beamLayer in
            beamLayer.clip(to: Path(CGRect(x: 0, y: 0, width: edgeX, height: size.height)))
            let baseLine = Path { p in
                p.move(to: CGPoint(x: 0, y: beamMidY))
                p.addLine(to: CGPoint(x: edgeX, y: beamMidY))
            }
            beamLayer.stroke(baseLine, with: .color(.black.opacity(0.75)), lineWidth: 1.5)

            if spec.system == .metric {
                let pxPerMm: CGFloat = 24.0
                let startMm = max(0, Int(floor(val)) - 14)
                let endMm = min(150, Int(ceil(val)) + 1)
                for mm in startMm...endMm {
                    let x = edgeX - CGFloat(val - Double(mm)) * pxPerMm
                    guard x >= -10 && x <= edgeX + 0.25 else { continue }
                    let isTen = mm % 10 == 0
                    let isFive = mm % 5 == 0
                    let isActive = showGuides && mm == breakdown.sleeveMajorCount
                    let h: CGFloat = isTen ? 46 : (isFive ? 32 : 21)

                    let tick = Path { p in
                        p.move(to: CGPoint(x: x, y: beamMidY))
                        p.addLine(to: CGPoint(x: x, y: beamMidY - h))
                    }
                    beamLayer.stroke(tick, with: .color(isActive ? Color.blue : Color.black.opacity(0.86)), lineWidth: isActive ? 2.5 : (isTen ? 1.7 : 1.15))

                    if isTen || isActive {
                        let lbl = Text("\(mm)")
                            .font(.system(size: isTen ? 12.5 : 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(isActive ? Color.blue : Color.black.opacity(0.90))
                        beamLayer.draw(lbl, at: CGPoint(x: x, y: beamMidY - (isTen ? 58 : 34)))
                    }
                }
            } else {
                // Imperial Dial Caliper beam: 0.100" divisions
                let pxPerTenth: CGFloat = 34.0
                let totalTenths = val * 10.0
                let startT = max(0, Int(floor(totalTenths)) - 10)
                let endT = min(60, Int(ceil(totalTenths)) + 1)
                let activeT = breakdown.sleeveMajorCount * 10 + breakdown.sleeveMinorCount

                for t in startT...endT {
                    let x = edgeX - CGFloat(totalTenths - Double(t)) * pxPerTenth
                    guard x >= -10 && x <= edgeX + 0.25 else { continue }
                    let isInch = t % 10 == 0
                    let isHalf = t % 5 == 0
                    let isActive = showGuides && t == activeT
                    let h: CGFloat = isInch ? 48 : (isHalf ? 34 : 23)

                    let tick = Path { p in
                        p.move(to: CGPoint(x: x, y: beamMidY))
                        p.addLine(to: CGPoint(x: x, y: beamMidY - h))
                    }
                    beamLayer.stroke(tick, with: .color(isActive ? Color.blue : Color.black.opacity(0.86)), lineWidth: isActive ? 2.5 : (isInch ? 1.8 : 1.2))

                    let labelStr = isInch ? "\(t / 10)\"" : "\(t % 10)"
                    let lbl = Text(labelStr)
                        .font(.system(size: isInch ? 13 : 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isActive ? Color.blue : Color.black.opacity(0.88))
                    beamLayer.draw(lbl, at: CGPoint(x: x, y: beamMidY - (isInch ? 60 : 38)))
                }
            }
        }

        // Slider reference edge metal block on right of edgeX
        let edgeBlock = CGRect(x: edgeX, y: 0, width: splitX - edgeX, height: size.height)
        context.fill(
            Path(edgeBlock),
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.64, green: 0.67, blue: 0.72),
                    Color(red: 0.78, green: 0.81, blue: 0.85)
                ]),
                startPoint: CGPoint(x: edgeX, y: 0),
                endPoint: CGPoint(x: splitX, y: 0)
            )
        )
        let refLine = Path { p in
            p.move(to: CGPoint(x: edgeX, y: 0))
            p.addLine(to: CGPoint(x: edgeX, y: size.height))
        }
        context.stroke(refLine, with: .color(showGuides ? Color.blue : Color.black.opacity(0.6)), lineWidth: 2.0)

        let edgeLbl = Text("SLIDER\nEDGE")
            .font(.system(size: 9.5, weight: .bold, design: .rounded))
            .foregroundStyle(.black.opacity(0.65))
        context.draw(edgeLbl, at: CGPoint(x: (edgeX + splitX) * 0.5, y: size.height * 0.52))

        // Right panel: Large Magnified Precision Dial
        let rightRect = CGRect(x: splitX, y: 0, width: size.width - splitX, height: size.height)
        context.fill(Path(rightRect), with: .color(Color(red: 0.14, green: 0.16, blue: 0.20)))

        let dialCenter = CGPoint(x: splitX + (size.width - splitX) * 0.5, y: size.height * 0.54)
        let dialR = min((size.width - splitX) * 0.42, size.height * 0.42)

        // Bezel & white face
        let bezelRect = CGRect(x: dialCenter.x - dialR, y: dialCenter.y - dialR, width: dialR * 2, height: dialR * 2)
        context.fill(Path(ellipseIn: bezelRect), with: .color(Color(red: 0.78, green: 0.81, blue: 0.85)))
        context.stroke(Path(ellipseIn: bezelRect), with: .color(.black.opacity(0.55)), lineWidth: 1.5)

        let faceR = dialR * 0.90
        let faceRect = CGRect(x: dialCenter.x - faceR, y: dialCenter.y - faceR, width: faceR * 2, height: faceR * 2)
        context.fill(Path(ellipseIn: faceRect), with: .color(Color(red: 0.98, green: 0.98, blue: 0.96)))

        for i in 0..<100 {
            let angle = -Double.pi / 2.0 + (Double(i) / 100.0) * 2.0 * Double.pi
            let isTen = i % 10 == 0
            let isFive = i % 5 == 0
            let isMatch = showGuides && i == breakdown.thimbleDivision
            let outerR = faceR - 2
            let innerR = outerR - (isTen ? faceR * 0.18 : (isFive ? faceR * 0.13 : faceR * 0.08))

            let tick = Path { p in
                p.move(to: CGPoint(x: dialCenter.x + CGFloat(cos(angle)) * innerR, y: dialCenter.y + CGFloat(sin(angle)) * innerR))
                p.addLine(to: CGPoint(x: dialCenter.x + CGFloat(cos(angle)) * outerR, y: dialCenter.y + CGFloat(sin(angle)) * outerR))
            }
            context.stroke(
                tick,
                with: .color(isMatch ? Color.orange : Color.black.opacity(isTen ? 0.92 : 0.72)),
                lineWidth: isMatch ? 2.6 : (isTen ? 1.6 : 0.9)
            )

            if isTen {
                let textR = faceR * 0.67
                let lbl = Text("\(i)")
                    .font(.system(size: max(9, faceR * 0.16), weight: .bold, design: .monospaced))
                    .foregroundStyle(.black.opacity(0.90))
                context.draw(lbl, at: CGPoint(x: dialCenter.x + CGFloat(cos(angle)) * textR, y: dialCenter.y + CGFloat(sin(angle)) * textR))
            }
        }

        let revNote = Text(spec.system == .metric ? "1 REV = 1.00 mm" : "1 REV = 0.100\"")
            .font(.system(size: max(8, faceR * 0.115), weight: .bold, design: .monospaced))
            .foregroundStyle(Color.blue.opacity(0.85))
        context.draw(revNote, at: CGPoint(x: dialCenter.x, y: dialCenter.y + faceR * 0.30))

        let needleAngle = -Double.pi / 2.0 + (Double(breakdown.thimbleDivision) / 100.0) * 2.0 * Double.pi
        let needle = Path { p in
            p.move(to: CGPoint(x: dialCenter.x - CGFloat(cos(needleAngle)) * faceR * 0.22, y: dialCenter.y - CGFloat(sin(needleAngle)) * faceR * 0.22))
            p.addLine(to: CGPoint(x: dialCenter.x + CGFloat(cos(needleAngle)) * faceR * 0.85, y: dialCenter.y + CGFloat(sin(needleAngle)) * faceR * 0.85))
        }
        context.stroke(needle, with: .color(Color(red: 0.86, green: 0.16, blue: 0.12)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        let capR = faceR * 0.08
        context.fill(Path(ellipseIn: CGRect(x: dialCenter.x - capR, y: dialCenter.y - capR, width: capR * 2, height: capR * 2)), with: .color(.black.opacity(0.88)))
    }

    // MARK: - Dial Indicator Dual Magnifier (Left = Enlarged Rev Counter, Right = Zoomed Main Dial Strip)

    private func drawDialIndicatorLoupe(
        in context: inout GraphicsContext,
        size: CGSize,
        breakdown: ReadingBreakdown,
        showGuides: Bool
    ) {
        let spec = breakdown.spec
        let splitX = size.width * 0.42

        // Left: Enlarged Revolution Counter Sub-Dial (0...9 -> 10 full revs)
        context.fill(Path(CGRect(x: 0, y: 0, width: splitX, height: size.height)), with: .color(Color(red: 0.14, green: 0.16, blue: 0.20)))
        let subCenter = CGPoint(x: splitX * 0.5, y: size.height * 0.56)
        let subR = min(splitX * 0.38, size.height * 0.37)

        let subOuter = CGRect(x: subCenter.x - subR, y: subCenter.y - subR, width: subR * 2, height: subR * 2)
        context.fill(Path(ellipseIn: subOuter), with: .color(Color(red: 0.96, green: 0.97, blue: 0.98)))
        context.stroke(Path(ellipseIn: subOuter), with: .color(.white.opacity(0.4)), lineWidth: 2.0)

        for r in 0..<10 {
            let ang = -Double.pi / 2.0 + (Double(r) / 10.0) * 2.0 * Double.pi
            let isActive = showGuides && r == (breakdown.sleeveMajorCount % 10)
            let tick = Path { p in
                p.move(to: CGPoint(x: subCenter.x + CGFloat(cos(ang)) * (subR - 11), y: subCenter.y + CGFloat(sin(ang)) * (subR - 11)))
                p.addLine(to: CGPoint(x: subCenter.x + CGFloat(cos(ang)) * (subR - 2), y: subCenter.y + CGFloat(sin(ang)) * (subR - 2)))
            }
            context.stroke(tick, with: .color(isActive ? Color.blue : Color.black.opacity(0.82)), lineWidth: isActive ? 2.8 : 1.4)

            let lbl = Text("\(r)")
                .font(.system(size: max(10, subR * 0.22), weight: .bold, design: .monospaced))
                .foregroundStyle(isActive ? Color.blue : Color.black.opacity(0.88))
            context.draw(lbl, at: CGPoint(x: subCenter.x + CGFloat(cos(ang)) * (subR * 0.65), y: subCenter.y + CGFloat(sin(ang)) * (subR * 0.65)))
        }

        let revLabel = Text(spec.system == .metric ? "1 REV = 1.00 mm" : "1 REV = 0.100\"")
            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
            .foregroundStyle(Color.blue.opacity(0.85))
        context.draw(revLabel, at: CGPoint(x: subCenter.x, y: subCenter.y + subR * 0.28))

        let subAng = -Double.pi / 2.0 + (Double(breakdown.rawUnits) / 10_000.0) * 2.0 * Double.pi
        let subNeedle = Path { p in
            p.move(to: CGPoint(x: subCenter.x - CGFloat(cos(subAng)) * subR * 0.18, y: subCenter.y - CGFloat(sin(subAng)) * subR * 0.18))
            p.addLine(to: CGPoint(x: subCenter.x + CGFloat(cos(subAng)) * subR * 0.80, y: subCenter.y + CGFloat(sin(subAng)) * subR * 0.80))
        }
        context.stroke(subNeedle, with: .color(Color.blue), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        context.fill(Path(ellipseIn: CGRect(x: subCenter.x - 4, y: subCenter.y - 4, width: 8, height: 8)), with: .color(.black))

        // Right: Magnified Main Dial Strip centered on the active main needle division (±16 divisions!)
        let rightRect = CGRect(x: splitX, y: 0, width: size.width - splitX, height: size.height)
        context.fill(
            Path(rightRect),
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.985, green: 0.985, blue: 0.965),
                    Color(red: 0.94, green: 0.94, blue: 0.92)
                ]),
                startPoint: CGPoint(x: splitX, y: 0),
                endPoint: CGPoint(x: splitX, y: size.height)
            )
        )

        let centerX = splitX + (size.width - splitX) * 0.5
        let scaleY = size.height * 0.54
        let pxPerDiv = (size.width - splitX) / 28.0
        let activeDiv = breakdown.thimbleDivision

        context.drawLayer { strip in
            strip.clip(to: Path(rightRect))

            // Horizontal baseline
            let base = Path { p in
                p.move(to: CGPoint(x: splitX, y: scaleY))
                p.addLine(to: CGPoint(x: size.width, y: scaleY))
            }
            strip.stroke(base, with: .color(.black.opacity(0.35)), lineWidth: 1.0)

            for delta in -16...16 {
                let div = ((activeDiv + delta) % 100 + 100) % 100
                let x = centerX + CGFloat(delta) * pxPerDiv
                let isTen = div % 10 == 0
                let isFive = div % 5 == 0
                let isMatch = showGuides && delta == 0
                let h: CGFloat = isTen ? 42 : (isFive ? 28 : 18)

                let tick = Path { p in
                    p.move(to: CGPoint(x: x, y: scaleY))
                    p.addLine(to: CGPoint(x: x, y: scaleY - h))
                }
                strip.stroke(
                    tick,
                    with: .color(isMatch ? Color.orange : Color.black.opacity(isTen ? 0.92 : 0.74)),
                    lineWidth: isMatch ? 2.8 : (isTen ? 1.8 : 1.1)
                )

                if isTen || isFive || isMatch {
                    let lbl = Text("\(div)")
                        .font(.system(size: isTen ? 13 : 10, weight: (isTen || isMatch) ? .bold : .medium, design: .monospaced))
                        .foregroundStyle(isMatch ? Color.orange : Color.black.opacity(isTen ? 0.92 : 0.65))
                    strip.draw(lbl, at: CGPoint(x: x, y: scaleY - (isTen ? 54 : 38)))
                }
            }

            // Fixed red precision needle tip pointing straight up to the active division at centerX
            let needleTip = Path { p in
                p.move(to: CGPoint(x: centerX, y: size.height - 10))
                p.addLine(to: CGPoint(x: centerX, y: scaleY - 30))
            }
            strip.stroke(needleTip, with: .color(Color(red: 0.86, green: 0.16, blue: 0.12)), style: StrokeStyle(lineWidth: 3.0, lineCap: .round))

            if showGuides {
                let glow = CGRect(x: centerX - 5, y: scaleY - 46, width: 10, height: 54)
                strip.fill(Path(roundedRect: glow, cornerRadius: 5), with: .color(Color.orange.opacity(0.22)))
            }
        }
    }

    // MARK: - Micrometer Optical Loupe

    private func drawMicrometerLoupe(
        in context: inout GraphicsContext,
        size: CGSize,
        breakdown: ReadingBreakdown,
        showGuides: Bool
    ) {
        let junctionX = size.width * 0.57
        let spec = breakdown.spec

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

        let seam = Path { p in
            p.move(to: CGPoint(x: junctionX, y: 0))
            p.addLine(to: CGPoint(x: junctionX, y: size.height))
        }
        context.stroke(seam, with: .color(.black.opacity(0.55)), lineWidth: 1.5)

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

        let datumPath = Path { p in
            p.move(to: CGPoint(x: 0, y: datumY))
            p.addLine(to: CGPoint(x: junctionX + 2, y: datumY))
        }
        let datumColor: Color = showGuides ? Color(red: 0.04, green: 0.50, blue: 0.42) : Color.black.opacity(0.88)
        context.stroke(datumPath, with: .color(datumColor), lineWidth: showGuides ? 2.0 : 1.6)

        let reversed = spec.isReversedSleeveScale

        switch spec.system {
        case .metric:
            let pxPerRawUnit: CGFloat = 46.0 / 1000.0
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

                if mm < 25 {
                    let halfRaw = raw + 500
                    let hx = reversed
                        ? (junctionX - CGFloat(halfRaw - breakdown.rawUnits) * pxPerRawUnit)
                        : (junctionX - CGFloat(breakdown.rawUnits - halfRaw) * pxPerRawUnit)
                    if hx > -20 && hx <= junctionX + 0.25 {
                        let isActiveMinor = showGuides && !reversed && mm == activeWholeMm && activeHalfMm == 1
                        let hh: CGFloat = isVernier ? 11 : 22
                        let hTick = Path { p in
                            p.move(to: CGPoint(x: hx, y: datumY))
                            p.addLine(to: CGPoint(x: hx, y: datumY + hh))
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
            let pxPerRawUnit: CGFloat = 112.0 / 1000.0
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

            if isFive || isCoinciding || isBase {
                let lbl = Text("\(mark)")
                    .font(.system(size: isFive ? 13 : 10.5, weight: (isFive || isCoinciding || isBase) ? .bold : .medium, design: .monospaced))
                    .foregroundStyle(isCoinciding ? Color.orange : (isBase ? Color(red: 0.04, green: 0.50, blue: 0.42) : Color.black.opacity(0.90)))
                context.draw(lbl, at: CGPoint(x: junctionX + (isFive ? 66 : 44), y: y))
            }
        }
    }
}
