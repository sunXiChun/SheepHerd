// 放羊 · 美术升级：手绘风格的羊、牧羊犬、老鹰、蝴蝶、老鼠
// 和第 1 版的矢量狼同一套画法：粗描边 + 平涂 + 高光。羊按造型和大小缓存成位图，羊再多也不卡
import Cocoa

// MARK: - 画图小工具（单位坐标：1 = 动物的体长，y 向上，默认朝右）
func artPt(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

func artRot(_ p: NSPoint, _ a: CGFloat, _ c: NSPoint) -> NSPoint {
    if a == 0 { return p }
    let dx = p.x - c.x, dy = p.y - c.y
    return NSPoint(x: c.x + dx * cos(a) - dy * sin(a), y: c.y + dx * sin(a) + dy * cos(a))
}

func artOval(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ rot: CGFloat = 0) -> NSBezierPath {
    let p = NSBezierPath(ovalIn: NSRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry))
    if rot != 0 { p.transform(using: AffineTransform(rotationByRadians: rot)) }
    p.transform(using: AffineTransform(translationByX: cx, byY: cy))
    return p
}

func artPoly(_ pts: [NSPoint]) -> NSBezierPath {
    let p = NSBezierPath()
    guard let first = pts.first else { return p }
    p.move(to: first)
    for q in pts.dropFirst() { p.line(to: q) }
    p.close()
    return p
}

func artFill(_ p: NSBezierPath, _ fill: NSColor, _ stroke: NSColor? = nil, _ lw: CGFloat = 0) {
    fill.setFill()
    p.fill()
    if let s = stroke {
        s.setStroke()
        p.lineWidth = lw
        p.lineJoinStyle = .round
        p.stroke()
    }
}

func artBegin(_ o: NSPoint, _ s: CGFloat, _ faceRight: Bool) {
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform()
    t.translateX(by: o.x, yBy: o.y)
    t.scaleX(by: faceRight ? s : -s, yBy: s)
    t.concat()
}

func artEnd() { NSGraphicsContext.restoreGraphicsState() }

func artShadow(_ o: NSPoint, _ w: CGFloat, _ alpha: CGFloat = 0.2) {
    NSColor(white: 0, alpha: alpha).setFill()
    NSBezierPath(ovalIn: NSRect(x: o.x - w / 2, y: o.y - w * 0.055, width: w, height: w * 0.11)).fill()
}

// MARK: - 🐑 羊
/// 造型：0 站着 · 1 走路 · 2 低头吃草 · 3 趴着睡觉；毛：0 刚剪过 · 1 普通 · 2 毛茸茸可以剪
enum SheepArt {
    static let blobs: [(CGFloat, CGFloat, CGFloat)] = [
        (-0.30, 0.44, 0.13), (-0.18, 0.53, 0.16), (0.0, 0.56, 0.17), (0.18, 0.52, 0.15), (0.28, 0.44, 0.12),
        (-0.22, 0.35, 0.13), (-0.02, 0.33, 0.15), (0.18, 0.35, 0.13), (0.0, 0.45, 0.2), (-0.40, 0.47, 0.06),
    ]
    static let puffs: [(CGFloat, CGFloat, CGFloat)] = [(-0.08, 0.68, 0.08), (0.12, 0.66, 0.07), (-0.27, 0.6, 0.07)]
    static let woolScale: [CGFloat] = [0.84, 0.95, 1.08]
    static let frames = 6
    static let padL: CGFloat = 0.56, padR: CGFloat = 0.7, padB: CGFloat = 0.06, padT: CGFloat = 0.88
    static var cache: [String: NSImage] = [:]

    static func image(lamb: Bool, wool: Int, pose: Int, frame: Int, q: CGFloat) -> NSImage {
        let key = "\(lamb ? 1 : 0)\(wool)\(pose)\(frame)|\(Int(q))"
        if let im = cache[key] { return im }
        if cache.count > 500 { cache.removeAll() }
        let size = NSSize(width: (padL + padR) * q + 4, height: (padB + padT) * q + 4)
        let im = rasterize(size) {
            let t = NSAffineTransform()
            t.translateX(by: padL * q + 2, yBy: padB * q + 2)
            t.scale(by: q)
            t.concat()
            drawUnit(lamb: lamb, wool: wool, pose: pose, phase: CGFloat(frame) / CGFloat(frames) * 2 * CGFloat.pi, px: 1 / q)
            return true
        }
        cache[key] = im
        return im
    }

