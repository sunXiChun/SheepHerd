// 牧场手绘界面：胡桃木、麦色纸张和搪瓷按钮。
import Cocoa

enum PastureUI {
    static let ink = rgb(0.24, 0.16, 0.105)
    static let mutedInk = rgb(0.42, 0.32, 0.22)
    static let paper = rgb(1, 0.973, 0.895)
    static let paperShadow = rgb(0.947, 0.885, 0.742)
    static let wood = rgb(0.37, 0.256, 0.174)
    static let woodShadow = rgb(0.252, 0.176, 0.129)
    static let cream = rgb(1, 0.956, 0.838)
    static let honey = rgb(1, 0.80, 0.42)
    static let sage = rgb(0.65, 0.77, 0.47)
    static let fieldShadow = rgb(0.14, 0.23, 0.13)
}

let inkBrown = PastureUI.ink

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
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 32 * 1024 * 1024
        cache.countLimit = 240
        return cache
    }()

    static func cached(_ key: String, _ size: NSSize, _ body: () -> Void) -> NSImage {
        let key = key as NSString
        if let im = cache.object(forKey: key) { return im }
        let im = rasterize(size) {
            body()
            return true
        }
        let rep = im.representations.first
        cache.setObject(im, forKey: key, cost: (rep?.pixelsWide ?? 0) * (rep?.pixelsHigh ?? 0) * 4)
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

/// 保留手绘轮廓的轻微起伏，边缘只描一次。
func inkStroke(_ p: NSBezierPath, _ col: NSColor = inkBrown, _ w: CGFloat = 2) {
    col.setStroke()
    p.lineWidth = w
    p.lineJoinStyle = .round
    p.stroke()
}

func seedOf(_ r: NSRect) -> Int { Int(r.width.rounded()) * 31 + Int(r.height.rounded()) * 7 }

func gameAttributedText(_ text: String, attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
    gameAttributedText(NSAttributedString(string: text, attributes: attributes))
}

/// 保留段落原有的字体、行距和换行方式，并在文字基线上嵌入牧场图标。
func gameAttributedText(_ text: NSAttributedString) -> NSAttributedString {
    let string = text.string
    guard string.unicodeScalars.contains(where: { $0.value >= 0x2100 && $0.properties.isEmoji }) else { return text }
    var index = 0
    var replacements: [(NSRange, NSImage, CGFloat)] = []
    for character in string {
        let token = String(character)
        let range = NSRange(location: index, length: token.utf16.count)
        index += range.length
        guard GameIcons.hasVector(token),
              let font = text.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont,
              let image = GameIcons.image(token, size: font.pointSize * 1.04) else { continue }
        replacements.append((range, image, font.capHeight))
    }
    guard !replacements.isEmpty else { return text }
    let result = NSMutableAttributedString(attributedString: text)
    for (range, image, capHeight) in replacements.reversed() {
        let attachment = NSTextAttachment()
        let cell = NSTextAttachmentCell(imageCell: image)
        attachment.attachmentCell = cell
        // AppKit 的 attachment cell 以文字基线为下沿。
        let run = NSMutableAttributedString(attachment: attachment)
        var attributes = text.attributes(at: range.location, effectiveRange: nil)
        attributes[.baselineOffset] = (capHeight - image.size.height) / 2
        run.addAttributes(attributes, range: NSRange(location: 0, length: run.length))
        result.replaceCharacters(in: range, with: run)
    }
    return result
}

func inkText(_ s: String, center c: NSPoint, font: NSFont, color: NSColor, outline: NSColor? = inkBrown) {
    let fill: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let sz = GameIcons.textSize(s, with: fill)
    let p = NSPoint(x: c.x - sz.width / 2, y: c.y - sz.height / 2)
    if let outline {
        GameIcons.drawText(s, at: p, with: [.font: font, .strokeColor: outline, .strokeWidth: 13], drawIcons: false)
    }
    GameIcons.drawText(s, at: p, with: fill)
}

private func insetRim(_ r: NSRect, radius: CGFloat, color: NSColor) {
    guard r.width > 6, r.height > 6 else { return }
    let rim = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
    inkStroke(rim, color, 0.75)
}

func woodPanel(_ r: NSRect, radius: CGFloat = 10, dark: Bool = false, stitch: Bool = false, nails: Bool = true) {
    let w = max(4, r.width.rounded()), h = max(4, r.height.rounded())
    let pad: CGFloat = 4
    let key = "wood\(dark)\(stitch)\(nails)|\(Int(w))x\(Int(h))|\(radius)"
    let image = UIArt.cached(key, NSSize(width: w + pad * 2, height: h + pad * 2)) {
        let face = NSRect(x: pad, y: pad, width: w, height: h)
        let seed = Int(w) * 31 + Int(h)
        let outline = wobblyPath(face, radius: radius, amp: 0.36, seed: seed)
        PastureUI.fieldShadow.withAlphaComponent(0.24).setFill()
        wobblyPath(face.offsetBy(dx: 0, dy: -2), radius: radius, amp: 0.36, seed: seed).fill()
        let top = dark ? rgb(0.289, 0.214, 0.163) : PastureUI.wood
        let bottom = dark ? rgb(0.218, 0.159, 0.123) : PastureUI.woodShadow
        NSGradient(colors: [top, bottom])?.draw(in: outline, angle: -90)

        NSGraphicsContext.saveGraphicsState()
        outline.addClip()
        let grain = NSBezierPath()
        for i in 0..<max(1, Int(h / 19)) {
            let y = face.minY + 11 + CGFloat(i) * 19
            let x = face.minX + 8 + 10 * (1 + UIArt.noise(i, seed))
            let end = face.maxX - 6 - 6 * (1 + UIArt.noise(i + 19, seed))
            grain.move(to: NSPoint(x: x, y: y))
            grain.curve(to: NSPoint(x: end, y: y + 1),
                        controlPoint1: NSPoint(x: x + (end - x) * 0.28, y: y + 2),
                        controlPoint2: NSPoint(x: end - (end - x) * 0.22, y: y - 2))
        }
        grain.lineCapStyle = .round
        inkStroke(grain, PastureUI.honey.withAlphaComponent(dark ? 0.04 : 0.08), 0.65)
        NSGraphicsContext.restoreGraphicsState()

        insetRim(face.insetBy(dx: 2.3, dy: 2.3), radius: max(2, radius - 2),
                 color: PastureUI.honey.withAlphaComponent(stitch ? 0.27 : 0.32))
        inkStroke(outline, rgb(0.18, 0.125, 0.092), 1.45)
        if nails && w > 50 && h > 30 {
            PastureUI.honey.withAlphaComponent(0.43).setFill()
            for x in [face.minX + 6, face.maxX - 6] {
                NSBezierPath(ovalIn: NSRect(x: x - 0.9, y: face.maxY - 6.8, width: 1.8, height: 1.8)).fill()
            }
        }
    }
    image.draw(in: NSRect(x: r.minX - pad, y: r.minY - pad, width: r.width + pad * 2, height: r.height + pad * 2),
               from: .zero, operation: .sourceOver, fraction: 1)
}

func parchment(_ r: NSRect, radius: CGFloat = 12, purple: Bool = false, alpha: CGFloat = 1) {
    let w = max(4, r.width.rounded()), h = max(4, r.height.rounded())
    let pad: CGFloat = 4
    let key = "paper\(purple)|\(Int(w))x\(Int(h))|\(radius)"
    let image = UIArt.cached(key, NSSize(width: w + pad * 2, height: h + pad * 2)) {
        let face = NSRect(x: pad, y: pad, width: w, height: h)
        let seed = Int(w) * 17 + Int(h) * 3
        let outline = wobblyPath(face, radius: radius, amp: h > 40 ? 0.55 : 0.36, seed: seed)
        let edge = purple ? rgb(0.38, 0.25, 0.43) : PastureUI.ink
        edge.withAlphaComponent(0.19).setFill()
        wobblyPath(face.offsetBy(dx: 0, dy: -2), radius: radius, amp: 0.45, seed: seed).fill()
        let paper = purple ? rgb(0.982, 0.953, 0.968) : PastureUI.paper
        let paperShadow = purple ? rgb(0.89, 0.829, 0.90) : PastureUI.paperShadow
        NSGradient(colors: [paper, paperShadow])?.draw(in: outline, angle: -90)
        let inset: CGFloat = h > 44 ? 5 : 2
        insetRim(face.insetBy(dx: inset, dy: inset), radius: max(2, radius - inset),
                 color: edge.withAlphaComponent(h > 44 ? 0.22 : 0.14))
        inkStroke(outline, edge, h > 44 ? 1.5 : 1.1)
    }
    image.draw(in: NSRect(x: r.minX - pad, y: r.minY - pad, width: r.width + pad * 2, height: r.height + pad * 2),
               from: .zero, operation: .sourceOver, fraction: alpha)
}

/// 卷轴两端的细木轴。
func scrollEnds(_ r: NSRect) {
    for x in [r.minX - 3, r.maxX - 3] {
        let rail = NSRect(x: x, y: r.minY + 4, width: 6, height: r.height - 8)
        let path = NSBezierPath(roundedRect: rail, xRadius: 3, yRadius: 3)
        NSGradient(colors: [PastureUI.cream, rgb(0.74, 0.55, 0.31)])?.draw(in: path, angle: 0)
        inkStroke(path, PastureUI.ink, 1.0)
    }
}

@discardableResult
func inkButton(_ r: NSRect, top: NSColor, bottom: NSColor, edge: NSColor, hover: Bool = false, pressed: Bool = false,
               seed: Int = 0, radius: CGFloat = 9) -> NSRect {
    let depth: CGFloat = pressed ? 0.5 : 2
    let face = NSRect(x: r.minX, y: r.minY + depth, width: r.width, height: max(8, r.height - 2))
    let outline = wobblyPath(face, radius: radius, amp: 0.27, seed: seed)
    let shadow = edge.shadow(withLevel: 0.2) ?? edge
    shadow.setFill()
    wobblyPath(face.offsetBy(dx: 0, dy: -depth), radius: radius, amp: 0.27, seed: seed).fill()
    let highlight = hover ? (top.blended(withFraction: 0.25, of: PastureUI.paper) ?? top) : top
    NSGradient(colors: [highlight, bottom])?.draw(in: outline, angle: -90)
    insetRim(face.insetBy(dx: 2, dy: 2), radius: max(2, radius - 2), color: PastureUI.paper.withAlphaComponent(hover ? 0.78 : 0.45))
    inkStroke(outline, shadow, 1.35)
    return face
}

func iconButton(_ icon: String, in r: NSRect, accent: NSColor, hover: Bool = false, active: Bool = false) {
    let top = active ? accent : (PastureUI.paper.blended(withFraction: hover ? 0.40 : 0.19, of: accent) ?? PastureUI.paper)
    let bottom = top.blended(withFraction: 0.29, of: accent) ?? accent
    let face = inkButton(r, top: top, bottom: bottom, edge: PastureUI.ink, hover: hover, pressed: active,
                         seed: 7, radius: r.height * 0.37)
    let size = min(face.width, face.height) * 0.69
    GameIcons.draw(icon, in: NSRect(x: face.midX - size / 2, y: face.midY - size / 2, width: size, height: size))
}

func paperChip(_ r: NSRect, seed: Int = 0) {
    let outline = wobblyPath(r, radius: min(5, r.height / 2), amp: 0.20, seed: seed)
    PastureUI.paper.setFill()
    outline.fill()
    inkStroke(outline, PastureUI.ink.withAlphaComponent(0.25), 0.75)
}

func drawCoinArt(_ center: NSPoint, size: CGFloat, alpha: CGFloat = 1) {
    GameIcons.draw("🪙", in: NSRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size), alpha: alpha)
}

