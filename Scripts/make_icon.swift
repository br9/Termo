// Draws the app icon: writes Resources/AppIcon.icns and docs/icon.png.
// Run from the repository root: swift Scripts/make_icon.swift
import AppKit

let size: CGFloat = 1024
let center = CGPoint(x: size / 2, y: size / 2)

func polar(_ radius: CGFloat, _ degrees: CGFloat) -> CGPoint {
  let radians = degrees * .pi / 180
  return CGPoint(x: center.x + radius * cos(radians), y: center.y + radius * sin(radians))
}

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
  NSColor(srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255,
          blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}

func drawIcon() {
  let body = NSRect(x: 100, y: 100, width: 824, height: 824)
  let squircle = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)

  NSGraphicsContext.saveGraphicsState()
  let shadow = NSShadow()
  shadow.shadowColor = .black.withAlphaComponent(0.35)
  shadow.shadowBlurRadius = 28
  shadow.shadowOffset = NSSize(width: 0, height: -12)
  shadow.set()
  color(0x10142A).setFill()
  squircle.fill()
  NSGraphicsContext.restoreGraphicsState()

  NSGraphicsContext.saveGraphicsState()
  squircle.addClip()
  NSGradient(colors: [color(0x2A3170), color(0x0D1124)])!
    .draw(in: body, angle: -90)
  NSGradient(colors: [color(0x5B8CFF, 0.35), color(0x5B8CFF, 0)])!
    .draw(fromCenter: polar(0, 0), radius: 0, toCenter: polar(0, 0), radius: 420, options: [])
  NSGraphicsContext.restoreGraphicsState()

  drawTemperatureRing()
  drawFan()
}

/// Gauge arc from cool cyan to hot red, open at the bottom.
func drawTemperatureRing() {
  let radius: CGFloat = 330
  let track = NSBezierPath()
  track.appendArc(withCenter: center, radius: radius, startAngle: -45, endAngle: 225)
  track.lineWidth = 34
  track.lineCapStyle = .round
  color(0xFFFFFF, 0.08).setStroke()
  track.stroke()

  let colors = [0x34E0D8, 0x5BE37D, 0xFFC93C, 0xFF7A2F, 0xFF3D5A].map { color($0) }
  let steps = 120
  for step in 0..<steps {
    let fraction = CGFloat(step) / CGFloat(steps)
    let start = 225 - fraction * 200
    let segment = NSBezierPath()
    segment.appendArc(withCenter: center, radius: radius, startAngle: start,
                      endAngle: start - 200 / CGFloat(steps) - 0.6, clockwise: true)
    segment.lineWidth = 34
    segment.lineCapStyle = step == 0 || step == steps - 1 ? .round : .butt
    let position = fraction * CGFloat(colors.count - 1)
    let index = min(Int(position), colors.count - 2)
    colors[index].blended(withFraction: position - CGFloat(index), of: colors[index + 1])!
      .setStroke()
    segment.stroke()
  }
  let tip = polar(radius, 25)
  NSGraphicsContext.saveGraphicsState()
  let glow = NSShadow()
  glow.shadowColor = color(0xFF3D5A)
  glow.shadowBlurRadius = 30
  glow.set()
  color(0xFFFFFF).setFill()
  NSBezierPath(ovalIn: NSRect(x: tip.x - 22, y: tip.y - 22, width: 44, height: 44)).fill()
  NSGraphicsContext.restoreGraphicsState()
}

/// Seven swept blades around a hub.
func drawFan() {
  let blade = { (angle: CGFloat) -> NSBezierPath in
    let path = NSBezierPath()
    path.move(to: polar(64, angle))
    path.curve(to: polar(262, angle + 50), controlPoint1: polar(190, angle + 2),
               controlPoint2: polar(255, angle + 22))
    path.curve(to: polar(64, angle + 40), controlPoint1: polar(235, angle + 70),
               controlPoint2: polar(130, angle + 66))
    path.close()
    return path
  }
  NSGraphicsContext.saveGraphicsState()
  let shadow = NSShadow()
  shadow.shadowColor = color(0x5B8CFF, 0.55)
  shadow.shadowBlurRadius = 36
  shadow.set()
  for index in 0..<7 {
    let path = blade(90 + CGFloat(index) * 360 / 7)
    NSGradient(colors: [color(0xFFFFFF), color(0xB9C8FF)])!.draw(in: path, angle: -90)
  }
  NSShadow().set()
  for index in 0..<7 {
    let path = blade(90 + CGFloat(index) * 360 / 7)
    NSGradient(colors: [color(0xFFFFFF), color(0xB9C8FF)])!.draw(in: path, angle: -90)
    path.lineWidth = 6
    path.lineJoinStyle = .round
    color(0x1B2150).setStroke()
    path.stroke()
  }
  NSGraphicsContext.restoreGraphicsState()

  let hub = NSRect(x: center.x - 72, y: center.y - 72, width: 144, height: 144)
  NSGradient(colors: [color(0x3A4390), color(0x161B3A)])!
    .draw(in: NSBezierPath(ovalIn: hub), angle: -90)
  color(0xFFFFFF, 0.9).setFill()
  NSBezierPath(ovalIn: hub.insetBy(dx: 46, dy: 46)).fill()
}

func png(pixels: Int) -> Data {
  let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  NSGraphicsContext.current?.cgContext.scaleBy(
    x: CGFloat(pixels) / size, y: CGFloat(pixels) / size)
  drawIcon()
  NSGraphicsContext.restoreGraphicsState()
  return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
  try! png(pixels: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
  try! png(pixels: points * 2)
    .write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
try! png(pixels: 1024).write(to: root.appendingPathComponent("docs/icon.png"))
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try! iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "AppIcon.icns written" : "iconutil failed")
