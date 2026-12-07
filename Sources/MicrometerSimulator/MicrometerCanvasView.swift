import MicrometerCore
import SwiftUI

struct MicrometerCanvasView: View {
    @Bindable var viewModel: MicrometerViewModel
    @State private var lastDragLocation: CGPoint? = nil
    @State private var isDraggingThimble: Bool = false

    // Virtual design canvas dimensions (uniformly scaled to fit view)
    private let designWidth: CGFloat = 960
    private let designHeight: CGFloat = 350

    // Core geometry constants in design space
    private let outsideAxisY: CGFloat = 122
    private let insideAxisY: CGFloat = 175
    private let anvilFaceX: CGFloat = 156
    private let maxTravelPx: CGFloat = 175
    private let lockCenterX: CGFloat = 382
    private let scaleStartX: CGFloat = 426
    private let sleeveHalfH: CGFloat = 40
    private let thimbleHalfH: CGFloat = 48
    private let insideRightAssemblyLength: CGFloat = 236

    private var activeAxisY: CGFloat {
        viewModel.kind == .outside ? outsideAxisY : insideAxisY
    }

    var body: some View {
        GeometryReader { geo in
            let layout = computeLayout(in: geo.size)
            let breakdown = viewModel.breakdown
            let axisY = activeAxisY

            ZStack {
                Canvas { context, _ in
                    context.translateBy(x: layout.origin.x, y: layout.origin.y)
                    context.scaleBy(x: layout.scale, y: layout.scale)

                    let travel = CGFloat(breakdown.normalizedOpening) * maxTravelPx
                    let thimbleEdgeX = scaleStartX + travel

                    switch viewModel.kind {
                    case .outside:
                        let spindleTipX = anvilFaceX + travel
                        drawOutsideWorkpieceIfPresent(in: &context, axisY: axisY, spindleTipX: spindleTipX)
                        drawCFrame(in: &context, axisY: axisY, spec: viewModel.spec)
                        drawAnvil(in: &context, axisY: axisY)
                        drawSpindle(in: &context, axisY: axisY, tipX: spindleTipX)
                        drawLockNut(in: &context, axisY: axisY, isLocked: viewModel.isLocked, warningPulse: viewModel.lockWarningPulse)
                        drawSleeve(in: &context, axisY: axisY, breakdown: breakdown, thimbleEdgeX: thimbleEdgeX)
                        drawOutsideThimbleAndRatchet(
                            in: &context,
                            axisY: axisY,
                            breakdown: breakdown,
                            thimbleEdgeX: thimbleEdgeX,
                            ratchetPulse: viewModel.ratchetContactPulse
                        )

                    case .inside:
                        let leftTipX: CGFloat = viewModel.extensionRod.index == 0 ? 236 : 94
                        let rightTipX = thimbleEdgeX + insideRightAssemblyLength
                        drawInsideBoreWorkpieceIfPresent(
                            in: &context,
                            axisY: axisY,
                            leftTipX: leftTipX,
                            rightTipX: rightTipX
                        )
                        drawInsideLeftAssembly(
                            in: &context,
                            axisY: axisY,
                            leftTipX: leftTipX,
                            spec: viewModel.spec
                        )
                        drawLockNut(in: &context, axisY: axisY, isLocked: viewModel.isLocked, warningPulse: viewModel.lockWarningPulse)
                        drawSleeve(in: &context, axisY: axisY, breakdown: breakdown, thimbleEdgeX: thimbleEdgeX)
                        drawInsideThimbleAndTip(
                            in: &context,
                            axisY: axisY,
                            breakdown: breakdown,
                            thimbleEdgeX: thimbleEdgeX,
                            contactPulse: viewModel.ratchetContactPulse
                        )
                        drawInsideSpanDimensionGuide(
                            in: &context,
                            axisY: axisY,
                            leftTipX: leftTipX,
                            rightTipX: rightTipX,
                            spec: viewModel.spec
                        )
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            handleDragChanged(value, layout: layout)
                        }
                        .onEnded { value in
                            handleDragEnded(value, layout: layout)
                        }
                )

                ScrollWheelOverlay { dy, dx, isShift, isOption in
                    let dominant = abs(dy) >= abs(dx) ? dy : dx
                    guard abs(dominant) > 0.01 else { return }
                    let baseScale: Double
                    if isShift || isOption {
                        baseScale = viewModel.scaleType == .vernier ? 0.16 : 0.65
                    } else {
                        baseScale = viewModel.system == .metric ? 3.2 : 1.8
                    }
                    viewModel.applyContinuousDelta(Double(dominant) * baseScale)
                }
            }
        }
        .aspectRatio(designWidth / designHeight, contentMode: .fit)
    }

    // MARK: - Coordinate Mapping & Gestures

    private struct CanvasLayout {
        let scale: CGFloat
        let origin: CGPoint
    }

    private func computeLayout(in size: CGSize) -> CanvasLayout {
        let sx = size.width / designWidth
        let sy = size.height / designHeight
        let scale = min(sx, sy)
        let origin = CGPoint(
            x: (size.width - designWidth * scale) * 0.5,
            y: (size.height - designHeight * scale) * 0.5
        )
        return CanvasLayout(scale: scale, origin: origin)
    }

    private func toDesignPoint(_ point: CGPoint, layout: CanvasLayout) -> CGPoint {
        CGPoint(
            x: (point.x - layout.origin.x) / max(layout.scale, 0.001),
            y: (point.y - layout.origin.y) / max(layout.scale, 0.001)
        )
    }

    private func isPointOnLockNut(_ pt: CGPoint) -> Bool {
        let rect = CGRect(x: lockCenterX - 24, y: activeAxisY - 56, width: 48, height: 112)
        return rect.contains(pt)
    }

    private func handleDragChanged(_ value: DragGesture.Value, layout: CanvasLayout) {
        let startDesign = toDesignPoint(value.startLocation, layout: layout)
        if lastDragLocation == nil {
            if isPointOnLockNut(startDesign) && hypot(value.translation.width, value.translation.height) < 5 {
                lastDragLocation = value.location
                isDraggingThimble = false
                return
            }
            isDraggingThimble = true
            lastDragLocation = value.location
            viewModel.resetDragAccumulator()
            return
        }

        guard isDraggingThimble, let prev = lastDragLocation else { return }
        let dy = value.location.y - prev.y
        let dx = value.location.x - prev.x
        lastDragLocation = value.location

        let isShift = NSEvent.modifierFlags.contains(.shift)

        let verticalSensitivity: Double
        let horizontalSensitivity: Double
        if isShift {
            verticalSensitivity = viewModel.scaleType == .vernier ? 0.22 : 1.0
            horizontalSensitivity = viewModel.scaleType == .vernier ? 0.5 : 2.0
        } else {
            verticalSensitivity = viewModel.system == .metric ? 3.8 : 2.2
            horizontalSensitivity = viewModel.system == .metric ? 45.0 : 20.0
        }

        let delta: Double
        if abs(dx) > abs(dy) * 1.4 {
            delta = Double(dx) * horizontalSensitivity / Double(max(layout.scale, 0.25))
        } else {
            delta = Double(dy) * verticalSensitivity / Double(max(layout.scale, 0.25))
        }
        viewModel.applyContinuousDelta(delta)
    }