    static func drawUnit(lamb: Bool, wool w: Int, pose: Int, phase: CGFloat, px: CGFloat) {
        let lw = max(px, 1.0 / 30)
        let ink = rgb(0.34, 0.29, 0.25)
        let f = woolScale[min(2, max(0, w))]
        let woolColors = [rgb(0.91, 0.78, 0.72), rgb(0.91, 0.865, 0.77), rgb(0.93, 0.885, 0.79)]
        let woolC = woolColors[min(2, max(0, w))]
        let hi = rgb(1, 0.979, 0.913)
        let faceC = lamb ? rgb(0.36, 0.31, 0.30) : rgb(0.24, 0.21, 0.22)
        let earC = lamb ? rgb(0.3, 0.26, 0.26) : rgb(0.17, 0.15, 0.16)
        let legC = rgb(0.28, 0.24, 0.24), legFar = rgb(0.2, 0.17, 0.17), hoof = rgb(0.1, 0.08, 0.08)
        let sleep = pose == 3
        let dy: CGFloat = sleep ? -0.2 : 0
        let hk: CGFloat = lamb ? 1.3 : 1
        let a: CGFloat = pose == 1 ? 0.38 * sin(phase) : 0

        func leg(_ x: CGFloat, _ ang: CGFloat, _ far: Bool) {
            let L: CGFloat = lamb ? 0.36 : 0.33
            let wd: CGFloat = lamb ? 0.028 : 0.032
            let c = artPt(x, 0.34)
            func R(_ px: CGFloat, _ py: CGFloat) -> NSPoint { artRot(artPt(px, py), ang, c) }
            let bottom = 0.34 - L
            (far ? legFar : legC).setFill()
            artPoly([R(x - wd, 0.36), R(x + wd, 0.36), R(x + wd * 0.8, bottom + 0.05), R(x - wd * 0.8, bottom + 0.05)]).fill()
            hoof.setFill()
            artPoly([R(x - wd * 0.95, bottom + 0.06), R(x + wd * 0.95, bottom + 0.06), R(x + wd, bottom), R(x - wd, bottom)]).fill()
        }

        if !sleep {
            leg(-0.17, -a, true)
            leg(0.24, a, true)
        }
        // 毛：先描一圈粗边再填色，只留下外轮廓，像一朵云
        var circles: [(CGFloat, CGFloat, CGFloat)] = blobs.map { ($0.0, $0.1 + dy, $0.2 * f) }
        if w == 2 { circles += puffs.map { ($0.0, $0.1 + dy, $0.2) } }
        ink.setStroke()
        for c in circles {
            let p = artOval(c.0, c.1, c.2, c.2)
            p.lineWidth = lw * 2 + px
            p.stroke()
        }
        woolC.setFill()
        for c in circles { artOval(c.0, c.1, c.2, c.2).fill() }
        hi.setFill()
        for c in circles { artOval(c.0 - 0.014, c.1 + 0.044, c.2 * 0.86, c.2 * 0.74).fill() }
        if !sleep {
            leg(-0.26, a, false)
            leg(0.15, -a, false)
        }

        // 头：以脖子为原点，吃草时整个低下去
        let ax: CGFloat = 0.33, ay: CGFloat = 0.5 + dy
        let rot: CGFloat = pose == 2 ? -1.15 : (sleep ? -0.35 : 0)
        func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            let X = x * hk, Y = y * hk
            return artPt(ax + X * cos(rot) - Y * sin(rot), ay + X * sin(rot) + Y * cos(rot))
        }
        func E(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ r0: CGFloat, _ col: NSColor, _ outline: CGFloat = 0) {
            let c = P(x, y)
            let p = artOval(c.x, c.y, rx * hk, ry * hk, r0 + rot)
            artFill(p, col, outline > 0 ? ink : nil, outline)
        }
        E(0.06, 0.075, 0.07, 0.025, 0.55, earC)                 // 远耳
        E(0.12, 0, 0.115, 0.078, -0.5, faceC, lw)              // 脸
        E(0.035, 0.065, 0.058, 0.052, 0, woolC, lw)            // 头顶一撮毛
        E(0.03, 0.06, 0.04, 0.036, 0, hi)
        E(0, 0.025, 0.075, 0.027, 0.2, earC, px)               // 近耳
        if sleep {
            let l = NSBezierPath()
            l.move(to: P(0.11, 0.01))
            l.line(to: P(0.16, 0))
            l.lineWidth = lw
            l.lineCapStyle = .round
            rgb(0.95, 0.95, 0.95).setStroke()
            l.stroke()
        } else {
            E(0.135, 0.02, 0.024, 0.024, 0, .white)
            E(0.142, 0.02, 0.013, 0.015, 0, rgb(0.05, 0.05, 0.05))
        }
        E(0.205, -0.055, 0.017, 0.012, 0, rgb(0.55, 0.45, 0.45))
    }
}

