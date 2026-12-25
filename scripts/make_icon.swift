// Draws the app icon: a crate with a tick on it. Usage: swift scripts/make_icon.swift <folder.iconset>
import AppKit
let out = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func color(_ h: Int) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
func draw(_ px: Int) -> Data {
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = CGFloat(px) / 1024; c.scaleBy(x: s, y: s)
    c.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)); c.setFillColor(color(0x0B1626)); c.fillPath()
    c.setLineJoin(.round); c.setLineCap(.round); c.setLineWidth(46)
    func line(_ p: [(Double, Double)], _ k: Int) { c.setStrokeColor(color(k)); c.move(to: CGPoint(x: p[0].0, y: p[0].1)); for q in p.dropFirst() { c.addLine(to: CGPoint(x: q.0, y: q.1)) }; c.strokePath() }
    line([(512, 800), (770, 670), (770, 370), (512, 240), (254, 370), (254, 670), (512, 800)], 0x38BDF8); line([(254, 670), (512, 540), (770, 670)], 0x38BDF8)
    line([(382, 428), (478, 350), (660, 532)], 0xFBBF24)
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}
for n in [16, 32, 128, 256, 512] { for k in [1, 2] { try draw(n * k).write(to: URL(fileURLWithPath: "\(out)/icon_\(n)x\(n)\(k == 2 ? "@2x" : "").png")) } }
