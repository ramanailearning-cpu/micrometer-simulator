import AppKit
import CoreGraphics
import Foundation

// Renders a crisp 1024x1024 macOS app icon featuring a precision outside micrometer.
let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon1024.png"
let size = 1024

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Failed to create CGContext\n", stderr)
    exit(1)
}

let rect = CGRect(x: 0, y: 0, width: size, height: size)

// Rounded squircle icon background
let insetRect = rect.insetBy(dx: 72, dy: 72)
let bgPath = CGPath(roundedRect: insetRect, cornerWidth: 196, cornerHeight: 196, transform: nil)
ctx.saveGState()
ctx.addPath(bgPath)
ctx.clip()

let bgColors = [
    CGColor(red: 0.11, green: 0.17, blue: 0.24, alpha: 1.0),
    CGColor(red: 0.06, green: 0.09, blue: 0.14, alpha: 1.0)
] as CFArray
if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(size)), end: CGPoint(x: CGFloat(size), y: 0), options: [])
}

// Subtle blueprint grid lines
ctx.setStrokeColor(CGColor(red: 0.45, green: 0.72, blue: 0.95, alpha: 0.09))
ctx.setLineWidth(2)
for p in stride(from: 120, through: 904, by: 64) {
    ctx.move(to: CGPoint(x: CGFloat(p), y: 72))
    ctx.addLine(to: CGPoint(x: CGFloat(p), y: 952))
    ctx.move(to: CGPoint(x: 72, y: CGFloat(p)))
    ctx.addLine(to: CGPoint(x: 952, y: CGFloat(p)))
}
ctx.strokePath()

// Subtle inner rim highlight
ctx.addPath(bgPath)
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
ctx.setLineWidth(6)
ctx.strokePath()

// Draw stylized precision C-Frame outside micrometer
let axisY: CGFloat = 600

// C-Frame arc
let cFrame = CGMutablePath()
cFrame.move(to: CGPoint(x: 245, y: axisY + 34))
cFrame.addLine(to: CGPoint(x: 215, y: axisY + 34))
cFrame.addCurve(to: CGPoint(x: 148, y: 470), control1: CGPoint(x: 165, y: axisY + 34), control2: CGPoint(x: 148, y: 560))
cFrame.addCurve(to: CGPoint(x: 340, y: 242), control1: CGPoint(x: 148, y: 315), control2: CGPoint(x: 225, y: 242))
cFrame.addCurve(to: CGPoint(x: 525, y: 490), control1: CGPoint(x: 460, y: 242), control2: CGPoint(x: 525, y: 340))
cFrame.addLine(to: CGPoint(x: 525, y: axisY + 38))
cFrame.addLine(to: CGPoint(x: 465, y: axisY + 38))
cFrame.addLine(to: CGPoint(x: 465, y: axisY - 40))
cFrame.addCurve(to: CGPoint(x: 340, y: 332), control1: CGPoint(x: 465, y: 425), control2: CGPoint(x: 418, y: 332))
cFrame.addCurve(to: CGPoint(x: 230, y: 470), control1: CGPoint(x: 266, y: 332), control2: CGPoint(x: 230, y: 398))
cFrame.addCurve(to: CGPoint(x: 245, y: axisY - 34), control1: CGPoint(x: 230, y: 535), control2: CGPoint(x: 235, y: axisY - 34))
cFrame.closeSubpath()

ctx.saveGState()
ctx.addPath(cFrame)
ctx.clip()
let frameColors = [
    CGColor(red: 0.25, green: 0.56, blue: 0.78, alpha: 1.0),
    CGColor(red: 0.14, green: 0.34, blue: 0.52, alpha: 1.0)
] as CFArray
if let fGrad = CGGradient(colorsSpace: colorSpace, colors: frameColors, locations: [0, 1]) {
    ctx.drawLinearGradient(fGrad, start: CGPoint(x: 140, y: 650), end: CGPoint(x: 530, y: 230), options: [])
}
ctx.restoreGState()
ctx.addPath(cFrame)
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.30))
ctx.setLineWidth(5)
ctx.strokePath()

// Metallic cylinder helper
func drawMetalRect(_ r: CGRect, radius: CGFloat = 6) {
    ctx.saveGState()
    let p = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(p)
    ctx.clip()
    let mColors = [
        CGColor(red: 0.55, green: 0.59, blue: 0.65, alpha: 1.0),
        CGColor(red: 0.96, green: 0.98, blue: 1.00, alpha: 1.0),
        CGColor(red: 0.72, green: 0.76, blue: 0.82, alpha: 1.0),
        CGColor(red: 0.40, green: 0.44, blue: 0.50, alpha: 1.0)
    ] as CFArray
    if let g = CGGradient(colorsSpace: colorSpace, colors: mColors, locations: [0.0, 0.32, 0.62, 1.0]) {
        ctx.drawLinearGradient(g, start: CGPoint(x: r.minX, y: r.maxY), end: CGPoint(x: r.minX, y: r.minY), options: [])
    }
    ctx.restoreGState()
}

