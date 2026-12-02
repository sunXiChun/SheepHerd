// 放羊 · 界面手绘化：木牌面板 · 羊皮纸卡片 · 墨线按钮 · 手绘金币 · 圆润字体
// 和羊、狼同一套画法：微微抖动的手绘轮廓 + 深棕墨线 + 平涂。静态的面板、纸张缓存成位图，不影响帧率
import Cocoa

let inkBrown = rgb(0.24, 0.14, 0.06)

// MARK: - 字体：数字和英文用圆体；标题有手写体就用手写体
enum UIFonts {
    static var cache: [String: NSFont] = [:]
    static let handName: String? = (Lang.current == .zh ? ["HannotateSC-W7", "HanziPenSC-W5", "HannotateTC-W7"]
        : ["ChalkboardSE-Bold", "MarkerFelt-Wide", "HannotateSC-W7"]).first { NSFont(name: $0, size: 12) != nil }
}

/// 英文、法文比中文长：字号整体缩一点
let langFontScale: CGFloat = Lang.current == .zh ? 1 : 0.9

func gameFont(_ sizeIn: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
    let size = (sizeIn * langFontScale * 2).rounded() / 2
    let key = "\(size)|\(weight.rawValue)"
    if let f = UIFonts.cache[key] { return f }
    if UIFonts.cache.count > 400 { UIFonts.cache.removeAll() }
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    let f = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    UIFonts.cache[key] = f
    return f
}

func gameMono(_ sizeIn: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
    let size = (sizeIn * langFontScale * 2).rounded() / 2
    let key = "m\(size)|\(weight.rawValue)"
    if let f = UIFonts.cache[key] { return f }
    if UIFonts.cache.count > 400 { UIFonts.cache.removeAll() }
    let base = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
    let f = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    UIFonts.cache[key] = f
    return f
}

func handFont(_ sizeIn: CGFloat) -> NSFont {
    let size = (sizeIn * langFontScale * 2).rounded() / 2
    if let n = UIFonts.handName, let f = NSFont(name: n, size: size) { return f }
    return gameFont(sizeIn, .heavy)
}

// MARK: - 手绘轮廓
enum UIArt {
    static var cache: [String: NSImage] = [:]

    static func cached(_ key: String, _ size: NSSize, _ body: () -> Void) -> NSImage {
        if let im = cache[key] { return im }
        if cache.count > 300 { cache.removeAll() }
        let im = rasterize(size) {
            body()
            return true
        }
        cache[key] = im
        return im
    }

    static func noise(_ i: Int, _ seed: Int) -> CGFloat {
        let a = CGFloat(i), s = CGFloat(abs(seed) % 997)
        return 0.6 * sin(a * 1.71 + s * 0.37) + 0.4 * sin(a * 0.53 + s * 1.31)
    }
}