    private func handleDragEnded(_ value: DragGesture.Value, layout: CanvasLayout) {
        let startDesign = toDesignPoint(value.startLocation, layout: layout)
        let moved = hypot(value.translation.width, value.translation.height)
        if moved < 6 && isPointOnLockNut(startDesign) {
            viewModel.toggleLock()
        }
        lastDragLocation = nil
        isDraggingThimble = false
        viewModel.resetDragAccumulator()
    }

    // MARK: - Drawing: Outside Workpiece

    private func drawOutsideWorkpieceIfPresent(in context: inout GraphicsContext, axisY: CGFloat, spindleTipX: CGFloat) {
        guard let workpiece = viewModel.activeWorkpiece, workpiece.kind == .outside else { return }
        let spec = viewModel.spec
        let stopUnits = spec.rawUnits(fromMillimeters: workpiece.thicknessMm)
        let widthPx = max(6, CGFloat(Double(stopUnits) / Double(spec.maxRawUnits)) * maxTravelPx)
        let partHeight: CGFloat = 86
        let rect = CGRect(
            x: anvilFaceX,
            y: axisY - partHeight * 0.5,
            width: widthPx,
            height: partHeight
        )

        let colors = materialColors(for: workpiece.material)
        let rounded = Path(roundedRect: rect, cornerRadius: 3)
        context.fill(
            rounded,
            with: .linearGradient(
                Gradient(colors: colors),
                startPoint: CGPoint(x: rect.minX, y: rect.minY),
                endPoint: CGPoint(x: rect.minX, y: rect.maxY)
            )
        )
        context.stroke(rounded, with: .color(.black.opacity(0.45)), lineWidth: 1.2)

        if abs(spindleTipX - rect.maxX) < 1.2 {
            let contactPath = Path { p in
                p.move(to: CGPoint(x: rect.maxX, y: axisY - 14))
                p.addLine(to: CGPoint(x: rect.maxX, y: axisY + 14))
            }
            context.stroke(contactPath, with: .color(Color.orange.opacity(0.9)), lineWidth: 2.5)
        }

        if widthPx > 32 {
            let label = workpiece.isMystery ? "?" : "PART"
            let text = Text(label)
                .font(.system(size: workpiece.isMystery ? 18 : 9, weight: .bold, design: .rounded))
                .foregroundStyle(workpiece.material == .ceramic || workpiece.material == .anodizedAluminum ? Color.white.opacity(0.85) : Color.black.opacity(0.55))
            context.draw(text, at: CGPoint(x: rect.midX, y: rect.midY))
        }
    }

    // MARK: - Drawing: Inside Bore / Ring Gage Cutaway