/// g = 羊脚下的地面点；s = 体长；hop = 跳起来的高度（影子留在地上）
func drawSheepArt(ground g: NSPoint, size s: CGFloat, faceRight: Bool, wool: Int, lamb: Bool, pose: Int,
                  phase: CGFloat = 0, hop: CGFloat = 0, shadow: Bool = true, alpha: CGFloat = 1) {
    guard s > 2 else { return }
    if shadow { artShadow(g, s * 0.84, 0.2 * alpha) }
    let q: CGFloat = s > 20 ? (s / 2).rounded() * 2 : max(4, s.rounded())
    var frame = 0
    if pose == 1 {
        let tau = 2 * CGFloat.pi
        var ph = phase.truncatingRemainder(dividingBy: tau)
        if ph < 0 { ph += tau }
        frame = Int((ph / tau * CGFloat(SheepArt.frames)).rounded()) % SheepArt.frames
    }
    let im = SheepArt.image(lamb: lamb, wool: max(0, min(2, wool)), pose: pose, frame: frame, q: q)
    let k = s / q
    let ox = (SheepArt.padL * q + 2) * k, oy = (SheepArt.padB * q + 2) * k
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform()
    t.translateX(by: g.x, yBy: g.y + hop)
    if !faceRight { t.scaleX(by: -1, yBy: 1) }
    t.concat()
    im.draw(in: NSRect(x: -ox, y: -oy, width: im.size.width * k, height: im.size.height * k),
            from: .zero, operation: .sourceOver, fraction: alpha)
    NSGraphicsContext.restoreGraphicsState()
}