/// 边缘微微抖动的圆角矩形，像用笔描出来的；同一个 seed 每帧形状一样，不会闪
func wobblyPath(_ r: NSRect, radius rIn: CGFloat, amp: CGFloat = 0.8, seed: Int = 0) -> NSBezierPath {
    let rad = max(1, min(rIn, min(r.width, r.height) / 2))
    let half = CGFloat.pi / 2
    let corners: [(NSPoint, CGFloat)] = [
        (NSPoint(x: r.maxX - rad, y: r.minY + rad), -half),
        (NSPoint(x: r.maxX - rad, y: r.maxY - rad), 0),
        (NSPoint(x: r.minX + rad, y: r.maxY - rad), half),
        (NSPoint(x: r.minX + rad, y: r.minY + rad), CGFloat.pi),
    ]
    var pts: [NSPoint] = []
    var nrm: [NSPoint] = []
    for k in 0..<4 {
        let c = corners[k], prev = corners[(k + 3) % 4]
        let from = NSPoint(x: prev.0.x + rad * cos(prev.1 + half), y: prev.0.y + rad * sin(prev.1 + half))
        let to = NSPoint(x: c.0.x + rad * cos(c.1), y: c.0.y + rad * sin(c.1))
        let n = max(1, Int(hypot(to.x - from.x, to.y - from.y) / 12))
        for j in 0..<n {
            let u = CGFloat(j) / CGFloat(n)
            pts.append(NSPoint(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u))
            nrm.append(NSPoint(x: cos(c.1), y: sin(c.1)))
        }
        for j in 0..<4 {
            let a = c.1 + CGFloat(j) / 4 * half
            pts.append(NSPoint(x: c.0.x + rad * cos(a), y: c.0.y + rad * sin(a)))
            nrm.append(NSPoint(x: cos(a), y: sin(a)))
        }
    }
    let m = pts.count
    var q: [NSPoint] = []
    for i in 0..<m {
        let d = amp * UIArt.noise(i, seed)
        q.append(NSPoint(x: pts[i].x + nrm[i].x * d, y: pts[i].y + nrm[i].y * d))
    }
    let path = NSBezierPath()
    path.move(to: q[0])
    for i in 0..<m {
        let p0 = q[(i - 1 + m) % m], p1 = q[i], p2 = q[(i + 1) % m], p3 = q[(i + 2) % m]
        path.curve(to: p2,
                   controlPoint1: NSPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                   controlPoint2: NSPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
    }
    path.close()
    return path
}

/// 墨线描边：一道实线，再错开半像素描一道淡的，像铅笔重描
func inkStroke(_ p: NSBezierPath, _ col: NSColor = inkBrown, _ w: CGFloat = 2) {
    col.setStroke()
    p.lineWidth = w
    p.lineJoinStyle = .round
    p.stroke()
    if let q = p.copy() as? NSBezierPath {
        q.transform(using: AffineTransform(translationByX: 0.8, byY: -0.6))
        col.withAlphaComponent(col.alphaComponent * 0.35).setStroke()
        q.lineWidth = max(0.8, w * 0.45)
        q.stroke()
    }
}

func seedOf(_ r: NSRect) -> Int { Int(r.width.rounded()) * 31 + Int(r.height.rounded()) * 7 }

/// 卡通字：先描一圈深色边，再填色
func inkText(_ s: String, center c: NSPoint, font: NSFont, color: NSColor, outline: NSColor? = inkBrown) {
    let str = s as NSString
    let fill: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let sz = str.size(withAttributes: fill)
    let p = NSPoint(x: c.x - sz.width / 2, y: c.y - sz.height / 2)
    if let o = outline {
        str.draw(at: p, withAttributes: [.font: font, .strokeColor: o, .strokeWidth: 16])
    }
    str.draw(at: p, withAttributes: fill)
}

// MARK: - 木牌面板（牧场上的金币、季节、现金流、羊价面板；财富窗口的卡片用深色木板）
func woodPanel(_ r: NSRect, radius: CGFloat = 10, dark: Bool = false, stitch: Bool = false, nails: Bool = true) {
    let w = max(4, r.width.rounded()), h = max(4, r.height.rounded())
    let pad: CGFloat = 3
    let key = "wood\(dark ? 1 : 0)\(stitch ? 1 : 0)\(nails ? 1 : 0)|\(Int(w))x\(Int(h))|\(Int(radius))"
    let im = UIArt.cached(key, NSSize(width: w + pad * 2, height: h + pad * 2)) {
        let rr = NSRect(x: pad, y: pad, width: w, height: h)
        let seed = Int(w) * 31 + Int(h)
        let p = wobblyPath(rr, radius: radius, amp: 0.8, seed: seed)
        let c1 = dark ? rgb(0.33, 0.21, 0.10, 0.96) : rgb(0.53, 0.35, 0.18, 0.95)
        let c2 = dark ? rgb(0.23, 0.14, 0.06, 0.96) : rgb(0.38, 0.23, 0.11, 0.95)
        NSGradient(colors: [c1, c2])?.draw(in: p, angle: -90)
        NSGraphicsContext.saveGraphicsState()
        p.addClip()
        let plankH: CGFloat = dark ? 46 : 22
        let planks = max(1, Int(rr.height / plankH))
        if planks > 1 {
            for k in 1..<planks {
                let y = rr.minY + rr.height * CGFloat(k) / CGFloat(planks)
                NSColor(white: 0, alpha: dark ? 0.16 : 0.35).setFill()
                NSRect(x: rr.minX, y: y, width: rr.width, height: 1.2).fill(using: .sourceOver)
                NSColor(white: 1, alpha: 0.07).setFill()
                NSRect(x: rr.minX, y: y - 1, width: rr.width, height: 0.8).fill(using: .sourceOver)
            }
        }
        // 木纹
        let lines = Int(rr.height / 6.5)
        for k in 0..<lines {
            let y0 = rr.minY + (CGFloat(k) + 0.5) * 6.5
            let g = NSBezierPath()
            var x = rr.minX
            g.move(to: NSPoint(x: x, y: y0))
            while x < rr.maxX {
                x += 8
                g.line(to: NSPoint(x: x, y: y0 + 0.9 * sin(x * 0.045 + CGFloat(k) * 1.3) + 0.5 * UIArt.noise(Int(x) + k * 7, seed)))
            }
            g.lineWidth = 0.7
            (k % 3 == 0 ? NSColor(white: 1, alpha: dark ? 0.03 : 0.05) : NSColor(white: 0, alpha: dark ? 0.06 : 0.09)).setStroke()
            g.stroke()
        }
        // 木节
        if rr.width > 70 && !dark {
            let kc = NSPoint(x: rr.minX + rr.width * 0.74, y: rr.midY + 2)
            for (i, s) in [CGFloat(5), 3.2, 1.6].enumerated() {
                let o = NSBezierPath(ovalIn: NSRect(x: kc.x - s * 1.6, y: kc.y - s * 0.7, width: s * 3.2, height: s * 1.4))
                NSColor(white: 0, alpha: 0.12 + 0.05 * CGFloat(i)).setStroke()
                o.lineWidth = 0.8
                o.stroke()
            }
        }
        // 顶边高光
        let hl = NSBezierPath()
        hl.move(to: NSPoint(x: rr.minX + radius, y: rr.maxY - 2.2))
        hl.line(to: NSPoint(x: rr.maxX - radius, y: rr.maxY - 2.2))
        hl.lineWidth = 1.2
        NSColor(white: 1, alpha: 0.16).setStroke()
        hl.stroke()
        if stitch {
            let sp = wobblyPath(rr.insetBy(dx: 5, dy: 5), radius: max(2, radius - 4), amp: 0.4, seed: seed + 3)
            let dash: [CGFloat] = [5, 4]
            sp.setLineDash(dash, count: 2, phase: 0)
            sp.lineWidth = 1
            gold.withAlphaComponent(0.32).setStroke()
            sp.stroke()
        }
        NSGraphicsContext.restoreGraphicsState()
        inkStroke(p, dark ? rgb(0.08, 0.05, 0.02) : inkBrown, 2)
        if nails && rr.width > 50 && rr.height > 30 {
            for nx in [rr.minX + 5, rr.maxX - 5] {
                let n = NSRect(x: nx - 1.8, y: rr.maxY - 6.8, width: 3.6, height: 3.6)
                rgb(0.18, 0.14, 0.12).setFill()
                NSBezierPath(ovalIn: n).fill()
                NSColor(white: 1, alpha: 0.45).setFill()
                NSBezierPath(ovalIn: NSRect(x: n.minX + 0.6, y: n.midY + 0.2, width: 1.2, height: 1.2)).fill()
            }
        }
    }
    im.draw(in: NSRect(x: r.minX - pad, y: r.minY - pad, width: im.size.width, height: im.size.height),
            from: .zero, operation: .sourceOver, fraction: 1)
}

// MARK: - 羊皮纸（提示条、横幅、引导、规则、抉择卡）
func parchment(_ r: NSRect, radius: CGFloat = 12, purple: Bool = false, alpha: CGFloat = 1) {
    let w = max(4, r.width.rounded()), h = max(4, r.height.rounded())
    let pad: CGFloat = 3
    let key = "paper\(purple ? 1 : 0)|\(Int(w))x\(Int(h))|\(Int(radius))"
    let im = UIArt.cached(key, NSSize(width: w + pad * 2, height: h + pad * 2)) {
        let rr = NSRect(x: pad, y: pad, width: w, height: h)
        let seed = Int(w) * 17 + Int(h) * 3
        let p = wobblyPath(rr, radius: radius, amp: h > 40 ? 1.1 : 0.7, seed: seed)
        let top = purple ? rgb(1, 0.98, 0.95) : rgb(1, 0.98, 0.9)
        let bottom = purple ? rgb(0.95, 0.91, 0.97) : rgb(0.97, 0.91, 0.76)
        NSGradient(colors: [top, bottom])?.draw(in: p, angle: -90)
        NSGraphicsContext.saveGraphicsState()
        p.addClip()
        // 发黄的边
        let burn = purple ? rgb(0.6, 0.45, 0.75, 0.22) : rgb(0.78, 0.58, 0.3, 0.28)
        burn.setStroke()
        p.lineWidth = min(14, h * 0.35)
        p.stroke()
        // 纸上的小斑点
        let dots = Int(w * h / 900)
        for i in 0..<dots {
            let x = rr.minX + rr.width * abs(UIArt.noise(i * 3, seed)) * 0.98
            let y = rr.minY + rr.height * abs(UIArt.noise(i * 5 + 1, seed + 11)) * 0.98
            rgb(0.6, 0.45, 0.25, 0.08).setFill()
            NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 1.6, height: 1.6)).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        inkStroke(p, purple ? rgb(0.33, 0.18, 0.5) : inkBrown, h > 40 ? 2.2 : 1.5)
    }
    im.draw(in: NSRect(x: r.minX - pad, y: r.minY - pad, width: im.size.width, height: im.size.height),
            from: .zero, operation: .sourceOver, fraction: alpha)
}

