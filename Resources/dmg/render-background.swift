// Draws the DMG window background: Resources/dmg/background.png (+ @2x).
// Run: swift Resources/dmg/render-background.swift   (make-dmg.sh does it for you)
//
// 💡 Change the words, colors or arrow here; icon positions live in make-dmg.sh
//    and must match `appX`, `appsX`, `iconY` below.
import AppKit

let W: CGFloat = 660, H: CGFloat = 600           // window content size, points
let hiddenRowTop: CGFloat = 402                   // below this: hidden files (only seen with "show all files")
let appX: CGFloat = 170, appsX: CGFloat = 490     // icon centres (from the left)
let iconY: CGFloat = 270                          // icon centre (from the top)

func render(scale: CGFloat, to path: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: W, height: H)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let flipY = { (y: CGFloat) in H - y }          // AppKit draws from the bottom

    // Soft blue wash, matching the app icon.
    NSGradient(starting: NSColor(srgbRed: 0.95, green: 0.97, blue: 1.0, alpha: 1),
               ending: NSColor(srgbRed: 0.86, green: 0.92, blue: 1.0, alpha: 1))!
        .draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -90)

    // Title: "To install, drag AppGrid to Applications" with "drag" in italics.
    let serif = NSFont.systemFont(ofSize: 34, weight: .regular).fontDescriptor.withDesign(.serif)!
    let regular = NSFont(descriptor: serif, size: 34)!
    let italic = NSFont(descriptor: serif.withSymbolicTraits(.italic), size: 34) ?? regular
    let ink = NSColor(srgbRed: 0.08, green: 0.12, blue: 0.25, alpha: 1)
    let center = NSMutableParagraphStyle(); center.alignment = .center
    func part(_ s: String, _ f: NSFont) -> NSAttributedString {
        NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: ink, .paragraphStyle: center])
    }
    let title = NSMutableAttributedString()
    title.append(part("To install, ", regular))
    title.append(part("drag", italic))
    title.append(part(" AppGrid\nto Applications", regular))
    title.draw(in: NSRect(x: 0, y: flipY(150), width: W, height: 100))

    // Turkish line, small.
    let sub = NSAttributedString(string: "Kurmak için AppGrid'i Applications klasörüne sürükle",
        attributes: [.font: NSFont.systemFont(ofSize: 13), .paragraphStyle: center,
                     .foregroundColor: ink.withAlphaComponent(0.55)])
    sub.draw(in: NSRect(x: 0, y: flipY(178), width: W, height: 20))

    // Arrow: one smooth swoosh (a cubic curve) that gets thicker toward the head,
    // like a brush stroke.
    let blue = NSColor(srgbRed: 0.16, green: 0.42, blue: 0.95, alpha: 1)
    let y0 = flipY(iconY)
    let P0 = NSPoint(x: 258, y: y0 + 10), P1 = NSPoint(x: 285, y: y0 - 34)
    let P2 = NSPoint(x: 355, y: y0 - 34), P3 = NSPoint(x: 392, y: y0 + 2)
    func bez(_ t: CGFloat) -> NSPoint {
        let u = 1 - t
        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
        return NSPoint(x: a * P0.x + b * P1.x + c * P2.x + d * P3.x,
                       y: a * P0.y + b * P1.y + c * P2.y + d * P3.y)
    }
    func point(_ t: CGFloat) -> NSPoint { bez(t) }
    let steps = 120
    var left: [NSPoint] = [], right: [NSPoint] = []
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps)
        let p = bez(t), q = bez(min(t + 0.01, 1)), o = bez(max(t - 0.01, 0))
        let dx = q.x - o.x, dy = q.y - o.y, n = max(hypot(dx, dy), 0.0001)
        let w = 1.6 + 2.4 * t                          // half width: thin start, fuller end
        left.append(NSPoint(x: p.x - dy / n * w, y: p.y + dx / n * w))
        right.append(NSPoint(x: p.x + dy / n * w, y: p.y - dx / n * w))
    }
    let stroke = NSBezierPath()
    stroke.move(to: left[0])
    left.dropFirst().forEach { stroke.line(to: $0) }
    right.reversed().forEach { stroke.line(to: $0) }
    stroke.close()
    blue.setFill()
    stroke.fill()
    NSBezierPath(ovalIn: NSRect(x: P0.x - 1.6, y: P0.y - 1.6, width: 3.2, height: 3.2)).fill()   // round start
    let s1: CGFloat = 1

    // Head: a rounded triangle pointing along the last bit of the curve.
    let tip = point(s1), before = point(s1 - 0.04)
    let ang = atan2(tip.y - before.y, tip.x - before.x)
    let len: CGFloat = 18, half: CGFloat = 10
    func rot(_ dx: CGFloat, _ dy: CGFloat) -> NSPoint {
        NSPoint(x: tip.x + dx * cos(ang) - dy * sin(ang), y: tip.y + dx * sin(ang) + dy * cos(ang))
    }
    let headTip = rot(8, 0)
    let head = NSBezierPath()
    head.move(to: headTip)
    head.line(to: rot(8 - len, half))
    head.curve(to: rot(8 - len, -half), controlPoint1: rot(-4 - len * 0.55, 3), controlPoint2: rot(-4 - len * 0.55, -3))
    head.close()
    head.lineJoinStyle = .round
    head.lineWidth = 3
    blue.setFill(); head.fill()
    blue.setStroke(); head.stroke()

    // Hidden-files strip: a faint line, so anything shown there reads as "not part of the install".
    NSColor(srgbRed: 0.08, green: 0.12, blue: 0.25, alpha: 0.08).setFill()
    NSRect(x: 40, y: flipY(hiddenRowTop), width: W - 80, height: 1).fill()

    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let dir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().path
render(scale: 1, to: dir + "/background.png")
render(scale: 2, to: dir + "/background@2x.png")
print("Rendered \(dir)/background.png and background@2x.png")