    private func drawInsideBoreWorkpieceIfPresent(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        leftTipX: CGFloat,
        rightTipX: CGFloat
    ) {
        guard let workpiece = viewModel.activeWorkpiece, workpiece.kind == .inside else { return }
        let spec = viewModel.spec
        let stopUnits = spec.rawUnits(fromMillimeters: workpiece.thicknessMm)
        let stopTravel = CGFloat(Double(stopUnits) / Double(spec.maxRawUnits)) * maxTravelPx
        let boreLeftX = leftTipX
        let boreRightX = scaleStartX + stopTravel + insideRightAssemblyLength

        let wallThickness: CGFloat = 52
        let boreHeight: CGFloat = 204
        let topY = axisY - boreHeight * 0.5
        let bottomY = axisY + boreHeight * 0.5

        // Subtle interior cylinder cavity shading between the two bore walls
        let cavityRect = CGRect(x: boreLeftX, y: topY + 18, width: max(40, boreRightX - boreLeftX), height: boreHeight - 36)
        context.fill(
            Path(cavityRect),
            with: .linearGradient(
                Gradient(colors: [
                    Color.black.opacity(0.16),
                    Color.black.opacity(0.03),
                    Color.white.opacity(0.06),
                    Color.black.opacity(0.03),
                    Color.black.opacity(0.16)
                ]),
                startPoint: CGPoint(x: cavityRect.minX, y: cavityRect.minY),
                endPoint: CGPoint(x: cavityRect.minX, y: cavityRect.maxY)
            )
        )

        // Left & Right cutaway bore walls with section hatching
        let leftWall = CGRect(x: max(10, boreLeftX - wallThickness), y: topY, width: boreLeftX - max(10, boreLeftX - wallThickness), height: boreHeight)
        let rightWall = CGRect(x: boreRightX, y: topY, width: min(wallThickness, designWidth - 10 - boreRightX), height: boreHeight)
        let colors = materialColors(for: workpiece.material)

        for wall in [leftWall, rightWall] where wall.width > 4 {
            let p = Path(roundedRect: wall, cornerRadius: 4)
            context.fill(
                p,
                with: .linearGradient(
                    Gradient(colors: colors),
                    startPoint: CGPoint(x: wall.minX, y: wall.minY),
                    endPoint: CGPoint(x: wall.minX, y: wall.maxY)
                )
            )

            // 45-degree engineering section-cut hatch lines
            context.drawLayer { hatchLayer in
                hatchLayer.clip(to: p)
                for y in stride(from: wall.minY - wall.width, to: wall.maxY + wall.width, by: 11) {
                    let hLine = Path { hp in
                        hp.move(to: CGPoint(x: wall.minX - 4, y: y))
                        hp.addLine(to: CGPoint(x: wall.maxX + 4, y: y + wall.width + 8))
                    }
                    hatchLayer.stroke(hLine, with: .color(.black.opacity(0.20)), lineWidth: 1.0)
                }
            }
            context.stroke(p, with: .color(.black.opacity(0.5)), lineWidth: 1.3)
        }

        // Top & bottom bore rim lines connecting the cutaway walls
        let topRim = Path { p in
            p.move(to: CGPoint(x: leftWall.maxX, y: topY + 18))
            p.addLine(to: CGPoint(x: rightWall.minX, y: topY + 18))
        }
        let bottomRim = Path { p in
            p.move(to: CGPoint(x: leftWall.maxX, y: bottomY - 18))
            p.addLine(to: CGPoint(x: rightWall.minX, y: bottomY - 18))
        }
        context.stroke(topRim, with: .color(.black.opacity(0.28)), style: StrokeStyle(lineWidth: 1.2, dash: [6, 4]))
        context.stroke(bottomRim, with: .color(.black.opacity(0.28)), style: StrokeStyle(lineWidth: 1.2, dash: [6, 4]))

        // Bore header badge
        let boreTitle = workpiece.isMystery ? "MYSTERY BORE Ø (EXPAND TO CONTACT)" : "\(workpiece.name.uppercased())"
        let titleText = Text(boreTitle)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .foregroundStyle(.secondary)
        context.draw(titleText, at: CGPoint(x: (boreLeftX + boreRightX) * 0.5, y: topY + 8))

        // Contact glow on left wall (resting) and right wall (when expanded to contact!)
        let isContact = abs(rightTipX - boreRightX) < 1.3
        let leftContact = Path { p in
            p.move(to: CGPoint(x: boreLeftX, y: axisY - 15))
            p.addLine(to: CGPoint(x: boreLeftX, y: axisY + 15))
        }
        context.stroke(leftContact, with: .color(isContact ? Color.orange : Color.blue.opacity(0.6)), lineWidth: isContact ? 2.8 : 1.8)

        if isContact {
            let rightContact = Path { p in
                p.move(to: CGPoint(x: boreRightX, y: axisY - 16))
                p.addLine(to: CGPoint(x: boreRightX, y: axisY + 16))
            }
            context.stroke(rightContact, with: .color(Color.orange), lineWidth: 3.0)
        } else {
            // Subtle gap indicator showing clearance remaining before bore wall
            let gapLine = Path { p in
                p.move(to: CGPoint(x: rightTipX + 2, y: axisY))
                p.addLine(to: CGPoint(x: boreRightX - 2, y: axisY))
            }
            context.stroke(gapLine, with: .color(Color.blue.opacity(0.45)), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
        }
    }

    // MARK: - Drawing: Inside Micrometer Left Assembly (Tip + Extension Rod + Head)

    private func drawInsideLeftAssembly(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        leftTipX: CGFloat,
        spec: MicrometerSpec
    ) {
        // 1. Left spherical hardened carbide measuring tip (hemispherical dome facing LEFT)
        let tipW: CGFloat = 18
        let tipHalfH: CGFloat = 11
        let domePath = Path { p in
            p.move(to: CGPoint(x: leftTipX + tipW, y: axisY - tipHalfH))
            p.addLine(to: CGPoint(x: leftTipX + 9, y: axisY - tipHalfH))
            p.addCurve(
                to: CGPoint(x: leftTipX, y: axisY),
                control1: CGPoint(x: leftTipX + 3, y: axisY - tipHalfH),
                control2: CGPoint(x: leftTipX, y: axisY - 5)
            )
            p.addCurve(
                to: CGPoint(x: leftTipX + 9, y: axisY + tipHalfH),
                control1: CGPoint(x: leftTipX, y: axisY + 5),
                control2: CGPoint(x: leftTipX + 3, y: axisY + tipHalfH)
            )
            p.addLine(to: CGPoint(x: leftTipX + tipW, y: axisY + tipHalfH))
            p.closeSubpath()
        }
        context.fill(
            domePath,
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.30, green: 0.33, blue: 0.38),
                    Color(red: 0.56, green: 0.60, blue: 0.66),
                    Color(red: 0.22, green: 0.24, blue: 0.28)
                ]),
                startPoint: CGPoint(x: leftTipX, y: axisY - tipHalfH),
                endPoint: CGPoint(x: leftTipX, y: axisY + tipHalfH)
            )
        )
        context.stroke(domePath, with: .color(.black.opacity(0.5)), lineWidth: 1.0)

        let bodyStartX = leftTipX + tipW

        if spec.extensionRod.index > 0 {
            // 2A. Interchangeable Extension Rod coupled into chuck collar!
            let rodEndX: CGFloat = 314
            let rodRect = CGRect(x: bodyStartX, y: axisY - 15, width: rodEndX - bodyStartX, height: 30)
            fillCylinderMetal(in: &context, rect: rodRect, cornerRadius: 2, shiny: true)
            context.stroke(Path(rodRect), with: .color(.black.opacity(0.35)), lineWidth: 1.0)

            // Thermal-insulated enamel sleeve on the extension rod with rod length stamping
            let gripRect = CGRect(x: bodyStartX + 32, y: axisY - 21, width: rodEndX - bodyStartX - 64, height: 42)
            let gripColors: [Color] = spec.system == .metric
                ? [
                    Color(red: 0.23, green: 0.36, blue: 0.45),
                    Color(red: 0.16, green: 0.27, blue: 0.36),
                    Color(red: 0.10, green: 0.17, blue: 0.24)
                ]
                : [
                    Color(red: 0.27, green: 0.29, blue: 0.36),
                    Color(red: 0.19, green: 0.21, blue: 0.27),
                    Color(red: 0.12, green: 0.13, blue: 0.18)
                ]
            let gripPath = Path(roundedRect: gripRect, cornerRadius: 5)
            context.fill(
                gripPath,
                with: .linearGradient(
                    Gradient(colors: gripColors),
                    startPoint: CGPoint(x: gripRect.minX, y: gripRect.minY),
                    endPoint: CGPoint(x: gripRect.minX, y: gripRect.maxY)
                )
            )
            context.stroke(gripPath, with: .color(.white.opacity(0.22)), lineWidth: 1.0)

            let rodLabel = Text("EXT ROD \(spec.extensionRod.shortStamp(for: spec.system))")
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
            context.draw(rodLabel, at: CGPoint(x: gripRect.midX, y: gripRect.midY - 6))

            let rangeLabel = Text("Range \(spec.rangeBadge) • \(spec.resolutionBadge)")
                .font(.system(size: 8.8, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color(red: 0.76, green: 0.89, blue: 1.0))
            context.draw(rangeLabel, at: CGPoint(x: gripRect.midX, y: gripRect.midY + 8))

            // Knurled coupling chuck collar joining extension rod to micrometer head
            let chuckRect = CGRect(x: rodEndX, y: axisY - 26, width: 54, height: 52)
            fillCylinderMetal(in: &context, rect: chuckRect, cornerRadius: 4)
            for y in stride(from: chuckRect.minY + 5, to: chuckRect.maxY - 4, by: 5) {
                let kLine = Path { p in
                    p.move(to: CGPoint(x: chuckRect.minX + 5, y: y))
                    p.addLine(to: CGPoint(x: chuckRect.minX + 24, y: y))
                }
                context.stroke(kLine, with: .color(.black.opacity(0.24)), lineWidth: 1.0)
            }
            context.stroke(Path(roundedRect: chuckRect, cornerRadius: 4), with: .color(.black.opacity(0.4)), lineWidth: 1.0)
        } else {
            // 2B. Head Only (25–50 mm or 1–2"): compact stepped tubular head
            let shankRect = CGRect(x: bodyStartX, y: axisY - 15, width: 32, height: 30)
            fillCylinderMetal(in: &context, rect: shankRect, cornerRadius: 2, shiny: true)
            context.stroke(Path(shankRect), with: .color(.black.opacity(0.35)), lineWidth: 1.0)

            let headRect = CGRect(x: bodyStartX + 32, y: axisY - 27, width: 82, height: 54)
            let headColors: [Color] = spec.system == .metric
                ? [
                    Color(red: 0.23, green: 0.36, blue: 0.45),
                    Color(red: 0.16, green: 0.27, blue: 0.36),
                    Color(red: 0.10, green: 0.17, blue: 0.24)
                ]
                : [
                    Color(red: 0.27, green: 0.29, blue: 0.36),
                    Color(red: 0.19, green: 0.21, blue: 0.27),
                    Color(red: 0.12, green: 0.13, blue: 0.18)
                ]
            let headPath = Path(roundedRect: headRect, cornerRadius: 5)
            context.fill(
                headPath,
                with: .linearGradient(
                    Gradient(colors: headColors),
                    startPoint: CGPoint(x: headRect.minX, y: headRect.minY),
                    endPoint: CGPoint(x: headRect.minX, y: headRect.maxY)
                )
            )
            context.stroke(headPath, with: .color(.white.opacity(0.22)), lineWidth: 1.0)

            let rText = Text(spec.rangeBadge)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
            context.draw(rText, at: CGPoint(x: headRect.midX, y: headRect.midY - 8))

            let resText = Text(spec.resolutionBadge)
                .font(.system(size: 9.2, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color(red: 0.76, green: 0.89, blue: 1.0))
            context.draw(resText, at: CGPoint(x: headRect.midX, y: headRect.midY + 6))

            if spec.scaleType == .vernier {
                let vTag = Text("VERNIER")
                    .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.orange)
                context.draw(vTag, at: CGPoint(x: headRect.midX, y: headRect.midY + 18))
            }
        }
    }

    // MARK: - Drawing: Inside Thimble + Right Spherical Tip

    private func drawInsideThimbleAndTip(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        breakdown: ReadingBreakdown,
        thimbleEdgeX: CGFloat,
        contactPulse: Bool
    ) {
        let bevelW: CGFloat = 46
        let collarW: CGFloat = 22
        let knurlW: CGFloat = 128
        let capW: CGFloat = 22
        let tipW: CGFloat = 18

        // Beveled nose + collar + knurled thimble body
        drawBevelAndKnurledBody(
            in: &context,
            axisY: axisY,
            breakdown: breakdown,
            thimbleEdgeX: thimbleEdgeX,
            bevelW: bevelW,
            collarW: collarW,
            knurlW: knurlW
        )

        // Tapered steel end cap
        let capX = thimbleEdgeX + bevelW + collarW + knurlW
        let capPath = Path { p in
            p.move(to: CGPoint(x: capX, y: axisY - 26))
            p.addLine(to: CGPoint(x: capX + capW, y: axisY - 15))
            p.addLine(to: CGPoint(x: capX + capW, y: axisY + 15))
            p.addLine(to: CGPoint(x: capX, y: axisY + 26))
            p.closeSubpath()
        }
        context.fill(
            capPath,
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.68, green: 0.70, blue: 0.74),
                    Color(red: 0.94, green: 0.95, blue: 0.97),
                    Color(red: 0.50, green: 0.52, blue: 0.57)
                ]),
                startPoint: CGPoint(x: capX, y: axisY - 26),
                endPoint: CGPoint(x: capX, y: axisY + 26)
            )
        )
        context.stroke(capPath, with: .color(.black.opacity(0.4)), lineWidth: 1.0)

        // Right spherical hardened carbide measuring tip (hemispherical dome facing RIGHT!)
        let tipX = capX + capW
        let tipHalfH: CGFloat = 11
        let domePath = Path { p in
            p.move(to: CGPoint(x: tipX, y: axisY - tipHalfH))
            p.addLine(to: CGPoint(x: tipX + tipW - 9, y: axisY - tipHalfH))
            p.addCurve(
                to: CGPoint(x: tipX + tipW, y: axisY),
                control1: CGPoint(x: tipX + tipW - 3, y: axisY - tipHalfH),
                control2: CGPoint(x: tipX + tipW, y: axisY - 5)
            )
            p.addCurve(
                to: CGPoint(x: tipX + tipW - 9, y: axisY + tipHalfH),
                control1: CGPoint(x: tipX + tipW, y: axisY + 5),
                control2: CGPoint(x: tipX + tipW - 3, y: axisY + tipHalfH)
            )
            p.addLine(to: CGPoint(x: tipX, y: axisY + tipHalfH))
            p.closeSubpath()
        }
        context.fill(
            domePath,
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.30, green: 0.33, blue: 0.38),
                    Color(red: 0.56, green: 0.60, blue: 0.66),
                    Color(red: 0.22, green: 0.24, blue: 0.28)
                ]),
                startPoint: CGPoint(x: tipX, y: axisY - tipHalfH),
                endPoint: CGPoint(x: tipX, y: axisY + tipHalfH)
            )
        )
        context.stroke(
            domePath,
            with: .color(contactPulse ? Color.orange : Color.black.opacity(0.5)),
            lineWidth: contactPulse ? 2.2 : 1.0
        )
    }

    private func drawInsideSpanDimensionGuide(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        leftTipX: CGFloat,
        rightTipX: CGFloat,
        spec: MicrometerSpec
    ) {
        let guideY = axisY + 128

        // Extension witness lines down from both spherical tips
        let leftWitness = Path { p in
            p.move(to: CGPoint(x: leftTipX, y: axisY + 18))
            p.addLine(to: CGPoint(x: leftTipX, y: guideY + 6))
        }
        let rightWitness = Path { p in
            p.move(to: CGPoint(x: rightTipX, y: axisY + 18))
            p.addLine(to: CGPoint(x: rightTipX, y: guideY + 6))
        }
        context.stroke(leftWitness, with: .color(.secondary.opacity(0.35)), style: StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
        context.stroke(rightWitness, with: .color(.secondary.opacity(0.35)), style: StrokeStyle(lineWidth: 1.0, dash: [3, 3]))

        // Horizontal dimension line with arrowheads
        let spanLine = Path { p in
            p.move(to: CGPoint(x: leftTipX + 2, y: guideY))
            p.addLine(to: CGPoint(x: rightTipX - 2, y: guideY))
            // Left arrow
            p.move(to: CGPoint(x: leftTipX + 9, y: guideY - 4))
            p.addLine(to: CGPoint(x: leftTipX + 1, y: guideY))
            p.addLine(to: CGPoint(x: leftTipX + 9, y: guideY + 4))
            // Right arrow
            p.move(to: CGPoint(x: rightTipX - 9, y: guideY - 4))
            p.addLine(to: CGPoint(x: rightTipX - 1, y: guideY))
            p.addLine(to: CGPoint(x: rightTipX - 9, y: guideY + 4))
        }
        context.stroke(spanLine, with: .color(.secondary.opacity(0.60)), lineWidth: 1.2)

        let textStr = viewModel.effectiveReadoutHidden
            ? "INSIDE MEASURING SPAN (\(spec.rangeBadge))"
            : "INSIDE SPAN: \(viewModel.breakdown.formattedTotal)   (\(spec.rangeBadge))"
        let label = Text(textStr)
            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(.secondary)
        let midX = (leftTipX + rightTipX) * 0.5
        context.draw(label, at: CGPoint(x: midX, y: guideY + 15))
    }

    // MARK: - Drawing: Outside C-Frame

    private func drawCFrame(in context: inout GraphicsContext, axisY: CGFloat, spec: MicrometerSpec) {
        let outerPath = Path { p in
            p.move(to: CGPoint(x: 132, y: axisY - 22))
            p.addLine(to: CGPoint(x: 100, y: axisY - 22))
            p.addCurve(
                to: CGPoint(x: 34, y: 185),
                control1: CGPoint(x: 56, y: axisY - 22),
                control2: CGPoint(x: 34, y: 135)
            )
            p.addCurve(
                to: CGPoint(x: 205, y: 334),
                control1: CGPoint(x: 34, y: 280),
                control2: CGPoint(x: 108, y: 334)
            )
            p.addCurve(
                to: CGPoint(x: 368, y: 175),
                control1: CGPoint(x: 306, y: 334),
                control2: CGPoint(x: 368, y: 274)
            )
            p.addLine(to: CGPoint(x: 368, y: axisY - 24))
            p.addLine(to: CGPoint(x: 334, y: axisY - 24))
            p.addLine(to: CGPoint(x: 334, y: axisY + 26))
            p.addCurve(
                to: CGPoint(x: 205, y: 272),
                control1: CGPoint(x: 334, y: 215),
                control2: CGPoint(x: 280, y: 272)
            )
            p.addCurve(
                to: CGPoint(x: 92, y: 184),
                control1: CGPoint(x: 132, y: 272),
                control2: CGPoint(x: 92, y: 230)
            )
            p.addCurve(
                to: CGPoint(x: 132, y: axisY + 22),
                control1: CGPoint(x: 92, y: 152),
                control2: CGPoint(x: 108, y: axisY + 22)
            )
            p.closeSubpath()
        }

        let frameColors: [Color] = spec.system == .metric
            ? [
                Color(red: 0.24, green: 0.36, blue: 0.44),
                Color(red: 0.17, green: 0.27, blue: 0.35),
                Color(red: 0.11, green: 0.18, blue: 0.24)
            ]
            : [
                Color(red: 0.26, green: 0.28, blue: 0.34),
                Color(red: 0.18, green: 0.20, blue: 0.26),
                Color(red: 0.12, green: 0.13, blue: 0.18)
            ]

        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.35), radius: 7, x: 0, y: 5))
            layer.fill(
                outerPath,
                with: .linearGradient(
                    Gradient(colors: frameColors),
                    startPoint: CGPoint(x: 40, y: 100),
                    endPoint: CGPoint(x: 320, y: 330)
                )
            )
        }

        context.stroke(outerPath, with: .color(.white.opacity(0.24)), lineWidth: 1.6)

        let webPath = Path { p in
            p.move(to: CGPoint(x: 68, y: 182))
            p.addCurve(
                to: CGPoint(x: 205, y: 304),
                control1: CGPoint(x: 68, y: 260),
                control2: CGPoint(x: 128, y: 304)
            )
            p.addCurve(
                to: CGPoint(x: 344, y: 192),
                control1: CGPoint(x: 286, y: 304),
                control2: CGPoint(x: 344, y: 256)
            )
        }
        context.stroke(
            webPath,
            with: .color(.black.opacity(0.26)),
            style: StrokeStyle(lineWidth: 22, lineCap: .round)
        )
        context.stroke(
            webPath,
            with: .color(.white.opacity(0.08)),
            style: StrokeStyle(lineWidth: 2, lineCap: .round)
        )

        let badgeY: CGFloat = 304
        let rangeText = Text(spec.rangeBadge)
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.90))
        context.draw(rangeText, at: CGPoint(x: 170, y: badgeY - 4))

        let resText = Text(spec.resolutionBadge)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(Color(red: 0.74, green: 0.88, blue: 1.0).opacity(0.92))
        context.draw(resText, at: CGPoint(x: 248, y: badgeY - 4))

        if spec.scaleType == .vernier {
            let pillRect = CGRect(x: 174, y: badgeY + 7, width: 64, height: 15)
            let pill = Path(roundedRect: pillRect, cornerRadius: 4)
            context.fill(pill, with: .color(Color.orange.opacity(0.88)))
            let vText = Text("VERNIER")
                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.85))
            context.draw(vText, at: CGPoint(x: pillRect.midX, y: pillRect.midY))
        }

        let leftBoss = CGRect(x: 122, y: axisY - 22, width: 16, height: 44)
        let rightBoss = CGRect(x: 334, y: axisY - 25, width: 34, height: 50)
        fillCylinderMetal(in: &context, rect: leftBoss, cornerRadius: 3)
        fillCylinderMetal(in: &context, rect: rightBoss, cornerRadius: 3)
    }

    // MARK: - Drawing: Outside Anvil & Spindle

    private func drawAnvil(in context: inout GraphicsContext, axisY: CGFloat) {
        let anvilBody = CGRect(x: 138, y: axisY - 12, width: 15, height: 24)
        fillCylinderMetal(in: &context, rect: anvilBody, cornerRadius: 1)

        let tip = CGRect(x: 152, y: axisY - 11.5, width: 4, height: 23)
        context.fill(Path(tip), with: .color(Color(red: 0.25, green: 0.27, blue: 0.30)))
        context.stroke(Path(tip), with: .color(.black.opacity(0.4)), lineWidth: 0.7)
    }

    private func drawSpindle(in context: inout GraphicsContext, axisY: CGFloat, tipX: CGFloat) {
        let spindleRightX: CGFloat = 336
        let width = max(4, spindleRightX - tipX)
        let spindleRect = CGRect(x: tipX, y: axisY - 11.5, width: width, height: 23)
        fillCylinderMetal(in: &context, rect: spindleRect, cornerRadius: 1, shiny: true)

        let tip = CGRect(x: tipX, y: axisY - 11.5, width: 4, height: 23)
        context.fill(Path(tip), with: .color(Color(red: 0.25, green: 0.27, blue: 0.30)))
        context.stroke(Path(spindleRect), with: .color(.black.opacity(0.32)), lineWidth: 0.9)
    }

    // MARK: - Drawing: Lock Nut

    private func drawLockNut(in context: inout GraphicsContext, axisY: CGFloat, isLocked: Bool, warningPulse: Bool) {
        let ringRect = CGRect(x: lockCenterX - 14, y: axisY - 30, width: 28, height: 60)
        fillCylinderMetal(in: &context, rect: ringRect, cornerRadius: 4)

        for y in stride(from: ringRect.minY + 4, to: ringRect.maxY - 3, by: 4.5) {
            let line = Path { p in
                p.move(to: CGPoint(x: ringRect.minX + 3, y: y))
                p.addLine(to: CGPoint(x: ringRect.maxX - 3, y: y))
            }
            context.stroke(line, with: .color(.black.opacity(0.24)), lineWidth: 1.0)
        }

        let leverTipY: CGFloat = isLocked ? (axisY + 46) : (axisY - 46)
        let leverRect = CGRect(
            x: lockCenterX - 5.5,
            y: min(axisY, leverTipY),
            width: 11,
            height: abs(leverTipY - axisY)
        )
        let leverPath = Path(roundedRect: leverRect, cornerRadius: 5)
        let leverColor: Color = warningPulse
            ? Color.red
            : (isLocked ? Color(red: 0.88, green: 0.32, blue: 0.24) : Color(red: 0.65, green: 0.68, blue: 0.72))
        context.fill(leverPath, with: .color(leverColor))
        context.stroke(leverPath, with: .color(.black.opacity(0.45)), lineWidth: 1.0)

        let cap = CGRect(x: lockCenterX - 7, y: axisY - 7, width: 14, height: 14)
        context.fill(Path(ellipseIn: cap), with: .color(Color(red: 0.35, green: 0.38, blue: 0.42)))
        context.stroke(Path(ellipseIn: cap), with: .color(.white.opacity(0.35)), lineWidth: 1.0)

        let lockLabel = Text(isLocked ? "LOCKED" : "LOCK")
            .font(.system(size: 8.5, weight: .bold, design: .rounded))
            .foregroundStyle(isLocked ? Color.red.opacity(0.92) : Color.secondary.opacity(0.75))
        context.draw(lockLabel, at: CGPoint(x: lockCenterX, y: axisY + 62))
    }

    // MARK: - Shared Cylindrical Projection (Exact Vernier ↔ Thimble Collinearity)

    private func projectedY(
        offset u: Double,
        axisY: CGFloat,
        spec: MicrometerSpec,
        halfHeight: CGFloat
    ) -> (y: CGFloat, cosAlpha: CGFloat)? {
        if spec.scaleType == .vernier {
            let datumY = axisY + halfHeight * 0.44
            let uCenter = 3.8
            let anglePerDiv = 0.105
            let alpha = (u - uCenter) * anglePerDiv
            guard abs(alpha) < 1.25 else { return nil }
            let scaleY = Double(halfHeight) * 1.48
            let yCenter = Double(datumY) - sin((0.0 - uCenter) * anglePerDiv) * scaleY * -1.0
            let y = yCenter - sin(alpha) * scaleY
            let yZero = yCenter - sin(-uCenter * anglePerDiv) * scaleY
            let correctedY = CGFloat(y - (yZero - Double(datumY)))
            guard correctedY >= axisY - halfHeight + 2.5 && correctedY <= axisY + halfHeight - 2.5 else {
                return nil
            }
            return (correctedY, CGFloat(cos(alpha)))
        } else {
            let datumY = axisY
            let count = Double(spec.thimbleDivisionCount)
            let phi = u * (2.0 * .pi / count)
            guard abs(phi) < 1.38 else { return nil }
            let y = datumY - halfHeight * 0.94 * CGFloat(sin(phi))
            return (y, CGFloat(cos(phi)))
        }
    }

    private func datumLineY(axisY: CGFloat, for spec: MicrometerSpec) -> CGFloat {
        spec.scaleType == .vernier ? (axisY + sleeveHalfH * 0.44) : axisY
    }

    // MARK: - Drawing: Sleeve (Shared by Outside & Inside Micrometers)

    private func drawSleeve(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        breakdown: ReadingBreakdown,
        thimbleEdgeX: CGFloat
    ) {
        let spec = breakdown.spec
        let sleeveLeftX: CGFloat = 398
        let sleeveWidth = max(10, thimbleEdgeX - sleeveLeftX + 12)
        let sleeveRect = CGRect(
            x: sleeveLeftX,
            y: axisY - sleeveHalfH,
            width: sleeveWidth,
            height: sleeveHalfH * 2
        )

        fillCylinderMetal(in: &context, rect: sleeveRect, cornerRadius: 2, satin: true)
        context.stroke(Path(sleeveRect), with: .color(.black.opacity(0.35)), lineWidth: 1.0)

        let clipRect = CGRect(
            x: sleeveLeftX,
            y: axisY - sleeveHalfH,
            width: max(0, thimbleEdgeX - sleeveLeftX + 0.3),
            height: sleeveHalfH * 2
        )

        context.drawLayer { clipped in
            clipped.clip(to: Path(clipRect))

            let datumY = datumLineY(axisY: axisY, for: spec)

            let datumPath = Path { p in
                p.move(to: CGPoint(x: scaleStartX - 8, y: datumY))
                p.addLine(to: CGPoint(x: scaleStartX + maxTravelPx + 10, y: datumY))
            }
            clipped.stroke(datumPath, with: .color(Color.black.opacity(0.88)), lineWidth: 1.25)

            switch (spec.system, spec.scaleType) {
            case (.metric, .standard):
                drawMetricStandardSleeveTicks(in: &clipped, datumY: datumY)
            case (.metric, .vernier):
                drawMetricVernierSleeveTicks(in: &clipped, datumY: datumY)
            case (.imperial, .standard):
                drawImperialStandardSleeveTicks(in: &clipped, datumY: datumY)
            case (.imperial, .vernier):
                drawImperialVernierSleeveTicks(in: &clipped, datumY: datumY)
            }

            if spec.scaleType == .vernier {
                drawSleeveVernierLines(
                    in: &clipped,
                    axisY: axisY,
                    spec: spec,
                    breakdown: breakdown,
                    thimbleEdgeX: thimbleEdgeX
                )
            }
        }
    }

    private func drawMetricStandardSleeveTicks(in context: inout GraphicsContext, datumY: CGFloat) {
        let pxPerMm = maxTravelPx / 25.0
        for mm in 0...25 {
            let x = scaleStartX + CGFloat(mm) * pxPerMm
            let isFive = mm % 5 == 0
            let h: CGFloat = isFive ? 17 : 11
            let tick = Path { p in
                p.move(to: CGPoint(x: x, y: datumY))
                p.addLine(to: CGPoint(x: x, y: datumY - h))
            }
            context.stroke(tick, with: .color(.black.opacity(0.88)), lineWidth: isFive ? 1.2 : 0.9)

            if isFive {
                let label = Text("\(mm)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.black.opacity(0.88))
                context.draw(label, at: CGPoint(x: x, y: datumY - 26))
            }

            if mm < 25 {
                let hx = x + pxPerMm * 0.5
                let halfTick = Path { p in
                    p.move(to: CGPoint(x: hx, y: datumY))
                    p.addLine(to: CGPoint(x: hx, y: datumY + 11))
                }
                context.stroke(halfTick, with: .color(.black.opacity(0.82)), lineWidth: 0.9)
            }
        }
    }

    private func drawMetricVernierSleeveTicks(in context: inout GraphicsContext, datumY: CGFloat) {
        let pxPerMm = maxTravelPx / 25.0
        for mm in 0...25 {
            let x = scaleStartX + CGFloat(mm) * pxPerMm
            let isFive = mm % 5 == 0
            let h: CGFloat = isFive ? 11.5 : 8.5
            let tick = Path { p in
                p.move(to: CGPoint(x: x, y: datumY))
                p.addLine(to: CGPoint(x: x, y: datumY + h))
            }
            context.stroke(tick, with: .color(.black.opacity(0.88)), lineWidth: isFive ? 1.15 : 0.85)

            if isFive {
                let label = Text("\(mm)")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.black.opacity(0.88))
                context.draw(label, at: CGPoint(x: x, y: datumY + 17.5))
            }

            if mm < 25 {
                let hx = x + pxPerMm * 0.5
                let halfTick = Path { p in
                    p.move(to: CGPoint(x: hx, y: datumY))
                    p.addLine(to: CGPoint(x: hx, y: datumY + 5.5))
                }
                context.stroke(halfTick, with: .color(.black.opacity(0.75)), lineWidth: 0.8)
            }
        }
    }

    private func drawImperialStandardSleeveTicks(in context: inout GraphicsContext, datumY: CGFloat) {
        let pxPerQuarter = maxTravelPx / 40.0
        for i in 0...40 {
            let x = scaleStartX + CGFloat(i) * pxPerQuarter
            let mod4 = i % 4
            let isMajor = mod4 == 0
            let isMid = mod4 == 2
            let h: CGFloat = isMajor ? 18 : (isMid ? 12.5 : 9)
            let tick = Path { p in
                p.move(to: CGPoint(x: x, y: datumY))
                p.addLine(to: CGPoint(x: x, y: datumY - h))
            }
            context.stroke(tick, with: .color(.black.opacity(0.88)), lineWidth: isMajor ? 1.2 : 0.85)

            if isMajor {
                let digit = (i / 4) % 10
                let label = Text("\(digit)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.black.opacity(0.88))
                context.draw(label, at: CGPoint(x: x, y: datumY - 26))
            }
        }
    }

    private func drawImperialVernierSleeveTicks(in context: inout GraphicsContext, datumY: CGFloat) {
        let pxPerQuarter = maxTravelPx / 40.0
        for i in 0...40 {
            let x = scaleStartX + CGFloat(i) * pxPerQuarter
            let mod4 = i % 4
            let isMajor = mod4 == 0
            let isMid = mod4 == 2
            let h: CGFloat = isMajor ? 11.5 : (isMid ? 8.0 : 5.5)
            let tick = Path { p in
                p.move(to: CGPoint(x: x, y: datumY))
                p.addLine(to: CGPoint(x: x, y: datumY + h))
            }
            context.stroke(tick, with: .color(.black.opacity(0.88)), lineWidth: isMajor ? 1.15 : 0.8)

            if isMajor {
                let digit = (i / 4) % 10
                let label = Text("\(digit)")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.black.opacity(0.88))
                context.draw(label, at: CGPoint(x: x, y: datumY + 17.5))
            }
        }
    }

    private func drawSleeveVernierLines(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        spec: MicrometerSpec,
        breakdown: ReadingBreakdown,
        thimbleEdgeX: CGFloat
    ) {
        let showGuide = viewModel.showAlignmentGuides && !viewModel.effectiveReadoutHidden
        let vernierStartX = scaleStartX - 10

        for n in 0...10 {
            let u = ReadingBreakdown.vernierLineOffset(line: n)
            guard let proj = projectedY(offset: u, axisY: axisY, spec: spec, halfHeight: sleeveHalfH) else { continue }
            let isMatch = showGuide && (n == breakdown.vernierDivision || (breakdown.vernierDivision == 0 && n == 10))

            let linePath = Path { p in
                p.move(to: CGPoint(x: vernierStartX + 10, y: proj.y))
                p.addLine(to: CGPoint(x: thimbleEdgeX + 2, y: proj.y))
            }
            let strokeColor: Color = isMatch ? Color.orange : Color.black.opacity(0.68 * Double(proj.cosAlpha))
            context.stroke(linePath, with: .color(strokeColor), lineWidth: isMatch ? 1.5 : 0.75)

            let digit = n % 10
            if n % 2 == 0 || isMatch {
                let lbl = Text("\(digit)")
                    .font(.system(size: 7.2, weight: isMatch ? .heavy : .semibold, design: .monospaced))
                    .foregroundStyle(isMatch ? Color.orange : Color.black.opacity(0.75))
                context.draw(lbl, at: CGPoint(x: vernierStartX + 3, y: proj.y))
            }
        }
    }

    // MARK: - Drawing: Shared Bevel & Knurled Body + Outside Ratchet Stop

    private func drawBevelAndKnurledBody(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        breakdown: ReadingBreakdown,
        thimbleEdgeX: CGFloat,
        bevelW: CGFloat,
        collarW: CGFloat,
        knurlW: CGFloat
    ) {
        let bevelPath = Path { p in
            p.move(to: CGPoint(x: thimbleEdgeX, y: axisY - sleeveHalfH))
            p.addLine(to: CGPoint(x: thimbleEdgeX + bevelW, y: axisY - thimbleHalfH))
            p.addLine(to: CGPoint(x: thimbleEdgeX + bevelW, y: axisY + thimbleHalfH))
            p.addLine(to: CGPoint(x: thimbleEdgeX, y: axisY + sleeveHalfH))
            p.closeSubpath()
        }

        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.28), radius: 5, x: 2, y: 3))
            layer.fill(
                bevelPath,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.74, green: 0.76, blue: 0.79),
                        Color(red: 0.96, green: 0.97, blue: 0.98),
                        Color(red: 0.85, green: 0.87, blue: 0.89),
                        Color(red: 0.56, green: 0.58, blue: 0.62),
                        Color(red: 0.38, green: 0.40, blue: 0.44)
                    ]),
                    startPoint: CGPoint(x: thimbleEdgeX, y: axisY - thimbleHalfH),
                    endPoint: CGPoint(x: thimbleEdgeX, y: axisY + thimbleHalfH)
                )
            )
        }
        context.stroke(bevelPath, with: .color(.black.opacity(0.42)), lineWidth: 1.0)

        context.drawLayer { bevelClipped in
            bevelClipped.clip(to: bevelPath)
            drawThimbleGraduations(
                in: &bevelClipped,
                axisY: axisY,
                breakdown: breakdown,
                thimbleEdgeX: thimbleEdgeX,
                bevelW: bevelW
            )
        }

        let collarX = thimbleEdgeX + bevelW
        let collarRect = CGRect(x: collarX, y: axisY - thimbleHalfH, width: collarW, height: thimbleHalfH * 2)
        fillCylinderMetal(in: &context, rect: collarRect, cornerRadius: 0, satin: true)
        context.stroke(Path(collarRect), with: .color(.black.opacity(0.28)), lineWidth: 0.8)

        let knurlX = collarX + collarW
        let knurlRect = CGRect(x: knurlX, y: axisY - thimbleHalfH, width: knurlW, height: thimbleHalfH * 2)
        fillCylinderMetal(in: &context, rect: knurlRect, cornerRadius: 3)

        let revPhase = breakdown.totalRevolutions.truncatingRemainder(dividingBy: 1.0)
        let knurlShift = CGFloat(revPhase * 36.0)
        context.drawLayer { knurlLayer in
            knurlLayer.clip(to: Path(roundedRect: knurlRect.insetBy(dx: 3, dy: 2), cornerRadius: 2))
            let spacing: CGFloat = 9
            for x in stride(from: knurlRect.minX - knurlRect.height, to: knurlRect.maxX + knurlRect.height, by: spacing) {
                let diag1 = Path { p in
                    p.move(to: CGPoint(x: x, y: knurlRect.minY - 36 + knurlShift))
                    p.addLine(to: CGPoint(x: x + knurlRect.height + 72, y: knurlRect.maxY + 36 + knurlShift))
                }
                let diag2 = Path { p in
                    p.move(to: CGPoint(x: x + knurlRect.height + 72, y: knurlRect.minY - 36 + knurlShift))
                    p.addLine(to: CGPoint(x: x, y: knurlRect.maxY + 36 + knurlShift))
                }
                knurlLayer.stroke(diag1, with: .color(.black.opacity(0.22)), lineWidth: 0.9)
                knurlLayer.stroke(diag2, with: .color(.white.opacity(0.22)), lineWidth: 0.8)
            }
        }
        context.stroke(Path(roundedRect: knurlRect, cornerRadius: 3), with: .color(.black.opacity(0.4)), lineWidth: 1.0)
    }

    private func drawOutsideThimbleAndRatchet(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        breakdown: ReadingBreakdown,
        thimbleEdgeX: CGFloat,
        ratchetPulse: Bool
    ) {
        let bevelW: CGFloat = 46
        let collarW: CGFloat = 22
        let knurlW: CGFloat = 148
        let ratchetNeckW: CGFloat = 14
        let ratchetBodyW: CGFloat = 42

        drawBevelAndKnurledBody(
            in: &context,
            axisY: axisY,
            breakdown: breakdown,
            thimbleEdgeX: thimbleEdgeX,
            bevelW: bevelW,
            collarW: collarW,
            knurlW: knurlW
        )

        let neckX = thimbleEdgeX + bevelW + collarW + knurlW
        let neckRect = CGRect(x: neckX, y: axisY - 22, width: ratchetNeckW, height: 44)
        fillCylinderMetal(in: &context, rect: neckRect, cornerRadius: 1, shiny: true)

        let ratchetX = neckX + ratchetNeckW
        let ratchetRect = CGRect(x: ratchetX, y: axisY - 27, width: ratchetBodyW, height: 54)
        fillCylinderMetal(in: &context, rect: ratchetRect, cornerRadius: 5)

        let revPhase = breakdown.totalRevolutions.truncatingRemainder(dividingBy: 1.0)
        let fluteShift = CGFloat(revPhase * 16.0).truncatingRemainder(dividingBy: 5.5)
        context.drawLayer { rLayer in
            rLayer.clip(to: Path(roundedRect: ratchetRect.insetBy(dx: 4, dy: 2), cornerRadius: 3))
            for y in stride(from: ratchetRect.minY - 8 + fluteShift, to: ratchetRect.maxY + 8, by: 5.5) {
                let flute = Path { p in
                    p.move(to: CGPoint(x: ratchetRect.minX + 4, y: y))
                    p.addLine(to: CGPoint(x: ratchetRect.maxX - 4, y: y))
                }
                rLayer.stroke(flute, with: .color(.black.opacity(0.28)), lineWidth: 1.1)
            }
        }
        context.stroke(
            Path(roundedRect: ratchetRect, cornerRadius: 5),
            with: .color(ratchetPulse ? Color.orange : Color.black.opacity(0.45)),
            lineWidth: ratchetPulse ? 2.2 : 1.0
        )
    }

    private func drawThimbleGraduations(
        in context: inout GraphicsContext,
        axisY: CGFloat,
        breakdown: ReadingBreakdown,
        thimbleEdgeX: CGFloat,
        bevelW: CGFloat
    ) {
        let spec = breakdown.spec
        let count = spec.thimbleDivisionCount
        let showGuide = viewModel.showAlignmentGuides && !viewModel.effectiveReadoutHidden

        for mark in 0..<count {
            let offset = breakdown.thimbleMarkOffset(mark: mark)
            guard let proj = projectedY(offset: offset, axisY: axisY, spec: spec, halfHeight: sleeveHalfH) else { continue }

            let isFive = mark % 5 == 0
            let isCoinciding = showGuide && spec.scaleType == .vernier && mark == breakdown.coincidingThimbleMark
            let isBaseMark = showGuide && mark == breakdown.thimbleDivision

            let tickLen: CGFloat = isFive ? 18 : 11
            let tick = Path { p in
                p.move(to: CGPoint(x: thimbleEdgeX, y: proj.y))
                p.addLine(to: CGPoint(x: thimbleEdgeX + tickLen, y: proj.y))
            }

            let color: Color
            let lineWidth: CGFloat
            if isCoinciding {
                color = .orange
                lineWidth = 1.8
            } else if isBaseMark {
                color = Color(red: 0.05, green: 0.52, blue: 0.42)
                lineWidth = 1.6
            } else {
                color = Color.black.opacity(0.86 * Double(max(0.25, proj.cosAlpha)))
                lineWidth = isFive ? 1.25 : 0.85
            }

            context.stroke(tick, with: .color(color), lineWidth: lineWidth)

            if isFive && proj.cosAlpha > 0.35 {
                let label = Text("\(mark)")
                    .font(.system(size: max(7.5, 10.2 * proj.cosAlpha), weight: .semibold, design: .monospaced))
                    .foregroundStyle(isCoinciding ? Color.orange : Color.black.opacity(0.88 * Double(proj.cosAlpha)))
                context.draw(label, at: CGPoint(x: thimbleEdgeX + bevelW - 14, y: proj.y))
            }
        }
    }

    // MARK: - Material & Metallic Shading Helpers

    private func materialColors(for material: WorkpieceMaterial) -> [Color] {
        switch material {
        case .steel:
            return [
                Color(red: 0.72, green: 0.76, blue: 0.80),
                Color(red: 0.93, green: 0.95, blue: 0.97),
                Color(red: 0.58, green: 0.62, blue: 0.67),
                Color(red: 0.44, green: 0.47, blue: 0.52)
            ]
        case .brass:
            return [
                Color(red: 0.82, green: 0.67, blue: 0.30),
                Color(red: 0.98, green: 0.88, blue: 0.54),
                Color(red: 0.72, green: 0.55, blue: 0.20),
                Color(red: 0.52, green: 0.39, blue: 0.13)
            ]
        case .copper:
            return [
                Color(red: 0.82, green: 0.49, blue: 0.35),
                Color(red: 0.96, green: 0.68, blue: 0.54),
                Color(red: 0.69, green: 0.36, blue: 0.24),
                Color(red: 0.49, green: 0.24, blue: 0.16)
            ]
        case .ceramic:
            return [
                Color(red: 0.22, green: 0.23, blue: 0.26),
                Color(red: 0.38, green: 0.40, blue: 0.44),
                Color(red: 0.16, green: 0.17, blue: 0.20),
                Color(red: 0.11, green: 0.12, blue: 0.14)
            ]
        case .anodizedAluminum:
            return [
                Color(red: 0.24, green: 0.47, blue: 0.72),
                Color(red: 0.45, green: 0.69, blue: 0.92),
                Color(red: 0.18, green: 0.37, blue: 0.58),
                Color(red: 0.12, green: 0.26, blue: 0.43)
            ]
        }
    }

    private func fillCylinderMetal(
        in context: inout GraphicsContext,
        rect: CGRect,
        cornerRadius: CGFloat,
        satin: Bool = false,
        shiny: Bool = false
    ) {
        let colors: [Color]
        if satin {
            colors = [
                Color(red: 0.78, green: 0.80, blue: 0.83),
                Color(red: 0.96, green: 0.97, blue: 0.98),
                Color(red: 0.88, green: 0.89, blue: 0.91),
                Color(red: 0.68, green: 0.70, blue: 0.73),
                Color(red: 0.50, green: 0.52, blue: 0.56)
            ]
        } else if shiny {
            colors = [
                Color(red: 0.62, green: 0.65, blue: 0.70),
                Color(red: 0.98, green: 0.99, blue: 1.00),
                Color(red: 0.74, green: 0.77, blue: 0.82),
                Color(red: 0.42, green: 0.45, blue: 0.50),
                Color(red: 0.68, green: 0.71, blue: 0.76)
            ]
        } else {
            colors = [
                Color(red: 0.66, green: 0.69, blue: 0.73),
                Color(red: 0.92, green: 0.93, blue: 0.95),
                Color(red: 0.76, green: 0.78, blue: 0.81),
                Color(red: 0.52, green: 0.54, blue: 0.58),
                Color(red: 0.36, green: 0.38, blue: 0.42)
            ]
        }

        let path = Path(roundedRect: rect, cornerRadius: cornerRadius)
        context.fill(
            path,
            with: .linearGradient(
                Gradient(colors: colors),
                startPoint: CGPoint(x: rect.minX, y: rect.minY),
                endPoint: CGPoint(x: rect.minX, y: rect.maxY)
            )
        )
    }
}