/// 卷轴两端的卷边（横幅用）
func scrollEnds(_ r: NSRect) {
    for x in [r.minX - 6, r.maxX - 6] {
        let rr = NSRect(x: x, y: r.minY - 3, width: 12, height: r.height + 6)
        let p = wobblyPath(rr, radius: 6, amp: 0.4, seed: Int(x))
        NSGradient(colors: [rgb(0.95, 0.85, 0.62), rgb(0.78, 0.62, 0.38), rgb(0.95, 0.85, 0.62)])?.draw(in: p, angle: 0)
        inkStroke(p, inkBrown, 1.6)
        let l = NSBezierPath()
        l.move(to: NSPoint(x: rr.midX, y: rr.minY + 4))
        l.line(to: NSPoint(x: rr.midX, y: rr.maxY - 4))
        l.lineWidth = 0.8
        rgb(0.55, 0.4, 0.2, 0.6).setStroke()
        l.stroke()
    }
}

// MARK: - 墨线按钮：硬阴影 + 平涂 + 一道手绘高光 + 斜线阴影
@discardableResult
func inkButton(_ r: NSRect, top: NSColor, bottom: NSColor, edge: NSColor, hover: Bool = false, pressed: Bool = false,
               seed: Int = 0, radius: CGFloat = 9) -> NSRect {
    let depth: CGFloat = pressed ? 1 : 3
    let face = NSRect(x: r.minX, y: r.minY + depth, width: r.width, height: max(8, r.height - 3))
    let dark = edge.shadow(withLevel: 0.4) ?? inkBrown
    let sp = wobblyPath(NSRect(x: r.minX + 1, y: r.minY, width: r.width, height: max(8, r.height - 3)),
                        radius: radius, amp: 0.6, seed: seed + 5)
    dark.withAlphaComponent(0.9).setFill()
    sp.fill()
    let fp = wobblyPath(face, radius: radius, amp: 0.6, seed: seed)
    let t = hover ? (top.blended(withFraction: 0.22, of: .white) ?? top) : top
    NSGradient(colors: [t, bottom])?.draw(in: fp, angle: -90)
    NSGraphicsContext.saveGraphicsState()
    fp.addClip()
    let hatch = NSBezierPath()
    let hh = face.height * 0.38
    var x = face.minX - hh
    while x < face.maxX {
        hatch.move(to: NSPoint(x: x, y: face.minY))
        hatch.line(to: NSPoint(x: x + hh, y: face.minY + hh))
        x += 5
    }
    hatch.lineWidth = 0.9
    NSColor(white: 0, alpha: 0.1).setStroke()
    hatch.stroke()
    let hl = NSBezierPath()
    hl.move(to: NSPoint(x: face.minX + 7, y: face.maxY - 4.5))
    hl.curve(to: NSPoint(x: face.minX + face.width * 0.42, y: face.maxY - 4),
             controlPoint1: NSPoint(x: face.minX + face.width * 0.15, y: face.maxY - 2.8),
             controlPoint2: NSPoint(x: face.minX + face.width * 0.3, y: face.maxY - 2.8))
    hl.lineWidth = 2
    hl.lineCapStyle = .round
    NSColor(white: 1, alpha: 0.5).setStroke()
    hl.stroke()
    NSGraphicsContext.restoreGraphicsState()
    inkStroke(fp, dark, 1.8)
    return face
}

