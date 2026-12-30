import Cocoa

typealias F = CGFloat
func ink(_ hex: Int, _ alpha: F = 1) -> NSColor {
  NSColor(
    srgbRed: F(hex >> 16) / 255, green: F((hex >> 8) & 255) / 255, blue: F(hex & 255) / 255,
    alpha: alpha)
}
func box(_ x: F, _ y: F, _ w: F, _ h: F, _ c: Int, _ a: F = 1) {
  ink(c, a).setFill()
  NSRect(x: x, y: y, width: w, height: h).fill()
}
func pill(_ x: F, _ y: F, _ w: F, _ h: F, _ r: F, _ c: Int, _ a: F = 1) {
  ink(c, a).setFill()
  NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r).fill()
}
func font(_ size: F, _ weight: NSFont.Weight) -> NSFont {
  let base = NSFont.systemFont(ofSize: size, weight: weight)
  return font(base.fontDescriptor.withDesign(.rounded), size, fallback: base)
}
func font(_ design: NSFontDescriptor?, _ size: F, fallback: NSFont) -> NSFont {
  design.flatMap { NSFont(descriptor: $0, size: size) } ?? fallback
}
func label(
  _ str: String, _ x: F, _ y: F, _ size: F, _ color: Int = 0xffffff,
  _ weight: NSFont.Weight = .bold, _ mono: Bool = false
) {
  let t = NSAttributedString(
    string: str,
    attributes: [
      .font: mono
        ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight) : font(size, weight),
      .foregroundColor: ink(color),
    ])
  t.draw(at: NSPoint(x: x - t.size().width / 2, y: y - t.size().height / 2))
}
func sprite(_ rows: [String], _ x: F, _ y: F, _ p: F, _ colors: [Character: Int]) {
  for (i, row) in rows.enumerated() {
    for (j, k) in row.enumerated() {
      if let c = colors[k] { box(x + F(j) * p, y + F(i) * p, p, p, c) }
    }
  }
}
let gemRows = [
  "...XX...", "..XWWX..", ".XWWLYX.", "XWLLLYYX", "XLLLYYYX", ".XLYYOX.", "..XYOX..", "...XX...",
]
func gem(_ x: F, _ y: F, _ p: F, _ filled: Bool = true) {
  sprite(
    gemRows, x - 4 * p, y - 4 * p, p,
    filled
      ? ["X": 0x743251, "W": 0xfffddc, "L": 0xffec70, "Y": 0xffb129, "O": 0xf36c33]
      : ["X": 0xafb5dd, "L": 0x36365d, "W": 0x36365d, "Y": 0x36365d, "O": 0x36365d])
}
func star(_ x: F, _ y: F, _ r: F, _ c: Int) {
  box(x - r * 2.5, y - r / 2, r * 5, r, c)
  box(x - r / 2, y - r * 2.5, r, r * 5, c)
  box(x - r, y - r, 2 * r, 2 * r, c)
}
let zones = [
  "Moonlit Pines", "Peach Peaks", "Mint Lagoon", "Berry Ridge", "Golden Grove", "Starfall Pass",
]
// Sky, horizon, cloud, distant hills, forest, foreground, leaves, highlights
let palettes = [
  [0x101238, 0x443b8d, 0xff9a97, 0xab72b2, 0x7055a1, 0x403876, 0x211f50, 0x287483, 0x79e2bd],
  [0x361c52, 0x914478, 0xffc279, 0xf39182, 0xb15c7b, 0x673e68, 0x331e48, 0xbd5455, 0xffbd57],
  [0x04283e, 0x14607b, 0x8df4c9, 0x55c6be, 0x268ba0, 0x18536b, 0x102f50, 0x15847d, 0x98ed89],
  [0x291348, 0x743979, 0xfaa9cc, 0xd874ab, 0x95519a, 0x612e72, 0x321740, 0xa63c76, 0xf28ab8],
  [0x162545, 0x315774, 0xffdc8e, 0xe99b68, 0xb57a52, 0x754954, 0x3c233d, 0xc06738, 0xffc449],
  [0x0c1036, 0x213c80, 0x8cb7ff, 0x809be4, 0x556fc5, 0x344588, 0x171d4b, 0x3867ae, 0x9adfff],
]
struct Dice {
  var state: UInt64
  mutating func next(_ n: Int) -> F {
    state = state &* 6_364_136_223_846_793_005 &+ 1
    return F((state >> 32) % UInt64(n))
  }
}
// Shop previews and live scenes share the same pixel art.
func skyEffect(_ scenery: Goodie?, width w: F, height h: F) {
  if scenery == .aurora {
    for x in stride(from: F(0), to: w, by: max(2, (w / 290).rounded())) {
      let u = x / w
      let y = h * (0.21 + sin(u * 9) * 0.07 + sin(u * 19) * 0.035)
      let strength = 0.5 + 0.45 * cos(u * 16) + 0.05 * sin(x)
      let width = max(2, (w / 290).rounded())
      for k in 0..<12 {
        let pos = y - F(k) * h / 65
        box(x, pos, width, ceil(h / 65), k < 4 ? 0x7cffcb : 0x92abff, strength * F(12 - k) / 23)
      }
    }
  } else if scenery == .fireflies {
    var rng = Dice(state: 34)
    for _ in 0..<max(9, Int(w / 12)) {
      let x = rng.next(Int(w))
      let y = h * (0.39 + rng.next(42) / 100)
      if w > 600 && abs(x - w / 2) < 330 { continue }
      let r = w > 600 ? 1 + rng.next(3) : 1
      pill(x - r * 5, y - r * 5, 10 * r, 10 * r, 5 * r, 0xeffd60, 0.14)
      star(x, y, r, 0xfffc8c)
    }
  }
}

