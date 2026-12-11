// Draws the 1024 px app icon: a receipt with a torn edge and an orange total bar.
// Usage: swift Tools/make_icon.swift App/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit
import CoreGraphics

let s: CGFloat = 1024
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func c(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}
// CoreGraphics has y up; the design has y down, so flip.
ctx.translateBy(x: 0, y: s); ctx.scaleBy(x: 1, y: -1)
ctx.setFillColor(c(0x0E3B3A)); ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))

let receipt = CGMutablePath()
receipt.move(to: CGPoint(x: 270, y: 170))
receipt.addLine(to: CGPoint(x: 754, y: 170))
receipt.addLine(to: CGPoint(x: 754, y: 830))
var x: CGFloat = 754
for _ in 0..<11 {
    receipt.addLine(to: CGPoint(x: x - 22, y: 860))
    receipt.addLine(to: CGPoint(x: x - 44, y: 830))
    x -= 44
}
receipt.closeSubpath()
ctx.setFillColor(c(0xF4EFE4)); ctx.addPath(receipt); ctx.fillPath()

func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: CGColor) {
    ctx.setFillColor(color)
    ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: h / 2, cornerHeight: h / 2, transform: nil))
    ctx.fillPath()
}
bar(340, 260, 250, 34, c(0x0E3B3A, 0.85))
bar(340, 336, 344, 34, c(0x0E3B3A, 0.35))
bar(340, 412, 300, 34, c(0x0E3B3A, 0.35))
ctx.setFillColor(c(0xC8421A))
ctx.addPath(CGPath(roundedRect: CGRect(x: 340, y: 520, width: 344, height: 150), cornerWidth: 30, cornerHeight: 30, transform: nil))
ctx.fillPath()
bar(388, 572, 150, 46, c(0xF4EFE4))

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