/// 小纸条（按钮上的价格、标签）
func paperChip(_ r: NSRect, seed: Int = 0) {
    let p = wobblyPath(r, radius: r.height / 2, amp: 0.4, seed: seed)
    rgb(1, 0.97, 0.88).setFill()
    p.fill()
    inkStroke(p, inkBrown.withAlphaComponent(0.8), 1.1)
}

// MARK: - 手绘金币（金币面板和飞向面板的金币）
func drawCoinArt(_ c: NSPoint, size s: CGFloat, alpha: CGFloat = 1) {
    let q = max(6, (s * 2).rounded() / 2)
    let im = UIArt.cached("coin|\(q)", NSSize(width: q + 4, height: q + 4)) {
        let rad = q / 2
        let cc = NSPoint(x: rad + 2, y: rad + 2)
        let o = NSBezierPath(ovalIn: NSRect(x: cc.x - rad + 0.5, y: cc.y - rad + 0.5, width: rad * 2 - 1, height: rad * 2 - 1))
        NSGradient(colors: [rgb(1, 0.92, 0.45), rgb(0.93, 0.62, 0.12)])?.draw(in: o, angle: -90)
        let ring = NSBezierPath(ovalIn: NSRect(x: cc.x - rad * 0.68, y: cc.y - rad * 0.68, width: rad * 1.36, height: rad * 1.36))
        ring.lineWidth = max(0.8, q * 0.06)
        rgb(0.78, 0.46, 0.05).setStroke()
        ring.stroke()
        // 浮雕小羊（一朵云 + 黑脸）
        for (dx, dy, r) in [(CGFloat(-0.16), CGFloat(0.0), CGFloat(0.2)), (0.05, 0.06, 0.22), (0.18, -0.02, 0.17), (-0.02, -0.1, 0.18)] {
            rgb(1, 0.96, 0.75).setFill()
            NSBezierPath(ovalIn: NSRect(x: cc.x + dx * q - r * q / 2, y: cc.y + dy * q - r * q / 2, width: r * q, height: r * q)).fill()
        }
        rgb(0.72, 0.42, 0.05).setFill()
        NSBezierPath(ovalIn: NSRect(x: cc.x + 0.22 * q, y: cc.y - 0.02 * q, width: 0.12 * q, height: 0.1 * q)).fill()
        let shine = NSBezierPath()
        shine.appendArc(withCenter: cc, radius: rad * 0.82, startAngle: 110, endAngle: 160)
        shine.lineWidth = max(0.8, q * 0.07)
        shine.lineCapStyle = .round
        NSColor(white: 1, alpha: 0.75).setStroke()
        shine.stroke()
        o.lineWidth = max(1, q * 0.08)
        inkBrown.setStroke()
        o.stroke()
    }
    im.draw(in: NSRect(x: c.x - im.size.width / 2, y: c.y - im.size.height / 2, width: im.size.width, height: im.size.height),
            from: .zero, operation: .sourceOver, fraction: alpha)
}