// MARK: - 🐕 牧羊犬（黑白边牧）
func drawDogArt(at o: NSPoint, size s: CGFloat, faceRight: Bool, phase: CGFloat, run: Bool) {
    artShadow(o, s * 0.9)
    artBegin(o, s, faceRight)
    let lw = max(1 / s, 1.0 / 30)
    let ink = rgb(0.08, 0.08, 0.1), blk = rgb(0.13, 0.13, 0.15), wht = rgb(0.97, 0.96, 0.94), legK = rgb(0.08, 0.08, 0.09)
    let a: CGFloat = run ? 0.55 * sin(phase) : 0
    func leg(_ x: CGFloat, _ ang: CGFloat, _ col: NSColor) {
        let c = artPt(x, 0.34)
        func R(_ px: CGFloat, _ py: CGFloat) -> NSPoint { artRot(artPt(px, py), ang, c) }
        col.setFill()
        artPoly([R(x - 0.035, 0.36), R(x + 0.035, 0.36), R(x + 0.028, 0.06), R(x - 0.028, 0.06)]).fill()
        wht.setFill()
        artPoly([R(x - 0.03, 0.08), R(x + 0.05, 0.08), R(x + 0.05, 0), R(x - 0.03, 0)]).fill()
    }
    leg(-0.2, -a, legK)
    leg(0.22, a, legK)
    let wag = 0.35 * sin(phase * 1.5)
    let tc = artPt(-0.27, 0.4)
    func T(_ x: CGFloat, _ y: CGFloat) -> NSPoint { artRot(artPt(x, y), wag, tc) }
    artFill(artPoly([T(-0.25, 0.42), T(-0.36, 0.5), T(-0.5, 0.56), T(-0.47, 0.48), T(-0.35, 0.4), T(-0.26, 0.35)]), blk, ink, lw)
    artFill(artPoly([T(-0.47, 0.48), T(-0.5, 0.56), T(-0.43, 0.53)]), wht)
    artFill(artOval(0, 0.37, 0.31, 0.13), blk, ink, lw)
    artFill(artOval(0.08, 0.27, 0.18, 0.05), wht)
    artFill(artOval(0.25, 0.36, 0.1, 0.11, 0.3), wht)
    leg(-0.27, a, blk)
    leg(0.15, -a, blk)
    artFill(artOval(0.36, 0.53, 0.12, 0.11), blk, ink, lw)
    artFill(artPoly([artPt(0.34, 0.63), artPt(0.38, 0.47), artPt(0.42, 0.63)]), wht)
    artFill(artOval(0.47, 0.48, 0.09, 0.055, -0.1), wht, ink, lw)
    artFill(artOval(0.55, 0.495, 0.022, 0.02), ink)
    artFill(artPoly([artPt(0.28, 0.6), artPt(0.33, 0.68), artPt(0.37, 0.6)]), blk, ink, lw)
    artFill(artOval(0.405, 0.545, 0.02, 0.02), rgb(0.3, 0.2, 0.1))
    artFill(artOval(0.41, 0.548, 0.008, 0.008), .white)
    if run { artFill(artOval(0.49, 0.42, 0.025, 0.04), rgb(0.95, 0.45, 0.5)) }
    artEnd()
}

// MARK: - 🦅 老鹰（o = 身体中心，s = 翼展；flap 从 1 张开到 -0.6 往下扇）
func drawEagleArt(at o: NSPoint, size s: CGFloat, faceRight: Bool, flap: CGFloat) {
    artBegin(o, s, faceRight)
    let lw = max(1 / s, 1.0 / 40)
    let ink = rgb(0.18, 0.11, 0.06), brown = rgb(0.42, 0.27, 0.14), dark = rgb(0.25, 0.15, 0.08)
    let wht = rgb(0.97, 0.96, 0.92), beak = rgb(1, 0.8, 0.15)
    func wing(_ dx: CGFloat, _ dy: CGFloat, _ col: NSColor, _ fl: CGFloat) {
        let w: [(CGFloat, CGFloat)] = [(0.05, 0.02), (-0.04, 0.22 * fl), (-0.16, 0.4 * fl), (-0.3, 0.46 * fl), (-0.28, 0.36 * fl),
                                       (-0.33, 0.33 * fl), (-0.28, 0.25 * fl), (-0.3, 0.2 * fl), (-0.14, 0.03)]
        artFill(artPoly(w.map { artPt($0.0 + dx, $0.1 + dy) }), col, ink, lw)
        let tip: [(CGFloat, CGFloat)] = [(-0.16, 0.4 * fl), (-0.3, 0.46 * fl), (-0.28, 0.36 * fl), (-0.33, 0.33 * fl), (-0.22, 0.3 * fl)]
        artFill(artPoly(tip.map { artPt($0.0 + dx, $0.1 + dy) }), dark)
    }
    wing(0.04, 0.02, dark, flap * 0.92)
    artFill(artPoly([artPt(-0.14, 0.02), artPt(-0.32, 0.07), artPt(-0.34, -0.03), artPt(-0.14, -0.03)]), brown, ink, lw)
    artFill(artOval(0, 0, 0.17, 0.065), brown, ink, lw)
    artFill(artOval(0.17, 0.025, 0.055, 0.05), wht, ink, lw)
    artFill(artPoly([artPt(0.21, 0.035), artPt(0.27, 0.015), artPt(0.25, -0.01), artPt(0.21, 0)]), beak, ink, lw * 0.7)
    artFill(artOval(0.19, 0.035, 0.012, 0.012), ink)
    artFill(artPoly([artPt(0, -0.05), artPt(0.03, -0.1), artPt(0.06, -0.05)]), beak)
    wing(0, 0, brown, flap)
    artEnd()
}

