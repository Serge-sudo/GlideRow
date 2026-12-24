import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let rgb = CGColorSpaceCreateDeviceRGB()
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: r, green: g, blue: b, alpha: a)
}
let white = color(1, 1, 1)
let amber = color(1, 0.75, 0.28)
let sky = color(0.41, 0.84, 1)
for base in [16, 32, 128, 256, 512] {
    for factor in 1...2 {
        let size = base * factor
        let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
        let tile = CGPath(roundedRect: CGRect(x: 98, y: 98, width: 828, height: 828),
                          cornerWidth: 186, cornerHeight: 186, transform: nil)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -16), blur: 27, color: color(0, 0, 0, 0.27))
        c.addPath(tile); c.fillPath()
        c.restoreGState()
        c.addPath(tile); c.clip()
        let gradient = CGGradient(colorsSpace: rgb, colors: [color(0.26, 0.29, 0.45), color(0.048, 0.054, 0.11)] as CFArray, locations: nil)!
        c.drawLinearGradient(gradient, start: CGPoint(x: 430, y: 926), end: CGPoint(x: 610, y: 98),
                             options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
        let pad = CGPath(roundedRect: CGRect(x: 180, y: 260, width: 664, height: 504),
                         cornerWidth: 96, cornerHeight: 96, transform: nil)
        c.addPath(pad); c.setLineWidth(24); c.setStrokeColor(color(1, 1, 1, 0.36)); c.strokePath()
        for (x, tone, y) in [(Double(265), amber, Double(440)), (759.0, sky, 605.0)] {
            c.setLineCap(.round); c.setLineWidth(44)
            c.setStrokeColor(tone.copy(alpha: 0.24)!)
            c.move(to: CGPoint(x: x, y: 355)); c.addLine(to: CGPoint(x: x, y: 669)); c.strokePath()
            c.setStrokeColor(tone)
            c.move(to: CGPoint(x: x, y: 355)); c.addLine(to: CGPoint(x: x, y: y)); c.strokePath()
            c.setFillColor(tone); c.fillEllipse(in: CGRect(x: x-39, y: y-39, width: 78, height: 78))
        }
        c.setStrokeColor(white); c.setLineWidth(33)
        let mark = CGMutablePath()
        mark.move(to: CGPoint(x: 451, y: 451))
        for (cx, cy, start) in [(400.0, 400.0, 1.0), (400, 624, 0), (624, 624, -1), (624, 400, -2)] {
            mark.addArc(center: CGPoint(x: cx, y: cy), radius: 51,
                        startAngle: start * .pi / 2, endAngle: (start + 3) * .pi / 2, clockwise: false)
        }
        mark.closeSubpath()
        c.addPath(mark); c.strokePath()
        let name = "icon_\(base)x\(base)\(factor == 1 ? "" : "@2x").png"
        let url = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(name)
        let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(file, c.makeImage()!, nil)
        precondition(CGImageDestinationFinalize(file))
    }
}

// Modern ICNS representations store PNG contents under four-byte type codes.
func entry(_ type: String, _ bytes: Data) -> Data {
    var size = UInt32(bytes.count + 8).bigEndian
    return Data(type.utf8) + withUnsafeBytes(of: &size) { Data($0) } + bytes
}
var payload = Data()
for (type, image) in [("icp4", "16x16"), ("ic11", "16x16@2x"), ("icp5", "32x32"),
                      ("ic12", "32x32@2x"), ("ic07", "128x128"), ("ic13", "128x128@2x"),
                      ("ic08", "256x256"), ("ic14", "256x256@2x"), ("ic09", "512x512"),
                      ("ic10", "512x512@2x")] {
    let file = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("icon_\(image).png")
    payload.append(entry(type, try Data(contentsOf: file)))
}
try entry("icns", payload).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