/// 手绘进度条外框
func inkBarOutline(_ r: NSRect, dark: Bool = false) {
    let p = wobblyPath(r.insetBy(dx: -0.5, dy: -0.5), radius: r.height / 2, amp: 0.3, seed: Int(r.minX) + Int(r.width))
    inkStroke(p, dark ? rgb(0.06, 0.04, 0.02) : inkBrown, 1.2)
}

// MARK: - 财富窗口的木地板背景
func plankBackground(_ r: NSRect) {
    let w = r.width.rounded(), h = r.height.rounded()
    let im = UIArt.cached("planks|\(Int(w))x\(Int(h))", NSSize(width: w, height: h)) {
        NSGradient(colors: [rgb(0.30, 0.19, 0.09), rgb(0.11, 0.065, 0.03)])?.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: -90)
        let ph: CGFloat = 54
        var y: CGFloat = 0
        var k = 0
        while y < h {
            NSColor(white: 0, alpha: 0.3).setFill()
            NSRect(x: 0, y: y, width: w, height: 1.5).fill(using: .sourceOver)
            NSColor(white: 1, alpha: 0.04).setFill()
            NSRect(x: 0, y: y + 1.5, width: w, height: 1).fill(using: .sourceOver)
            // 每块木板错开的接缝
            let off = CGFloat((k * 173) % 400)
            var x = off
            while x < w {
                NSColor(white: 0, alpha: 0.22).setFill()
                NSRect(x: x, y: y, width: 1.2, height: ph).fill(using: .sourceOver)
                x += 400
            }
            for j in 0..<10 {
                let gy = y + 4 + CGFloat(j) * 5
                let g = NSBezierPath()
                g.move(to: NSPoint(x: 0, y: gy))
                var gx: CGFloat = 0
                while gx < w {
                    gx += 20
                    g.line(to: NSPoint(x: gx, y: gy + 1.2 * sin(gx * 0.02 + CGFloat(j + k * 3))))
                }
                g.lineWidth = 0.7
                NSColor(white: 0, alpha: 0.06).setStroke()
                g.stroke()
            }
            y += ph
            k += 1
        }
    }
    im.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1)
}