// MARK: - 🦋 蝴蝶（俯视，flap 0~1 是翅膀张开的程度）
let butterflyColors: [(NSColor, NSColor)] = [
    (rgb(1, 0.55, 0.1), rgb(0.15, 0.08, 0.05)),
    (rgb(0.35, 0.6, 1), rgb(0.1, 0.15, 0.35)),
    (rgb(1, 0.88, 0.25), rgb(0.4, 0.3, 0.05)),
]

func drawButterflyArt(at o: NSPoint, size s: CGFloat, flap: CGFloat, variant: Int) {
    artBegin(o, s, true)
    let pal = butterflyColors[abs(variant) % butterflyColors.count]
    let fl = abs(flap)
    for side in [CGFloat(-1), CGFloat(1)] {
        let sx = side * flap
        artFill(artOval(0.22 * sx, 0.13, 0.24 * fl + 0.01, 0.2, 0.35 * side), pal.1)
        artFill(artOval(0.21 * sx, 0.13, 0.2 * fl + 0.008, 0.16, 0.35 * side), pal.0)
        artFill(artOval(0.17 * sx, -0.12, 0.15 * fl + 0.01, 0.13, -0.4 * side), pal.1)
        artFill(artOval(0.16 * sx, -0.11, 0.11 * fl + 0.006, 0.1, -0.4 * side), pal.0)
        artFill(artOval(0.3 * sx, 0.2, 0.035 * fl + 0.004, 0.035), .white)
    }
    let ink = rgb(0.1, 0.08, 0.08)
    artFill(artOval(0, 0, 0.035, 0.2), ink)
    let ant = NSBezierPath()
    ant.move(to: artPt(0, 0.18))
    ant.line(to: artPt(-0.08, 0.32))
    ant.move(to: artPt(0, 0.18))
    ant.line(to: artPt(0.08, 0.32))
    ant.lineWidth = 0.8 / s
    ink.setStroke()
    ant.stroke()
    artEnd()
}

// MARK: - 🐁 老鼠
func drawMouseArt(at o: NSPoint, size s: CGFloat, faceRight: Bool, phase: CGFloat) {
    artShadow(o, s * 0.7, 0.18)
    artBegin(o, s, faceRight)
    let lw = max(1 / s, 1.0 / 25)
    let ink = rgb(0.25, 0.22, 0.22), fur = rgb(0.6, 0.56, 0.54), pink = rgb(1, 0.7, 0.75)
    let tail = NSBezierPath()
    for i in 0..<12 {
        let t = CGFloat(i) / 11
        let p = artPt(-0.3 - 0.45 * t, 0.12 + 0.12 * sin(t * 3.2 + phase))
        if i == 0 { tail.move(to: p) } else { tail.line(to: p) }
    }
    tail.lineWidth = max(1 / s, 0.035)
    tail.lineCapStyle = .round
    tail.lineJoinStyle = .round
    pink.setStroke()
    tail.stroke()
    let b = abs(sin(phase * 2)) * 0.02
    artFill(artOval(-0.12, 0.03 + b, 0.05, 0.03), pink)
    artFill(artOval(0.14, 0.03 + (0.02 - b), 0.05, 0.03), pink)
    artFill(artPoly([artPt(-0.32, 0.12), artPt(-0.25, 0.26), artPt(-0.05, 0.3), artPt(0.18, 0.24), artPt(0.38, 0.12),
                     artPt(0.2, 0.04), artPt(-0.2, 0.04)]), fur, ink, lw)
    artFill(artOval(0.12, 0.3, 0.08, 0.08), fur, ink, lw)
    artFill(artOval(0.12, 0.3, 0.05, 0.05), pink)
    artFill(artOval(0.25, 0.17, 0.025, 0.025), ink)
    artFill(artOval(0.385, 0.12, 0.025, 0.022), pink)
    let wh = NSBezierPath()
    wh.move(to: artPt(0.36, 0.12))
    wh.line(to: artPt(0.48, 0.16))
    wh.move(to: artPt(0.36, 0.11))
    wh.line(to: artPt(0.48, 0.08))
    wh.lineWidth = 0.7 / s
    rgb(0.4, 0.4, 0.4).setStroke()
    wh.stroke()
    artEnd()
}