func headwear(_ item: Goodie?, x: F, y: F, p: F) {
  if item == .crowns {
    sprite(
      ["....Y....", "Y..YLY..Y", "YY.YLY.YY", "YLYYYYYLY", "YYYYRYYYY", "OOOOOOOOO"],
      x - 4.5 * p, y - 4 * p, p, ["Y": 0xffc232, "L": 0xfff4ab, "O": 0xaf4e34, "R": 0xe53571])
  } else if item == .bows {
    sprite(
      ["RR.....RR", "RPR...RPR", "RPPYYYPPR", "RPRYYYRPR", "RR.....RR"],
      x - 4.5 * p, y - p, p, ["R": 0xd83264, "P": 0xff8c9a, "Y": 0xffdf70])
  }
}

class Backdrop: NSView {
  var scenery: Goodie?
  override var isFlipped: Bool { true }
  var zone = 0
  override func draw(_ rect: NSRect) {
    let scale = min(bounds.height / 900, bounds.width / 950)
    let w = bounds.width / scale
    let h = bounds.height / scale
    let tr = NSAffineTransform()
    tr.translateX(by: 0, yBy: (h - 900) * scale)
    tr.scale(by: scale)
    tr.concat()
    let c = palettes[zone]
    var rng = Dice(state: UInt64(zone + 87))
    NSGradient(
      colors: [ink(c[0]), ink(c[1]), ink(c[2])], atLocations: [0, 0.57, 1], colorSpace: .deviceRGB)!
      .draw(
        from: NSPoint(x: 0, y: 0), to: NSPoint(x: 0, y: 690),
        options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation])
    for _ in 0..<Int(w / 6) {
      let x = rng.next(Int(w))
      let y = rng.next(505)
      if abs(x - w / 2) < 320 && y > 88 { continue }
      let size = 1 + rng.next(3)
      if rng.next(13) == 1 {
        star(x, y, size, 0xffedb6)
      } else {
        box(x, y, size, size, 0xffffff, 0.34 + rng.next(6) / 10)
      }
    }
    if scenery == .aurora { skyEffect(scenery, width: w, height: 900) }
    let mx = (zone % 2 == 0 ? 0.865 : 0.135) * w
    let my: F = w < 1150 ? 136 : 208
    for r: F in [128, 101, 82] {
      ink(0xffecac, 0.055).setFill()
      NSBezierPath(ovalIn: NSRect(x: mx - r, y: my - r, width: 2 * r, height: 2 * r)).fill()
    }
    NSGraphicsContext.current?.shouldAntialias = false
    for j in -15...15 {
      let r = Int(sqrt(240 - Double(j * j)))
      var right = r
      if zone % 2 == 0 && abs(j + 6) <= 15 {
        right = min(r, 9 - Int(sqrt(230 - Double((j + 6) * (j + 6)))))
      }
      box(mx - F(r) * 4, my + F(j) * 4, F(right + r) * 4, 4, 0xffebad)
    }
    for i in 0..<14 {
      let x = rng.next(Int(w))
      let y = 320 + rng.next(285)
      if abs(x - w / 2) < 345 && y < 510 { continue }
      let s: F = i % 2 == 0 ? 4 : 6
      for (l, t, b): (F, F, F) in [(0, 1, 44), (6, 3, 32), (12, 5, 14), (14, 7, 9), (28, 4, 6)] {
        box(x + l * s, y - t * s, b * s, t * s, c[2], 0.23)
      }
    }
    func pine(_ x: F, _ y: F, _ s: F, _ col: Int) {
      box(x - s, y - 6 * s, s * 2, 7 * s, col)
      for i in 0..<16 {
        let r = F([1, 1, 2, 3, 4, 2, 3, 4, 5, 6, 3, 4, 5, 6, 7, 8][i])
        box(x - r * s, y + F(i - 20) * s, 2 * r * s, s, col)
      }
    }
    for layer in 0..<3 {
      for x in stride(from: F(0), through: w, by: 5) {
        let k = F(layer)
        let v = abs(x - w / 2) / (w / 2)
        let ripple = sin(x / 98 + 2 * k + F(zone)) * 31 + cos(x / 46 + k) * 13
        let y = 5 * floor((622 + k * 66 - v * v * 152 + ripple) / 5)
        box(x, y, 5, 900 - y, c[4 + layer])
        if layer > 0 && rng.next(6) == 0 { pine(x, y + 10, 1 + k + rng.next(4), c[4 + layer]) }
      }
    }
    for side in [F(0), w] {
      let d: F = side == 0 ? 1 : -1
      for j in 0...4 { pine(side + d * F(j) * 0.049 * w, 780, 22 - F(j) * 3 + rng.next(3), c[6]) }
    }
    box(0, 758, w, 142, c[6])
    box(0, 758, w, 25, c[7])
    box(0, 758, w, 7, c[8])
    for x in stride(from: F(0), through: w, by: 6) {
      let a = rng.next(4) * 4
      box(x, 758 - a, 6, a, c[7])
      box(x, 778, 6, 4 * rng.next(5), c[7])
      box(x, 805 + rng.next(93), rng.next(5) * 4, 5, c[5], 0.5)
      if rng.next(9) == 1 { box(x, 764, 11, 4, c[8]) }
      if rng.next(11) == 1 && abs(x - w / 2) > 230 {
        let y = 726 - rng.next(24)
        box(x, y, 4, 758 - y, c[7])
        box(x + 4, y + 12, 8, 5, c[8])
        star(x + 2, y, 4, rng.next(2) == 0 ? 0xff97a4 : 0xffdb7d)
        box(x, y - 2, 4, 4, 0xfff2dc)
      }
    }
    if scenery == .fireflies { skyEffect(scenery, width: w, height: 900) }
  }
}
func cat(
  _ x: F, _ ground: F, _ p: F, _ gold: Bool, _ t: F, _ walking: Bool, _ happy: Bool,
  accessory: Goodie? = nil
) {
  let phase = t + (gold ? 1.8 : 0)
  let step = sin(phase * 8)
  let colors: [Character: Int] = [
    "#": 0x201933, "b": gold ? 0xffb34f : 0x919fbe, "l": gold ? 0xffdd89 : 0xc1d1e5,
    "s": gold ? 0xd77935 : 0x667293, "w": 0xfff3db, "e": 0xf78c92, "a": gold ? 0x42d6b1 : 0xff6060,
    "d": gold ? 0x218f91 : 0xc83757,
  ]
  let bob =
    happy
    ? 5 * abs(sin(phase * 4)) : walking ? abs(step) * 1.35 : max(0, 0.5 + sin(phase * 3) * 0.58)
  let y = ground - p * (20 + bob)
  let left = x - p * 10
  pill(x - 10 * p, ground - p, 20 * p, 2 * p, p, 0x120f35, 0.55)
  let side: F = gold && !walking ? 1 : -1
  for i in 0..<12 {
    let a = F(i) / 11
    let tx = x + side * p * (4 + 8 * sin(a * 1.82) + sin(phase * 3 + a) * a * 1.6)
    let ty = y + p * (17 - 9 * a * a)
    box(tx - 2 * p, ty - 2 * p, 4 * p, 4 * p, 0x201933)
    box(tx - p, ty - p, 2 * p, 2.5 * p, colors[i % 5 < 2 ? "s" : "b"]!)
  }
  for i in 0...1 {
    let f: F = i == 0 ? -1 : 1
    let dx = x + p * (f * 4 + (walking ? 1.6 * f * step : 0))
    let dy = ground - p * (happy ? bob : walking ? max(0, f * step) * 1.7 : 0)
    box(dx - 2.5 * p, dy - 5 * p, 5 * p, 5 * p, 0x201933)
    box(dx - 1.5 * p, dy - 4 * p, 3 * p, 3 * p, colors["l"]!)
  }
  let shut = phase.truncatingRemainder(dividingBy: 3.7) < 0.16
  sprite(
    [
      "..##............##..",
      ".#bl##........##lb#.",
      ".#belb########bleb#.",
      ".#beebllbssbllbeeb#.",
      ".#bbblblbssblblbbb#.",
      ".#bblbblbbbbblblbb#.",
      "#bblbbbbbbbbbbbbblb#",
      "#bbbbbbbbbbbbbbbbbb#",
      happy ? "#bbb##bbbbbbbb##bbb#" : shut ? "#bbbbbbbbbbbbbbbbbb#" : "#bbbb##bbbbbb##bbbb#",
      happy ? "#bb#bb#bbbbbb#bb#bb#" : shut ? "#bbb###bbbbbb###bbb#" : "#bbbbw#bbbbbbw#bbbb#",
      shut || happy ? "#beebbbwwwwwwbbbeeb#" : "#beeb##wwwwww##beeb#",
      ".#bbww#wweeww#wwbb#.",
      "..#bwww######wwwb#..",
      "...##bwwwwwwwwb##...",
      "....#aaaaaaaaaa#....",
      "....#dddaaadddd#....",
      "...#bbblwwwwlbbb#...",
      "...#sbbwwwwwwbbs#...",
      "....#ssbbbbbbss#....",
      ".....##########.....",
    ], left, y, p, colors)
  headwear(accessory, x: x, y: y, p: p)
  if !walking || happy {
    let h = y - (accessory == nil ? 6 : 10) * p + sin(phase * 3) * p
    sprite(
      [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."], x - 2 * p, h, p * 0.66,
      ["#": gold ? 0xffb9bd : 0xff6a86])
  }
}
class Actors: NSView {
  var accessory: Goodie?
  override var isFlipped: Bool { true }
  var time: F = 0, progress: F = 0, petTime: F = -10
  var petIndex = -1
  var walking = false, happy = false
  override func draw(_ dirtyRect: NSRect) {
    let s = min(bounds.height / 900, bounds.width / 950)
    let w = bounds.width / s
    let tr = NSAffineTransform()
    tr.translateX(by: 0, yBy: bounds.height - 900 * s)
    tr.scale(by: s)
    tr.concat()
    NSGraphicsContext.current?.shouldAntialias = false
    let middle = w / 2
    let x = walking ? w * (0.18 + 0.64 * progress) : middle
    if walking {
      for i in 1...5 {
        let gx = w * (0.18 + 0.64 * F(i) / 5) + 82
        let delta = F(i) / 5 - progress
        if delta > 0 {
          gem(gx, 567 + sin(time * 3 + F(i)) * 5, 4)
        } else if delta > -0.005 {
          for k in 0..<6 {
            let theta = F(k) * F.pi / 3
            star(
              gx + cos(theta) * (12 - delta * 8300), 567 + sin(theta) * (12 - delta * 8300), 3,
              0xffe393)
          }
        }
      }
    }
    cat(
      x - 82, 758, 6, false, time, walking, happy || (petIndex == 0 && time - petTime < 1.5),
      accessory: accessory)
    cat(
      x + 82, 758, 5.5, true, time, walking, happy || (petIndex == 1 && time - petTime < 1.5),
      accessory: accessory)
    NSGraphicsContext.current?.shouldAntialias = true
    if !walking {
      label("Hermes", x - 82, 817, 18, 0xd9e7ff)
      label("Misha", x + 82, 817, 18, 0xffdc99)
    }
    for i in 0..<30 {
      let n = F(i)
      let u = (n * 173.9).truncatingRemainder(dividingBy: w)
      let v = 545 + 80 * sin(n * 57) + 48 * cos(time * 0.62 + n)
      if abs(u - x) > 165 {
        star(u + 15 * sin(time + n), v, 1.8 + 1.1 * sin(time * 2 + n), 0xffea99)
      }
    }
    if happy {
      for i in 0..<95 {
        let n = F(i)
        let u = (n * 131.7).truncatingRemainder(dividingBy: w)
        let v = (n * 53 + time * (120 + n)).truncatingRemainder(dividingBy: 830)
        if abs(u - middle) > 285 || v > 520 {
          box(
            u + 22 * sin(time * 3 + n), v, 7, 12, [0xffdf65, 0xff97aa, 0x70ffcf, 0xffffff][i % 4])
        }
      }
    }
  }
}