/// 手绘进度条外框
func inkBarOutline(_ r: NSRect, dark: Bool = false) {
    let p = wobblyPath(r.insetBy(dx: -0.5, dy: -0.5), radius: r.height / 2, amp: 0.3, seed: Int(r.minX) + Int(r.width))
    inkStroke(p, dark ? rgb(0.06, 0.04, 0.02) : inkBrown, 1.2)
}

// MARK: - 财富庄园桌面
func plankBackground(_ r: NSRect) {
    let w = r.width.rounded(), h = r.height.rounded()
    let image = UIArt.cached("planks|\(Int(w))x\(Int(h))", NSSize(width: w, height: h)) {
        let box = NSRect(x: 0, y: 0, width: w, height: h)
        NSGradient(colors: [rgb(0.244, 0.183, 0.146), rgb(0.149, 0.120, 0.098)])?.draw(in: box, angle: -90)
        let seams = NSBezierPath()
        let grain = NSBezierPath()
        var y: CGFloat = 32
        while y < h {
            seams.move(to: NSPoint(x: 0, y: y))
            seams.line(to: NSPoint(x: w, y: y))
            let yy = y + 15
            grain.move(to: NSPoint(x: 0, y: yy))
            grain.curve(to: NSPoint(x: w, y: yy + 3), controlPoint1: NSPoint(x: w * 0.42, y: yy + 7),
                        controlPoint2: NSPoint(x: w * 0.67, y: yy - 6))
            y += 75
        }
        inkStroke(seams, NSColor.black.withAlphaComponent(0.14), 1)
        inkStroke(grain, PastureUI.cream.withAlphaComponent(0.04), 0.8)
    }
    image.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1)
}
