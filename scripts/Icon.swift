import Cocoa

@main
enum Icon {
  static func main() throws {
    let url = URL(fileURLWithPath: CommandLine.arguments[1])
    for size in [16, 32, 128, 256, 512] {
      for factor in 1...2 {
        let pixels = size * factor
        let rep = NSBitmapImageRep(
          bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
          samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
          bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let tr = NSAffineTransform()
        tr.translateX(by: 0, yBy: CGFloat(pixels))
        tr.scaleX(by: CGFloat(pixels) / 1024, yBy: CGFloat(pixels) / (-1024))
        tr.concat()
        let path = NSBezierPath(
          roundedRect: NSRect(x: 85, y: 85, width: 854, height: 854), xRadius: 192, yRadius: 192)
        NSGradient(starting: ink(0x191945), ending: ink(0x8e55ad))!.draw(in: path, angle: 90)
        cat(503, 855, 27, true, 0, false, false)
        star(238, 284, 24, 0xffdf72)
        star(790, 210, 16, 0xffdf72)
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)" + (factor == 1 ? "" : "@2x") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(
          to: url.appendingPathComponent(name))
      }
    }
  }
}