// Anvil & Spindle
drawMetalRect(CGRect(x: 245, y: axisY - 22, width: 42, height: 44), radius: 3)
drawMetalRect(CGRect(x: 345, y: axisY - 20, width: 125, height: 40), radius: 3)

// Orange precision glow in measuring gap
ctx.setFillColor(CGColor(red: 1.0, green: 0.62, blue: 0.16, alpha: 0.92))
ctx.fill(CGRect(x: 290, y: axisY - 58, width: 52, height: 116))

// Sleeve
drawMetalRect(CGRect(x: 522, y: axisY - 52, width: 155, height: 104), radius: 5)

// Datum line & ticks on sleeve
ctx.setStrokeColor(CGColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 0.9))
ctx.setLineWidth(4)
ctx.move(to: CGPoint(x: 536, y: axisY))
ctx.addLine(to: CGPoint(x: 676, y: axisY))
ctx.strokePath()

for i in 0...5 {
    let x = 545 + CGFloat(i) * 24
    ctx.setLineWidth(i % 5 == 0 ? 4.5 : 3)
    ctx.move(to: CGPoint(x: x, y: axisY))
    ctx.addLine(to: CGPoint(x: x, y: axisY + (i % 5 == 0 ? 32 : 20)))
    ctx.strokePath()
}

// Thimble bevel + body + ratchet
let bevel = CGMutablePath()
bevel.move(to: CGPoint(x: 672, y: axisY - 52))
bevel.addLine(to: CGPoint(x: 726, y: axisY - 68))
bevel.addLine(to: CGPoint(x: 726, y: axisY + 68))
bevel.addLine(to: CGPoint(x: 672, y: axisY + 52))
bevel.closeSubpath()
ctx.saveGState()
ctx.addPath(bevel)
ctx.clip()
drawMetalRect(CGRect(x: 672, y: axisY - 68, width: 54, height: 136), radius: 0)
ctx.restoreGState()

// Thimble ticks (amber accent line matching datum)
for dy in stride(from: -40, through: 40, by: 16) {
    let y = axisY + CGFloat(dy)
    ctx.setStrokeColor(dy == 0 ? CGColor(red: 1.0, green: 0.56, blue: 0.10, alpha: 1.0) : CGColor(red: 0.1, green: 0.12, blue: 0.16, alpha: 0.85))
    ctx.setLineWidth(dy == 0 ? 5.5 : 3.5)
    ctx.move(to: CGPoint(x: 674, y: y))
    ctx.addLine(to: CGPoint(x: 706, y: y))
    ctx.strokePath()
}

drawMetalRect(CGRect(x: 724, y: axisY - 68, width: 122, height: 136), radius: 10)
drawMetalRect(CGRect(x: 846, y: axisY - 38, width: 42, height: 76), radius: 8)

ctx.restoreGState()

guard let image = ctx.makeImage() else {
    fputs("Failed to make CGImage\n", stderr)
    exit(1)
}

func resizedPNG(from cgImage: CGImage, pixels: Int) -> Data? {
    guard let resizedCtx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    resizedCtx.interpolationQuality = .high
    resizedCtx.draw(cgImage, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    guard let resized = resizedCtx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: resized)
    return rep.representation(using: .png, properties: [:])
}

if outputPath.hasSuffix(".icns") {
    let entries: [(String, Int)] = [
        ("icp4", 16),
        ("icp5", 32),
        ("ic11", 32),
        ("icp6", 64),
        ("ic12", 64),
        ("ic07", 128),
        ("ic08", 256),
        ("ic13", 256),
        ("ic09", 512),
        ("ic14", 512),
        ("ic10", 1024)
    ]

    var body = Data()
    for (typeCode, px) in entries {
        guard let png = resizedPNG(from: image, pixels: px) else {
            fputs("Failed to encode \(px)x\(px) PNG\n", stderr)
            exit(1)
        }
        body.append(contentsOf: typeCode.utf8)
        var chunkLength = UInt32(8 + png.count).bigEndian
        withUnsafeBytes(of: &chunkLength) { body.append(contentsOf: $0) }
        body.append(png)
    }

    var icns = Data()
    icns.append(contentsOf: "icns".utf8)
    var totalLength = UInt32(8 + body.count).bigEndian
    withUnsafeBytes(of: &totalLength) { icns.append(contentsOf: $0) }
    icns.append(body)
    try icns.write(to: URL(fileURLWithPath: outputPath))
    print("Wrote ICNS icon to \(outputPath) (\(icns.count) bytes)")
} else {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode PNG\n", stderr)
        exit(1)
    }
    try pngData.write(to: URL(fileURLWithPath: outputPath))
    print("Wrote icon PNG to \(outputPath)")
}
