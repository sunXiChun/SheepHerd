import AppKit

/// Original pasture illustrations drawn in a 24-point space. Paths are shared by
/// the HUD, in-world markers, menu items and attributed text at any backing scale.
enum GameIcons {
    static func hasVector(_ icon: String) -> Bool {
        artwork(for: icon) != nil
    }

    static func image(_ icon: String, size: CGFloat) -> NSImage? {
        guard let drawing = artwork(for: icon) else { return nil }
        return NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            render(drawing, in: rect, context: context, flipped: false, alpha: 1)
            return true
        }
    }

    static func draw(_ icon: String, in rect: NSRect, alpha: CGFloat = 1) {
        guard alpha > 0, rect.width > 0, rect.height > 0,
              let graphics = NSGraphicsContext.current else { return }
        if let drawing = artwork(for: icon) {
            render(drawing, in: rect, context: graphics.cgContext, flipped: graphics.isFlipped, alpha: alpha)
            return
        }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: min(rect.width, rect.height)),
            .foregroundColor: NSColor.labelColor
        ]
        let string = icon as NSString
        let size = string.size(withAttributes: attributes)
        graphics.cgContext.saveGState()
        graphics.cgContext.setAlpha(alpha)
        string.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
                    withAttributes: attributes)
        graphics.cgContext.restoreGState()
    }

    static func textSize(_ text: String, with attributes: [NSAttributedString.Key: Any]) -> NSSize {
        (text as NSString).size(withAttributes: attributes)
    }

    static func inlineIconSize(advance: CGFloat, font: NSFont) -> CGFloat {
        min(advance, font.pointSize * 1.15)
    }

    static func drawText(_ text: String, at origin: NSPoint, with attributes: [NSAttributedString.Key: Any],
                         drawIcons: Bool = true) {
        guard let font = attributes[.font] as? NSFont, !text.contains("\n"),
              let graphics = NSGraphicsContext.current else {
            (text as NSString).draw(at: origin, withAttributes: attributes)
            return
        }
        let context = graphics.cgContext
        let lineMiddle = graphics.isFlipped
            ? font.ascender - font.capHeight / 2
            : -font.descender + font.capHeight / 2
        let alpha = (attributes[.foregroundColor] as? NSColor)?.alphaComponent ?? 1
        var start = text.startIndex
        var x = origin.x
        for index in text.indices {
            guard let drawing = artwork(for: text[index]) else { continue }
            if index > start {
                let run = String(text[start..<index]) as NSString
                run.draw(at: NSPoint(x: x, y: origin.y), withAttributes: attributes)
                x += run.size(withAttributes: attributes).width
            }
            let advance = (String(text[index]) as NSString).size(withAttributes: attributes).width
            if drawIcons {
                let size = inlineIconSize(advance: advance, font: font)
                let rect = NSRect(x: x + (advance - size) / 2, y: origin.y + lineMiddle - size / 2,
                                  width: size, height: size)
                render(drawing, in: rect, context: context, flipped: graphics.isFlipped, alpha: alpha)
            }
            x += advance
            start = text.index(after: index)
        }
        if start < text.endIndex {
            (String(text[start...]) as NSString).draw(at: NSPoint(x: x, y: origin.y), withAttributes: attributes)
        }
    }

    private static func artwork(for icon: String) -> Drawing? {
        guard let character = icon.first, icon.index(after: icon.startIndex) == icon.endIndex else { return nil }
        return artwork(for: character)
    }

    private static func artwork(for character: Character) -> Drawing? {
        guard let first = character.unicodeScalars.first, first.value >= 0x2000 else { return nil }
        if let drawing = drawings[character] { return drawing }
        guard character.unicodeScalars.last?.value == 0xFE0F ||
                character.unicodeScalars.last?.value == 0xFE0E else { return nil }
        return drawings[Character(String(character.unicodeScalars.dropLast()))]
    }

    private static func render(_ drawing: Drawing, in rect: NSRect, context: CGContext,
                               flipped: Bool, alpha: CGFloat) {
        guard min(rect.width, rect.height) > 0, alpha > 0 else { return }
        let scale = min(rect.width, rect.height) / 24
        context.saveGState()
        context.translateBy(x: rect.midX, y: rect.midY)
        context.scaleBy(x: scale, y: flipped ? -scale : scale)
        context.translateBy(x: -12, y: -12)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        if alpha < 1 {
            context.setAlpha(alpha)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        for layer in drawing.layers {
            context.addPath(layer.path)
            if let fill = layer.fill, let stroke = layer.stroke {
                context.setLineWidth(layer.width)
                context.setFillColor(fill)
                context.setStrokeColor(stroke)
                context.drawPath(using: .fillStroke)
            } else if let fill = layer.fill {
                context.setFillColor(fill)
                context.fillPath()
            } else if let stroke = layer.stroke {
                context.setLineWidth(layer.width)
                context.setStrokeColor(stroke)
                context.strokePath()
            }
        }
        if alpha < 1 { context.endTransparencyLayer() }
        context.restoreGState()
    }

    fileprivate struct Layer {
        let path: CGPath
        let fill: CGColor?
        let stroke: CGColor?
        let width: CGFloat
    }

    fileprivate struct Drawing {
        var layers: [Layer] = []

        mutating func path(_ fill: CGColor?, stroke: CGColor? = ink, width: CGFloat = 1.4,
                           _ trace: (CGMutablePath) -> Void) {
            let path = CGMutablePath()
            trace(path)
            layers.append(Layer(path: path, fill: fill, stroke: stroke, width: width))
        }

        mutating func poly(_ points: [(CGFloat, CGFloat)], _ fill: CGColor,
                           stroke: CGColor? = ink, width: CGFloat = 1.4) {
            path(fill, stroke: stroke, width: width) {
                $0.move(points[0])
                for point in points.dropFirst() { $0.line(point) }
                $0.closeSubpath()
            }
        }

        mutating func line(_ points: [(CGFloat, CGFloat)], _ color: CGColor = ink, width: CGFloat = 1.5) {
            path(nil, stroke: color, width: width) {
                $0.move(points[0])
                for point in points.dropFirst() { $0.line(point) }
            }
        }

        mutating func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                           _ fill: CGColor, stroke: CGColor? = ink, width: CGFloat = 1.4) {
            path(fill, stroke: stroke, width: width) {
                $0.addEllipse(in: CGRect(x: x, y: y, width: w, height: h))
            }
        }

        mutating func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat,
                          _ fill: CGColor, stroke: CGColor? = ink, width: CGFloat = 1.4) {
            path(fill, stroke: stroke, width: width) {
                $0.addRoundedRect(in: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r)
            }
        }
    }

    private static func color(_ hex: UInt32) -> CGColor {
        CGColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    private static let ink = color(0x48332B)
    private static let cream = color(0xFFF4D9)
    private static let paper = color(0xF3DDB1)
    private static let white = color(0xFFFAEF)
    private static let gold = color(0xF3B84F)
    private static let honey = color(0xD48836)
    private static let sand = color(0xD6A572)
    private static let hide = color(0xA3714E)
    private static let stone = color(0xA7A5A3)
    private static let slate = color(0x657B8C)
    private static let moss = color(0x668754)
    private static let leaf = color(0x97BC6B)
    private static let pine = color(0x4E6949)
    private static let sky = color(0x9FCDE1)
    private static let lake = color(0x639EB7)
    private static let red = color(0xCF6955)
    private static let rose = color(0xEEA48E)
    private static let lavender = color(0xAE9AC8)
    private static let plum = color(0x7B658C)

    private static let drawings: [Character: Drawing] = {
        var result: [Character: Drawing] = [:]
        func add(_ icons: String, _ paint: (inout Drawing) -> Void) {
            var drawing = Drawing()
            paint(&drawing)
            for icon in icons {
                let key = Character(String(icon.unicodeScalars.filter { $0.value != 0xFE0F && $0.value != 0xFE0E }))
                result[key] = drawing
            }
        }

        // Currency, crops and animals
        add("🪙💲") { coin(&$0) }
        add("💰") { bag(&$0) }
        add("💵💸") { d in
            d.poly([(3, 10), (17, 18), (21, 12), (7, 4)], leaf)
            d.poly([(3, 14), (17, 21), (21, 15), (7, 7)], leaf)
            d.oval(9, 11, 5, 5, cream, stroke: moss, width: 1)
            d.line([(5, 14), (7, 15)], pine, width: 1.2)
            d.line([(16, 14), (18, 15)], pine, width: 1.2)
        }
        add("🐑🐏") { sheep(&$0) }
        add("🐺🐕🐎🐻🦙🐁🐧") { animal(&$0) }
        add("🐺") { animal(&$0, ears: .pointed, fur: slate) }
        add("🐕") { animal(&$0, ears: .floppy, fur: sand) }
        add("🐎") { animal(&$0, ears: .pointed, fur: hide) }
        add("🐁") { animal(&$0, ears: .round, fur: stone) }
        add("🐣") { sheep(&$0, lamb: true) }
        add("🦅🕊🪶") { bird(&$0) }
        add("🐢") { d in
            d.oval(3, 7, 16, 9, moss)
            d.oval(16, 9, 6, 5, leaf)
            d.oval(19, 11, 1.5, 1.5, ink, stroke: nil)
            d.path(leaf) { p in
                p.move((3.5, 9)); p.curve((17.5, 10), (4, 21), (17, 21)); p.closeSubpath()
            }
            d.line([(7, 11), (10.5, 15), (14, 11)], pine, width: 1)
            d.line([(7, 8), (5, 4)], ink, width: 2)
            d.line([(14, 8), (16, 4)], ink, width: 2)
        }
        add("🐋") { d in
            d.path(lake) { p in
                p.move((3, 6)); p.curve((5, 15), (1, 10), (2, 14)); p.curve((15, 14), (8, 17), (12, 15))
                p.line((18, 12)); p.curve((23, 15), (19, 15), (21, 17)); p.curve((20, 9), (23, 12), (22, 10))
                p.curve((3, 6), (15, 4), (7, 3)); p.closeSubpath()
            }
            d.oval(5, 11, 2, 2, ink, stroke: nil)
            d.line([(8, 16), (8, 20)], lake, width: 1.5)
            d.line([(7, 19), (5, 20)], lake, width: 1.2)
            d.line([(9, 19), (12, 20)], lake, width: 1.2)
        }
        add("🌾") { wheat(&$0) }
        add("🌱🌿🍃🌴") { sprig(&$0) }
        add("🍂🍁") { sprig(&$0, tint: honey) }
        add("🍀") { d in
            d.line([(9, 3), (12, 10)], pine, width: 2)
            for point: (CGFloat, CGFloat) in [(6, 13), (12, 13), (6, 7), (12, 7)] {
                d.oval(point.0, point.1, 7, 7, leaf, stroke: pine, width: 1)
            }
        }
        add("🌻🌸") { flower(&$0) }
        add("🌳") { d in
            d.box(10, 3, 4, 10, 1.2, hide)
            d.path(moss) { p in
                p.move((5, 10)); p.curve((5, 17), (1, 12), (2, 16)); p.curve((11, 21), (6, 21), (8, 22))
                p.curve((18, 18), (14, 23), (18, 21)); p.curve((20, 11), (22, 19), (24, 13))
                p.curve((5, 10), (18, 8), (8, 8)); p.closeSubpath()
            }
            d.path(nil, stroke: leaf, width: 2) { p in
                p.move((6, 15)); p.curve((11, 19), (7, 18), (8, 18))
            }
        }
        add("🍄") { d in
            d.box(9, 3, 6, 10, 2, paper)
            d.path(red) { p in
                p.move((3, 10)); p.curve((12, 21), (2, 13), (6, 21)); p.curve((21, 10), (17, 21), (22, 13))
                p.curve((3, 10), (17, 8.5), (7, 8.5)); p.closeSubpath()
            }
            d.oval(7, 13, 3, 3, cream, stroke: nil)
            d.oval(13, 16, 3, 3, cream, stroke: nil)
            d.oval(16, 11.5, 2, 2, cream, stroke: nil)
        }
        add("✂") { scissors(&$0) }
        add("🧶🧵") { d in
            d.oval(4, 4, 16, 16, rose)
            d.path(nil, width: 1.1) { p in
                p.move((10, 4)); p.curve((16, 18), (9, 10), (12, 16))
                p.move((5, 9)); p.curve((19, 11), (10, 13), (16, 13))
                p.move((8, 18)); p.curve((16, 7), (13, 15), (16, 11))
                p.move((14, 4)); p.curve((22, 3), (18, 1), (20, 2))
            }
        }
        add("🫘") { d in
            d.path(hide) { p in
                p.move((4, 7)); p.curve((10, 19), (3, 12), (5, 18)); p.curve((17, 15), (14, 20), (20, 19))
                p.curve((18, 9), (14, 11), (15, 12)); p.curve((4, 7), (22, 5), (6, 2)); p.closeSubpath()
            }
            d.path(nil, stroke: sand, width: 2) { p in
                p.move((7, 10)); p.curve((10, 16), (6, 12), (8, 15))
            }
        }

        // Pasture controls and navigation
        add("📮") { mailbox(&$0) }
        add("🏠🏡🛖🏘🏚🏰🏗") { cottage(&$0, roof: red) }
        add("🏪🏨") { cottage(&$0, roof: moss, shop: true) }
        add("🏥") { cottage(&$0, roof: lake, medical: true) }
        add("🏫💒") { cottage(&$0, roof: slate) }
        add("🏦🏛") { bank(&$0) }
        add("⚙🔧") { gear(&$0) }
        add("📖📚📘") { book(&$0) }
        add("📒📋🧾🗒") { notebook(&$0, cover: lake) }
        add("📰📄") { notebook(&$0, cover: stone) }
        add("📜") { scroll(&$0) }
        add("✍✏📐") { pencil(&$0) }
        add("📤") { d in
            d.box(4, 3.5, 16, 8, 2.2, paper)
            d.line([(6, 8), (6, 6), (18, 6), (18, 8)], hide, width: 1.4)
            d.poly([(9, 9), (15, 9), (15, 15), (19, 15), (12, 21), (5, 15), (9, 15)], leaf)
        }
        add("🔄🔁") { d in
            d.path(nil, stroke: moss, width: 2.4) { p in
                p.move((5, 10)); p.curve((18, 15), (4, 18), (12, 21))
                p.move((19, 14)); p.curve((6, 9), (20, 6), (12, 3))
            }
            d.poly([(13, 15), (19, 13), (20, 19)], leaf, width: 1)
            d.poly([(11, 9), (5, 11), (4, 5)], leaf, width: 1)
        }
        add("🔀") { d in
            d.path(nil, stroke: moss, width: 2) { p in
                p.move((4, 7)); p.curve((18, 17), (11, 6), (12, 18))
                p.move((4, 17)); p.curve((18, 7), (11, 18), (12, 6))
            }
            d.poly([(16, 13), (16, 21), (21, 17)], leaf, width: 1)
            d.poly([(16, 3), (16, 11), (21, 7)], leaf, width: 1)
        }
        add("📸🖼") { camera(&$0) }
        add("💾") { d in
            d.poly([(4, 3), (20, 3), (20, 17), (16, 21), (4, 21)], slate)
            d.box(7, 5, 10, 7, 1.1, white, width: 1)
            d.box(7, 15, 8, 5, 1, lake, stroke: nil)
            d.line([(9, 8), (15, 8)], slate, width: 1)
        }
        add("🗺") { map(&$0) }
        add("🧭") { compass(&$0) }
        add("👀") { eyes(&$0) }
        add("🙈") { d in
            d.oval(2.5, 7, 5, 7, hide)
            d.oval(16.5, 7, 5, 7, hide)
            d.oval(5, 4, 14, 16, sand)
            d.oval(7, 5.5, 10, 7, paper, stroke: nil)
            d.line([(10, 8), (12, 7), (14, 8)], ink, width: 1.2)
            d.poly([(4, 12), (7, 16), (12, 14), (11, 10), (7, 9)], hide)
            d.poly([(20, 12), (17, 16), (12, 14), (13, 10), (17, 9)], hide)
            d.line([(7, 13), (10, 12)], sand, width: 1)
            d.line([(17, 13), (14, 12)], sand, width: 1)
        }
        add("⏸") { d in
            d.box(5.5, 4.5, 4.2, 15, 1.1, ink, stroke: nil)
            d.box(14.3, 4.5, 4.2, 15, 1.1, ink, stroke: nil)
        }
        add("▶") { $0.poly([(7, 4), (20, 12), (7, 20)], moss) }
        add("◀") { $0.poly([(17, 4), (4, 12), (17, 20)], moss) }
        add("⏩⏭") { d in
            d.poly([(3, 5), (12, 12), (3, 19)], moss)
            d.poly([(12, 5), (21, 12), (12, 19)], moss)
        }
        add("✕") { d in
            d.line([(6, 6), (18, 18)], ink, width: 2.7)
            d.line([(6, 18), (18, 6)], ink, width: 2.7)
        }
        add("⏹") { $0.box(5, 5, 14, 14, 2.3, red) }
        add("❗❓ℹ") { alert(&$0, kind: .information) }
        add("❗") { alert(&$0, kind: .urgent) }
        add("❓") { alert(&$0, kind: .question) }
        add("⚠🆘") { alert(&$0, kind: .warning) }
        add("⛔🚫🙅") { d in
            d.oval(3, 3, 18, 18, rose)
            d.line([(7, 7), (17, 17)], red, width: 2.8)
        }
        add("✅👍") { d in
            d.oval(3, 3, 18, 18, moss)
            d.line([(7.5, 12), (10.5, 8.8), (16.5, 15.6)], cream, width: 2.5)
        }
        add("❌➖") { d in
            d.oval(3, 3, 18, 18, red)
            d.line([(8.5, 8.5), (15.5, 15.5)], white, width: 2.2)
            d.line([(8.5, 15.5), (15.5, 8.5)], white, width: 2.2)
        }
        add("🔒") { lock(&$0) }
        add("🔑") { d in
            d.oval(3, 10, 10, 10, gold)
            d.oval(6, 13, 4, 4, cream, width: 1)
            d.poly([(11, 13), (21, 5), (18, 2.5), (16, 4.5), (18, 6), (16, 7.5), (14.5, 6), (9, 11)], gold)
        }
        add("🔎🕵") { d in
            d.line([(14, 9), (20, 3)], ink, width: 4)
            d.line([(14, 9), (20, 3)], hide, width: 1.9)
            d.oval(3, 8, 13, 13, sky)
            d.path(nil, stroke: white, width: 1.8) { p in
                p.move((6, 14)); p.curve((9, 18), (6, 16), (7, 18))
            }
        }
        add("⏳") { hourglass(&$0) }
        add("⏱") { clock(&$0) }
        add("📅") { calendar(&$0) }
        add("📌") { d in
            d.line([(6, 4), (11, 10)], ink, width: 2)
            d.poly([(8, 10), (11, 7), (14, 10), (14, 13), (18, 15), (19, 18), (16, 21), (13, 20), (11, 16), (8, 16), (5, 13)], red)
        }
        add("🏷🎟") { tag(&$0) }
        add("🎮") { controller(&$0) }
        add("📱📲📞") { phone(&$0) }
        add("💻🖥📡") { d in
            d.box(3, 7, 18, 13, 2, slate)
            d.box(5, 9, 14, 9, 1, sky, stroke: nil)
            d.line([(12, 7), (12, 4)], ink, width: 2)
            d.line([(8, 4), (16, 4)], ink, width: 2)
        }
        add("🎴") { cards(&$0, tint: plum) }
        add("💌") { envelope(&$0) }
        add("🎲") { dice(&$0) }
        add("💬💭") { bubble(&$0) }
        add("🤖👽") { robot(&$0) }
        add("🛒") { cart(&$0) }
        add("💼🎒") { satchel(&$0) }
        add("🎯") { target(&$0) }
        add("🏁") { flag(&$0) }
        add("📈📉📊") { graph(&$0, growing: true) }
        add("📉") { graph(&$0, growing: false) }
        add("🛡") { shield(&$0) }
        add("⚖") { balance(&$0) }
        add("🔔") { bell(&$0) }
        add("🧱") { bricks(&$0) }
        add("🔨") { hammer(&$0) }
        add("🚪") { d in
            d.box(5, 3, 14, 18, 1.2, hide)
            d.box(8, 3, 9, 16, 0.8, sand)
            d.oval(12.5, 10, 2, 2, gold, width: 1)
            d.line([(4, 3), (21, 3)], ink, width: 1.7)
        }
        add("🧹") { d in
            d.line([(9, 9), (19, 20)], ink, width: 3.6)
            d.line([(9, 9), (19, 20)], hide, width: 1.6)
            d.poly([(2, 5), (7, 2), (13, 10), (8, 13)], gold)
            d.line([(7, 10), (11, 7)], honey, width: 1.4)
        }
        add("🗑") { d in
            d.poly([(5, 16), (19, 16), (17, 3), (7, 3)], stone)
            d.box(4, 15, 16, 3, 1.1, slate)
            d.box(9, 18, 6, 2, 1, stone)
            d.line([(9, 13), (10, 6)], slate, width: 1)
            d.line([(15, 13), (14, 6)], slate, width: 1)
        }

        // Milestones, status and events
        add("⭐🌟★✨") { star(&$0, tint: gold) }
        add("❤️♥💕💔") { heart(&$0) }
        add("💔") { d in
            heart(&d)
            d.line([(13, 17), (10, 13), (14, 12), (11.5, 7)], cream, width: 1.4)
        }
        add("🏆") { trophy(&$0) }
        add("🏅🎖🥇🥈🥉") { medal(&$0) }
        add("👑") { crown(&$0) }
        add("🎓") { d in
            d.path(plum) { p in
                p.move((6, 12)); p.line((6, 7)); p.curve((18, 7), (9, 3), (15, 3)); p.line((18, 12)); p.closeSubpath()
            }
            d.poly([(2, 14), (12, 19), (22, 14), (12, 9)], slate)
            d.line([(19, 13), (19, 7)], honey, width: 1.5)
            d.oval(18, 5, 2, 2.5, gold)
        }
        add("🎁🧧") { gift(&$0) }
        add("🎉") { party(&$0) }
        add("💡") { bulb(&$0) }
        add("🔥🕯🏮") { fire(&$0) }
        add("🔦") { d in
            d.poly([(5, 6), (9, 3), (16, 11), (12, 15)], slate)
            d.poly([(11, 15), (16, 10), (21, 14), (20, 18), (16, 22)], gold)
            d.line([(17, 20), (21, 16)], honey, width: 1.3)
        }
        add("⚡") { $0.poly([(13, 22), (5, 10), (11, 10), (10, 2), (20, 14), (14, 14)], gold) }
        add("💎🔷") { diamond(&$0) }
        add("💍") { d in
            d.oval(5, 3, 14, 14, gold)
            d.oval(8, 6, 8, 8, cream, width: 1)
            d.poly([(8, 17), (12, 21), (16, 17), (12, 13)], sky)
        }
        add("🚀") { rocket(&$0) }
        add("💥💢") { star(&$0, tint: red) }
        add("💀☠") { skull(&$0) }
        add("💊🩹🩺💉🧪🧯🧬🦠") { medicine(&$0) }
        add("💉") { syringe(&$0) }
        add("🧪") { vial(&$0) }
        add("🦠") { germ(&$0) }
        add("☀🌅🌇") { sun(&$0) }
        add("🌙🌗💤") { moon(&$0) }
        add("❄") { snowflake(&$0) }
        add("⛄") { snowman(&$0) }
        add("🌨") { cloud(&$0, weather: .snow) }
        add("🌧") { cloud(&$0, weather: .rain) }
        add("⛅") { cloud(&$0, weather: .sun) }
        add("🌬💨🌪") { wind(&$0) }
        add("💧") { water(&$0) }
        add("🌍🌐") { globe(&$0) }
        add("🦋") { butterfly(&$0) }
        add("🤒😴😣😱😞😵😭😢") { face(&$0, calm: false) }
        add("🙂😊😅🤫🤗") { face(&$0, calm: true) }
        add("👋✋👉💪🙏🤝") { hand(&$0) }
        add("👴👶👦👷🤵🧍🤷🧘🏃👨‍👩‍👧💑") { person(&$0) }
        add("🧥") { garment(&$0) }
        add("🥣🍲🍵🍶") { bowl(&$0) }
        add("🧀🍖") { food(&$0) }
        add("🎂") { cake(&$0) }

        // The upgrade path uses little destination and vehicle badges.
        add("🏝🏖") { island(&$0) }
        add("🏕⛺") { tent(&$0) }
        add("🚌🚗🚙🏎🚚🚜🛵🚲") { truck(&$0) }
        add("🛥🛟") { boat(&$0) }
        add("🛩🚁") { plane(&$0) }
        add("🎡🎠🎢⛲") { wheel(&$0) }
        add("🟢") { $0.oval(4, 4, 16, 16, leaf) }
        add("🟠") { $0.oval(4, 4, 16, 16, gold) }
        add("🟣") { $0.oval(4, 4, 16, 16, lavender) }
        add("🔵") { $0.oval(4, 4, 16, 16, lake) }
        add("⚫") { $0.oval(4, 4, 16, 16, ink) }
        add("🟧") { $0.box(4, 4, 16, 16, 2, honey) }
        add("⬜") { $0.box(4, 4, 16, 16, 2, white) }
        add("🔻") { $0.poly([(4, 18), (20, 18), (12, 5)], red) }
        add("🔟") { d in
            d.box(3, 3, 18, 18, 3, slate)
            d.line([(6, 15), (9, 17), (9, 7)], cream, width: 1.6)
            d.path(nil, stroke: cream, width: 1.6) { $0.addEllipse(in: CGRect(x: 13, y: 7, width: 4.5, height: 10)) }
        }
        return result
    }()
}

private extension CGMutablePath {
    func move(_ point: (CGFloat, CGFloat)) {
        move(to: CGPoint(x: point.0, y: point.1))
    }

    func line(_ point: (CGFloat, CGFloat)) {
        addLine(to: CGPoint(x: point.0, y: point.1))
    }

    func curve(_ point: (CGFloat, CGFloat), _ first: (CGFloat, CGFloat), _ second: (CGFloat, CGFloat)) {
        addCurve(to: CGPoint(x: point.0, y: point.1),
                 control1: CGPoint(x: first.0, y: first.1), control2: CGPoint(x: second.0, y: second.1))
    }
}

private extension GameIcons {
    static func coin(_ d: inout Drawing) {
        d.oval(2.5, 2.5, 19, 19, honey)
        d.oval(3.5, 4.5, 16.4, 16.5, gold, width: 1)
        d.path(nil, stroke: cream, width: 1.4) { p in
            p.move((6, 14)); p.curve((10, 18.5), (6, 16), (8, 18))
        }
        d.oval(9.3, 9, 5.3, 6.1, cream, stroke: honey, width: 1.2)
    }

    static func bag(_ d: inout Drawing) {
        d.path(gold) { p in
            p.move((8.5, 16)); p.line((6, 21)); p.curve((18, 21), (9, 19), (15, 23))
            p.line((15.4, 16)); p.curve((21, 7), (19, 13), (21, 10))
            p.curve((18, 3), (21, 4), (20, 3)); p.curve((6, 3), (14, 2), (10, 2))
            p.curve((3, 7), (4, 3), (3, 4)); p.curve((8.5, 16), (3, 11), (6, 14)); p.closeSubpath()
        }
        d.line([(8.5, 16.3), (15.5, 16.3)], hide, width: 1.9)
        d.path(nil, stroke: honey, width: 1.7) { p in
            p.move((15, 13)); p.curve((9, 12), (12, 15), (8, 14)); p.curve((15, 8), (10, 9), (16, 11))
            p.curve((9, 7), (14, 6), (11, 6))
        }
        d.line([(12, 5.6), (12, 14.4)], hide, width: 1.3)
    }

    static func sheep(_ d: inout Drawing, lamb: Bool = false) {
        if lamb {
            d.line([(8, 7), (7, 3.5)], ink, width: 2)
            d.line([(15, 7), (16, 3.5)], ink, width: 2)
            d.path(white) { p in
                p.move((5, 9)); p.curve((4, 15), (2, 10), (2, 13)); p.curve((8, 18), (4, 17), (6, 18))
                p.curve((14, 19), (9, 21), (13, 21)); p.curve((20, 17), (16, 20), (19, 19))
                p.curve((21, 12), (22, 16), (23, 14)); p.curve((19, 8), (22, 9), (20, 8))
                p.curve((5, 9), (17, 5), (7, 5)); p.closeSubpath()
            }
            d.oval(17.3, 11, 4.3, 2.8, hide)
            d.oval(6.4, 11, 4.3, 2.8, hide)
            d.oval(9, 8, 9, 8, sand)
            d.oval(11, 12, 1.4, 1.4, ink, stroke: nil)
            d.oval(14.7, 12, 1.4, 1.4, ink, stroke: nil)
            d.line([(12.2, 9.8), (13.5, 9.2), (14.6, 9.8)], ink, width: 0.8)
            return
        }
        d.line([(7, 7), (6.5, 3.7)], ink, width: 2)
        d.line([(14, 7), (14.5, 3.7)], ink, width: 2)
        d.oval(2, 9, 4.2, 4, paper)
        d.path(white) { p in
            p.move((4, 9)); p.curve((4, 14), (2, 10), (2, 12)); p.curve((7, 18), (4, 16), (5, 18))
            p.curve((12, 18.7), (8, 20), (11, 20)); p.curve((17, 17), (14, 20), (16, 19))
            p.curve((19, 12), (19, 17), (21, 14)); p.curve((16, 8), (20, 10), (18, 8))
            p.curve((12, 7.5), (15, 6), (13, 6)); p.curve((8, 7.2), (11, 6), (9, 6))
            p.curve((4, 9), (6, 7), (5, 7)); p.closeSubpath()
        }
        d.path(slate) { p in
            p.move((15.5, 14)); p.curve((19, 16), (16, 16), (18, 16)); p.curve((22, 11), (21, 16), (22, 13))
            p.curve((16, 10.6), (21, 9), (18, 9)); p.curve((15.5, 14), (15, 11), (14, 13)); p.closeSubpath()
        }
        d.oval(16.6, 14.5, 3.5, 2.3, hide, width: 0.9)
        d.oval(19.1, 12.7, 1.45, 1.45, white, stroke: nil)
        d.path(nil, stroke: paper, width: 1.2) { p in
            p.move((5.7, 13)); p.curve((9.2, 16), (6.2, 15.5), (7.5, 16))
        }
    }

    enum Ears { case pointed, floppy, round }

    static func animal(_ d: inout Drawing, ears: Ears = .round, fur: CGColor = sand) {
        if ears == .round {
            d.oval(2.5, 13, 7, 7, fur)
            d.oval(14.5, 13, 7, 7, fur)
        }
        if ears == .pointed {
            d.poly([(5, 12), (3.5, 21), (10, 17), (14, 17), (20.5, 21), (19, 12)], fur)
            d.poly([(5, 19), (8, 16), (6.4, 15)], rose, stroke: nil)
            d.poly([(19, 19), (16, 16), (17.6, 15)], rose, stroke: nil)
        }
        d.path(fur) { p in
            p.move((4, 13)); p.curve((12, 18), (5, 16), (9, 18)); p.curve((20, 13), (15, 18), (19, 16))
            p.curve((17, 7), (22, 10), (20, 8)); p.curve((12, 4), (15, 6), (15, 4))
            p.curve((7, 7), (9, 4), (9, 6)); p.curve((4, 13), (4, 8), (2, 10)); p.closeSubpath()
        }
        if ears == .floppy {
            d.path(hide) { p in
                p.move((6, 17)); p.curve((3.3, 9.5), (2, 18), (0, 11)); p.curve((6, 17), (6.5, 9), (7, 14)); p.closeSubpath()
            }
            d.path(hide) { p in
                p.move((18, 17)); p.curve((20.7, 9.5), (22, 18), (24, 11)); p.curve((18, 17), (17.5, 9), (17, 14)); p.closeSubpath()
            }
        }
        d.oval(7, 11, 2.1, 2.1, ink, stroke: nil)
        d.oval(14.9, 11, 2.1, 2.1, ink, stroke: nil)
        d.oval(9.7, 6.6, 4.6, 2.8, ink, stroke: nil)
    }

    static func bird(_ d: inout Drawing) {
        d.path(hide) { p in
            p.move((12, 9)); p.curve((2, 18), (7, 8), (3, 12)); p.curve((12, 13), (5, 17), (7, 15))
            p.curve((22, 18), (16, 16), (18, 17)); p.curve((17, 9), (21, 14), (20, 10))
            p.line((15, 6)); p.line((9, 5)); p.closeSubpath()
        }
        d.oval(10.8, 10.7, 5.7, 6.2, cream, width: 1.1)
        d.poly([(15, 14), (19, 13), (15.5, 11.8)], gold, width: 0.9)
        d.oval(13.5, 13.5, 1.25, 1.25, ink, stroke: nil)
    }

    static func wheat(_ d: inout Drawing) {
        d.path(nil, stroke: moss, width: 2) { p in
            p.move((5, 3)); p.curve((15, 21), (8, 8), (12, 15))
        }
        for i in 0..<3 {
            let x = CGFloat(i) * 2.4 + 6
            let y = CGFloat(i) * 3.75 + 6
            d.path(gold, width: 1) { p in
                p.move((x + 2.8, y)); p.curve((x - 0.5, y + 6), (x + 0.2, y), (x - 1.2, y + 3))
                p.curve((x + 2.8, y), (x + 2.2, y + 5.7), (x + 3.7, y + 3)); p.closeSubpath()
            }
            d.path(gold, width: 1) { p in
                p.move((x + 2.7, y)); p.curve((x + 8.4, y + 2.8), (x + 4, y + 2.7), (x + 6, y + 3.5))
                p.curve((x + 2.7, y), (x + 7.4, y - 0.5), (x + 4.3, y - 1)); p.closeSubpath()
            }
        }
    }

    static func sprig(_ d: inout Drawing, tint: CGColor = leaf) {
        d.path(nil, stroke: pine, width: 1.9) { p in
            p.move((5, 3)); p.curve((13, 17), (8, 7), (12.8, 12))
        }
        d.path(tint, stroke: pine, width: 1.2) { p in
            p.move((12, 12)); p.curve((20, 20), (12, 17), (16, 20.5)); p.curve((12, 12), (20.5, 16), (17, 12)); p.closeSubpath()
        }
        d.path(tint, stroke: pine, width: 1.2) { p in
            p.move((9, 9)); p.curve((4, 17), (5, 9), (3, 12)); p.curve((9, 9), (8, 16), (10, 13)); p.closeSubpath()
        }
        d.path(tint, stroke: pine, width: 1.2) { p in
            p.move((7.5, 5.4)); p.curve((17, 9), (9.5, 10), (15, 11)); p.curve((7.5, 5.4), (15, 5), (11, 4.5)); p.closeSubpath()
        }
    }

    static func flower(_ d: inout Drawing) {
        d.line([(11, 3), (12, 12)], pine, width: 2)
        d.path(leaf, stroke: pine, width: 1.1) { p in
            p.move((11, 4)); p.curve((18, 7), (15, 4), (17, 5)); p.curve((11, 4), (17, 11), (13, 8)); p.closeSubpath()
        }
        for point: (CGFloat, CGFloat) in [(8.5, 16), (12.8, 13.5), (11.5, 10), (6.5, 10), (5, 13.5)] {
            d.oval(point.0, point.1, 6.4, 6.4, gold, width: 1.1)
        }
        d.oval(8.2, 12.6, 7.6, 7.6, honey, width: 1.1)
        d.oval(10.2, 15.6, 2, 2, cream, stroke: nil)
    }

    static func scissors(_ d: inout Drawing) {
        d.poly([(10, 10), (4.7, 3), (4.8, 6.8), (14, 16), (16, 14.5)], sky, width: 1.1)
        d.poly([(14, 10), (19.3, 3), (19.2, 6.8), (10, 16), (8, 14.5)], sky, width: 1.1)
        for x: CGFloat in [3, 13] {
            d.oval(x, 13.3, 8, 8, red, width: 1.1)
            d.oval(x + 2.1, 15.4, 3.8, 3.8, cream, width: 0.8)
        }
        d.oval(10.95, 10, 2.1, 2.1, slate, stroke: nil)
    }

    static func mailbox(_ d: inout Drawing) {
        d.box(9.5, 2, 4.5, 9, 0.9, sand)
        d.path(red) { p in
            p.move((3, 8)); p.line((3, 15)); p.curve((8, 21), (3, 19), (5, 21)); p.line((17, 21))
            p.curve((22, 16), (20, 21), (22, 18)); p.line((22, 9)); p.curve((20, 7), (22, 8), (21, 7))
            p.line((5, 7)); p.curve((3, 8), (4, 7), (3, 7.5)); p.closeSubpath()
        }
        d.path(rose) { p in
            p.move((3.3, 8)); p.line((3.3, 15)); p.curve((8, 20.9), (3.3, 18.2), (5.5, 20.9))
            p.curve((12.8, 15), (10.8, 20.9), (12.8, 18.2)); p.line((12.8, 7.2)); p.line((5, 7.2)); p.closeSubpath()
        }
        d.box(5.2, 12, 5.6, 4.1, 0.9, cream, width: 0.9)
        d.line([(15.8, 13), (15.8, 21)], ink, width: 1.4)
        d.box(15.4, 18.8, 4.3, 3.5, 0.65, gold, width: 1)
    }

    static func cottage(_ d: inout Drawing, roof: CGColor, shop: Bool = false, medical: Bool = false) {
        d.box(15.8, 15.5, 3.5, 5.5, 0.6, hide, width: 1.2)
        d.box(4.3, 3.8, 15.4, 12.8, 1, paper)
        d.poly([(2.2, 14.3), (11.8, 21.1), (21.8, 14.2), (20.8, 12.6), (11.9, 18.4), (3.3, 12.5)], roof)
        d.box(10.2, 3.85, 4.3, 7.4, 0.65, hide, width: 1.15)
        d.box(6, 8.3, 3.4, 3.4, 0.45, sky, width: 1)
        if shop {
            d.poly([(5, 13), (19, 13), (21, 10), (3, 10)], cream, width: 1.1)
            for x: CGFloat in [6, 11, 16] {
                d.line([(x, 12.5), (x - 0.7, 10.5)], roof, width: 2)
            }
        } else if medical {
            d.line([(15.9, 9.9), (18.5, 9.9)], red, width: 1.4)
            d.line([(17.2, 8.6), (17.2, 11.2)], red, width: 1.4)
        } else {
            d.box(15.5, 8.3, 2.8, 3.4, 0.45, sky, width: 1)
        }
    }

    static func bank(_ d: inout Drawing) {
        d.box(3, 3, 18, 3.1, 0.7, sand, width: 1.2)
        for x: CGFloat in [5, 10.5, 16] {
            d.box(x, 6.1, 3, 9.2, 0.5, cream, width: 1.15)
        }
        d.poly([(2.2, 14.5), (12, 21), (21.8, 14.5), (21, 12.6), (3, 12.6)], sky)
        d.oval(10.5, 15.5, 3, 2.5, cream, width: 0.9)
    }

    static func gear(_ d: inout Drawing) {
        d.oval(4, 4, 16, 16, slate)
        let teeth = (0..<8).flatMap { index -> [(CGFloat, CGFloat)] in
            let center = CGFloat(index) * .pi / 4
            return [(-0.39, 7.7), (-0.20, 7.7), (-0.15, 10.3), (0.15, 10.3), (0.20, 7.7)].map {
                (12 + cos(center + $0.0) * $0.1, 12 + sin(center + $0.0) * $0.1)
            }
        }
        d.poly(teeth, stone, width: 1.15)
        d.oval(8.1, 8.1, 7.8, 7.8, sky, width: 1.3)
        d.oval(10.3, 10.3, 3.4, 3.4, slate, stroke: nil)
    }

    static func book(_ d: inout Drawing) {
        d.path(lake) { p in
            p.move((2, 5)); p.line((2, 17)); p.curve((12, 17), (5, 19.5), (9, 19)); p.curve((22, 17), (15, 19), (19, 19.5))
            p.line((22, 5)); p.curve((12, 4), (18.5, 6), (16, 5.5)); p.curve((2, 5), (8, 5.5), (5.5, 6)); p.closeSubpath()
        }
        d.path(cream, width: 1.1) { p in
            p.move((3.3, 7)); p.line((3.3, 18.3)); p.curve((12, 17.6), (6, 20), (9.5, 19.5))
            p.curve((20.7, 18.3), (14.5, 19.5), (18, 20)); p.line((20.7, 7))
            p.curve((12, 6), (17.6, 8.1), (15.2, 7.6)); p.curve((3.3, 7), (8.8, 7.6), (6.4, 8.1)); p.closeSubpath()
        }
        d.line([(12, 17.4), (12, 6.2)], hide, width: 1.1)
        for y: CGFloat in [11, 14.5] {
            d.line([(5.6, y + 0.5), (9.5, y)], sand, width: 1)
            d.line([(14.5, y), (18.4, y + 0.5)], sand, width: 1)
        }
    }

    static func notebook(_ d: inout Drawing, cover: CGColor) {
        d.box(4.5, 3.1, 15, 17.8, 2.4, cover)
        d.box(7.2, 5.2, 11.3, 13.7, 1.1, cream, width: 1)
        for y: CGFloat in [8.4, 13.4, 17.4] {
            d.line([(3.3, y), (6.5, y)], ink, width: 1.15)
        }
        for y: CGFloat in [8.6, 11.4, 14.2] {
            d.line([(9.1, y), (16.4, y)], hide, width: 1)
        }
    }

    static func scroll(_ d: inout Drawing) {
        d.path(cream) { p in
            p.move((5, 4)); p.curve((6.4, 7), (6.5, 4), (6.4, 6)); p.line((6.4, 17.3))
            p.curve((10, 21), (6.5, 20), (8, 21)); p.line((20.8, 21)); p.curve((18, 17.5), (19, 20.1), (18, 19))
            p.line((18, 7)); p.curve((14.8, 4), (18, 5), (17, 4)); p.closeSubpath()
        }
        d.path(paper, width: 1.1) { p in
            p.move((14.8, 4)); p.line((5.4, 4)); p.curve((2.8, 7.4), (3.3, 4), (2.7, 5.5)); p.line((2.8, 8.1))
            p.line((13.5, 8.1)); p.curve((14.8, 4), (13, 6), (13.5, 4)); p.closeSubpath()
        }
        for y: CGFloat in [11, 14, 17] {
            d.line([(9, y), (15.7, y)], hide, width: 1.1)
        }
    }

    static func pencil(_ d: inout Drawing) {
        d.poly([(4, 3.3), (5.5, 9.1), (17.7, 21), (21.5, 17.1), (9.1, 4.7)], gold)
        d.poly([(4, 3.3), (5.5, 9.1), (9.1, 4.7)], paper, width: 1)
        d.poly([(15.8, 19.1), (17.7, 21), (21.5, 17.1), (19.7, 15.4)], rose, width: 1)
        d.line([(6, 6.4), (4.4, 4.5)], ink, width: 1.3)
    }

    static func camera(_ d: inout Drawing) {
        d.box(7, 16, 7.8, 3.7, 1.2, slate, width: 1.1)
        d.box(2.5, 4.7, 19, 12.3, 2.3, slate)
        d.box(3.6, 12.3, 16.8, 3.5, 0.6, stone, stroke: nil)
        d.oval(7.4, 5.5, 10.4, 10.4, sky)
        d.oval(10.1, 8.1, 5.2, 5.2, lake, width: 1)
        d.oval(11, 11, 2, 1.5, cream, stroke: nil)
        d.oval(18.1, 13.6, 1.6, 1.6, cream, stroke: nil)
    }

    static func map(_ d: inout Drawing) {
        d.poly([(2.5, 17.5), (8.7, 20.5), (15.3, 17.9), (21.5, 20.1), (21.5, 6.2),
                (15.3, 3.5), (8.7, 6.1), (2.5, 3.9)], paper)
        d.poly([(2.9, 17), (8.6, 19.7), (8.6, 6.9), (2.9, 4.8)], leaf, stroke: nil)
        d.poly([(15.4, 17.1), (20.8, 19.1), (20.8, 6.8), (15.4, 4.4)], leaf, stroke: nil)
        d.line([(8.7, 20), (8.7, 6.2)], hide, width: 1)
        d.line([(15.3, 17.9), (15.3, 3.5)], hide, width: 1)
        d.path(nil, stroke: lake, width: 1.6) { p in
            p.move((3, 10)); p.curve((12, 11.8), (6, 13), (9, 10)); p.curve((21, 12), (16, 14), (17, 9))
        }
        d.oval(14.5, 13.3, 4.1, 4.1, red, width: 0.85)
    }

    static func compass(_ d: inout Drawing) {
        d.oval(3, 3, 18, 18, sand)
        d.oval(5, 5, 14, 14, cream, width: 1.05)
        d.poly([(16.4, 17), (13.6, 10.3), (7.5, 7.1), (10, 13.7)], lake, width: 1)
        d.poly([(16.4, 17), (13.6, 10.3), (10, 13.7)], red, width: 1)
    }

    static func eyes(_ d: inout Drawing) {
        d.oval(2.4, 5.2, 9, 13.6, white)
        d.oval(12.5, 5.2, 9, 13.6, white)
        d.oval(6.6, 8.7, 3.5, 6.4, ink, stroke: nil)
        d.oval(16.7, 8.7, 3.5, 6.4, ink, stroke: nil)
        d.oval(7.4, 12.9, 1.2, 1.2, cream, stroke: nil)
        d.oval(17.5, 12.9, 1.2, 1.2, cream, stroke: nil)
    }

    enum Alert { case warning, urgent, information, question }

    static func alert(_ d: inout Drawing, kind: Alert) {
        if kind == .warning {
            d.poly([(3, 4.8), (12, 20.8), (21, 4.8)], gold, width: 1.5)
        } else {
            let fill = kind == .urgent ? gold : sky
            d.oval(2.5, 2.5, 19, 19, fill)
        }
        if kind == .question {
            d.path(nil, width: 1.8) { p in
                p.move((8.5, 15.3)); p.curve((15.4, 14.6), (9, 19), (16.3, 18.5))
                p.curve((12, 10.5), (15, 13), (12, 13)) 
            }
            d.oval(11.1, 6.7, 1.8, 1.8, ink, stroke: nil)
        } else if kind == .information {
            d.line([(12, 7.2), (12, 12.4)], ink, width: 2.1)
            d.oval(11, 14.3, 2, 2, ink, stroke: nil)
        } else {
            d.line([(12, 12.3), (12, kind == .warning ? 15.7 : 16.6)], ink, width: 2.2)
            d.oval(10.85, 7.5, 2.3, 2.3, ink, stroke: nil)
        }
    }

    static func lock(_ d: inout Drawing) {
        d.path(nil, stroke: ink, width: 3.7) { p in
            p.move((7.6, 11)); p.line((7.6, 15.6)); p.curve((16.4, 15.6), (7.6, 21.5), (16.4, 21.5)); p.line((16.4, 11))
        }
        d.path(nil, stroke: stone, width: 1.6) { p in
            p.move((7.6, 11)); p.line((7.6, 15.6)); p.curve((16.4, 15.6), (7.6, 21.5), (16.4, 21.5)); p.line((16.4, 11))
        }
        d.box(4.8, 3.9, 14.4, 9.8, 2, gold)
        d.oval(10.55, 8.5, 2.9, 2.9, ink, stroke: nil)
        d.line([(12, 7.2), (12, 9.4)], ink, width: 1.4)
    }

    static func hourglass(_ d: inout Drawing) {
        d.path(sky, width: 1.3) { p in
            p.move((6.3, 18.9)); p.line((17.7, 18.9)); p.curve((13, 12), (17.5, 15), (15.2, 14))
            p.curve((17.7, 5.1), (15.2, 10), (17.5, 9)); p.line((6.3, 5.1))
            p.curve((11, 12), (6.5, 9), (8.8, 10)); p.curve((6.3, 18.9), (8.8, 14), (6.5, 15)); p.closeSubpath()
        }
        d.poly([(8.2, 5.8), (12, 9.3), (15.8, 5.8)], gold, stroke: nil)
        d.poly([(8.3, 16.3), (15.7, 16.3), (12, 13)], gold, stroke: nil)
        d.box(4.5, 18.1, 15, 3.1, 1.1, hide, width: 1.15)
        d.box(4.5, 2.8, 15, 3.1, 1.1, hide, width: 1.15)
    }

    static func clock(_ d: inout Drawing) {
        d.box(9.5, 19, 5, 2.3, 0.7, slate, width: 1.15)
        d.oval(3.7, 3.1, 16.6, 16.6, stone)
        d.oval(5.4, 4.8, 13.2, 13.2, cream, width: 1)
        d.line([(12, 15.4), (12, 11.2), (15, 10)], red, width: 1.65)
        d.oval(11.1, 10.3, 1.8, 1.8, ink, stroke: nil)
    }

    static func calendar(_ d: inout Drawing) {
        d.box(3.6, 4.2, 16.8, 15, 2, cream)
        d.box(3.9, 14.5, 16.2, 4.35, 1, red, stroke: nil)
        for x: CGFloat in [8, 16] {
            d.line([(x, 17.5), (x, 21)], ink, width: 1.8)
        }
        d.line([(8, 10), (10.7, 7.6), (15.8, 12)], moss, width: 1.75)
    }

    static func tag(_ d: inout Drawing) {
        d.poly([(3.5, 12), (12, 20), (20.5, 20), (20.5, 11.4), (12.1, 3.8)], gold)
        d.oval(15.8, 15.2, 2.8, 2.8, cream, width: 0.85)
        d.line([(7.7, 12.7), (12.3, 8.2)], honey, width: 1.4)
        d.line([(10.2, 15.1), (14.8, 10.6)], honey, width: 1.4)
    }

    static func controller(_ d: inout Drawing) {
        d.path(lavender) { p in
            p.move((4.1, 7)); p.curve((7, 17.7), (1, 6), (2.8, 17)); p.curve((12, 16.5), (9, 18.5), (10.3, 16.5))
            p.curve((17, 17.7), (13.7, 16.5), (15, 18.5)); p.curve((19.9, 7), (21.2, 17), (23, 6))
            p.curve((15, 7.8), (18.3, 5), (16.6, 6.2)); p.curve((9, 7.8), (13.5, 9.2), (10.5, 9.2))
            p.curve((4.1, 7), (7.4, 6.2), (5.7, 5)); p.closeSubpath()
        }
        d.line([(5.8, 12.5), (9.7, 12.5)], ink, width: 1.45)
        d.line([(7.75, 10.55), (7.75, 14.45)], ink, width: 1.45)
        d.oval(15, 12.7, 2.1, 2.1, red, width: 0.7)
        d.oval(17.5, 10.3, 2.1, 2.1, gold, width: 0.7)
    }

    static func phone(_ d: inout Drawing) {
        d.box(6.3, 2.5, 11.4, 19, 2.2, slate)
        d.box(8, 6, 8, 12.3, 0.8, sky, width: 0.95)
        d.line([(10.4, 19.6), (13.6, 19.6)], cream, width: 0.9)
        d.oval(11.2, 3.6, 1.6, 1.6, cream, stroke: nil)
    }

    static func cards(_ d: inout Drawing, tint: CGColor) {
        d.poly([(2.6, 8), (7.8, 4.2), (16, 15.2), (10.8, 19.4)], sky)
        d.box(8.3, 3.2, 12.2, 17.8, 1.9, tint)
        d.box(10, 5, 8.8, 14.2, 1.1, cream, stroke: nil)
        d.poly([(14.4, 16.9), (17.5, 12.4), (14.4, 7.8), (11.3, 12.4)], tint, stroke: ink, width: 0.9)
    }

    static func envelope(_ d: inout Drawing) {
        d.box(3, 5.8, 18, 12.4, 1.8, paper)
        d.line([(3.8, 17.3), (12, 11.2), (20.2, 17.3)], ink, width: 1.4)
        d.oval(10.1, 9.4, 3.8, 3.8, red, width: 0.9)
    }

    static func dice(_ d: inout Drawing) {
        d.box(4.1, 4.1, 15.8, 15.8, 2.9, paper)
        for point: (CGFloat, CGFloat) in [(8, 8), (8, 16), (12, 12), (16, 8), (16, 16)] {
            d.oval(point.0 - 1, point.1 - 1, 2, 2, hide, stroke: nil)
        }
    }

    static func bubble(_ d: inout Drawing) {
        d.path(cream) { p in
            p.move((3, 12)); p.curve((12, 20), (3, 17), (6, 20)); p.curve((21, 12), (18, 20), (21, 17))
            p.curve((12.5, 5.7), (21, 8), (17.3, 6)); p.line((6, 3.4)); p.line((7, 7.2))
            p.curve((3, 12), (4.5, 8.4), (3, 9.5)); p.closeSubpath()
        }
        for x: CGFloat in [7.7, 12, 16.3] {
            d.oval(x - 1, 11.4, 2, 2, hide, stroke: nil)
        }
    }

    static func robot(_ d: inout Drawing) {
        d.line([(12, 16.7), (12, 21)], ink, width: 1.7)
        d.oval(10.5, 19.3, 3, 3, red, width: 1.1)
        d.box(2.8, 9, 3.7, 5.4, 1, slate, width: 1.1)
        d.box(17.5, 9, 3.7, 5.4, 1, slate, width: 1.1)
        d.box(5.3, 4.2, 13.4, 13, 3, stone)
        d.box(7.2, 9.9, 9.6, 4.8, 1.25, sky, width: 1)
        for x: CGFloat in [8.8, 13.9] {
            d.oval(x, 11.4, 1.35, 1.7, ink, stroke: nil)
        }
        d.line([(9.5, 7.2), (14.5, 7.2)], ink, width: 1.1)
    }

    static func cart(_ d: inout Drawing) {
        d.poly([(6.5, 16.5), (21, 16.5), (18.8, 8.9), (8.6, 8.9)], sand)
        d.line([(3, 19), (5.5, 19), (9.4, 6.8), (18.5, 6.8)], ink, width: 1.55)
        d.line([(11.5, 15), (12.3, 10.5)], hide, width: 1.15)
        d.line([(16.9, 15), (16.25, 10.5)], hide, width: 1.15)
        d.oval(8.1, 3.2, 3.65, 3.65, slate, width: 1)
        d.oval(16.2, 3.2, 3.65, 3.65, slate, width: 1)
    }

    static func satchel(_ d: inout Drawing) {
        d.box(8.2, 15.8, 7.6, 4.4, 1.5, paper)
        d.box(3, 4, 18, 13.6, 2.15, hide)
        d.path(sand, width: 1.05) { p in
            p.move((3.5, 16.8)); p.line((20.5, 16.8)); p.line((20.5, 11.3))
            p.curve((3.5, 11.3), (15, 8.3), (9, 8.3)); p.closeSubpath()
        }
        d.box(10.1, 8.3, 3.8, 4.2, 0.8, gold, width: 1)
    }

    static func target(_ d: inout Drawing) {
        d.oval(3.1, 3.1, 16.3, 16.3, cream)
        d.oval(5.2, 5.2, 12.1, 12.1, red, width: 1.1)
        d.oval(8, 8, 6.5, 6.5, cream, width: 1.1)
        d.line([(11, 11), (19.8, 19.2)], ink, width: 1.6)
        d.poly([(16.7, 17), (17.6, 20.7), (20.9, 22), (20.5, 18.7)], leaf, width: 1.1)
    }

    static func flag(_ d: inout Drawing) {
        d.line([(5.4, 3), (5.4, 21.2)], ink, width: 2.1)
        d.path(cream) { p in
            p.move((6, 20)); p.curve((20.5, 18.7), (11, 23), (14.7, 16)); p.line((20.5, 9.5))
            p.curve((6, 10.7), (14.7, 6.8), (11, 13.7)); p.closeSubpath()
        }
        d.poly([(6.1, 15.3), (10.5, 16.3), (10.5, 20.6), (6.1, 19.7)], slate, stroke: nil)
        d.poly([(10.5, 12.1), (15.6, 10.3), (15.6, 14.3), (10.5, 16.3)], slate, stroke: nil)
        d.poly([(15.6, 14.3), (20, 14.2), (20, 18.3), (15.6, 18.3)], slate, stroke: nil)
    }

    static func graph(_ d: inout Drawing, growing: Bool) {
        d.box(3, 3, 18, 18, 2.5, cream)
        d.line([(6, 17.5), (6, 6), (17.5, 6)], stone, width: 1.1)
        if growing {
            d.line([(7, 8.2), (10.5, 12.8), (13.3, 11), (17.7, 16.9)], moss, width: 2)
            d.line([(14.6, 16.7), (18, 17.3), (17.7, 13.9)], moss, width: 1.5)
        } else {
            d.line([(7, 15.9), (10.5, 11.1), (13.3, 13), (17.7, 7.1)], red, width: 2)
            d.line([(14.6, 7.5), (18, 6.7), (17.7, 10.1)], red, width: 1.5)
        }
    }

    static func shield(_ d: inout Drawing) {
        d.path(lake) { p in
            p.move((4, 18)); p.curve((12, 21), (7, 18.2), (10, 19.7)); p.curve((20, 18), (14, 19.7), (17, 18.2))
            p.curve((17.4, 7.8), (20, 13), (19, 10)); p.curve((12, 3), (16, 5.7), (14, 4.5))
            p.curve((6.6, 7.8), (10, 4.5), (8, 5.7)); p.curve((4, 18), (5, 10), (4, 13)); p.closeSubpath()
        }
        d.line([(8.2, 12), (11, 9.4), (15.8, 15.1)], cream, width: 2.2)
    }

    static func balance(_ d: inout Drawing) {
        d.line([(12, 5), (12, 20)], ink, width: 1.7)
        d.line([(7.2, 4.5), (16.8, 4.5)], hide, width: 2)
        d.line([(4.8, 16.8), (19.2, 16.8)], ink, width: 1.55)
        for x: CGFloat in [6, 18] {
            d.line([(x - 3.5, 9.6), (x, 16.5), (x + 3.5, 9.6)], hide, width: 1.1)
            d.path(gold, width: 1.1) { p in
                p.move((x - 3.7, 9.6)); p.line((x + 3.7, 9.6))
                p.curve((x - 3.7, 9.6), (x + 2.7, 4.7), (x - 2.7, 4.7)); p.closeSubpath()
            }
        }
    }

    static func bell(_ d: inout Drawing) {
        d.oval(9.8, 3, 4.4, 4.4, honey, width: 1.2)
        d.oval(10.1, 17, 3.8, 3.8, gold, width: 1.1)
        d.path(gold) { p in
            p.move((4, 6.4)); p.curve((7, 13), (6, 8.2), (7, 10)); p.curve((12, 19), (7, 17), (9, 19))
            p.curve((17, 13), (15, 19), (17, 17)); p.curve((20, 6.4), (17, 10), (18, 8.2))
            p.curve((4, 6.4), (20, 4.7), (4, 4.7)); p.closeSubpath()
        }
        d.path(nil, stroke: cream, width: 1.3) { p in
            p.move((9, 12.7)); p.curve((11.4, 16.3), (9, 14.5), (10, 15.9))
        }
    }

    static func bricks(_ d: inout Drawing) {
        d.box(3, 5, 18, 13.9, 1.5, red)
        d.line([(3.5, 9.6), (20.5, 9.6)], paper, width: 1.15)
        d.line([(3.5, 14.3), (20.5, 14.3)], paper, width: 1.15)
        d.line([(12, 5.7), (12, 9.5)], paper, width: 1.15)
        d.line([(8, 9.7), (8, 14.2)], paper, width: 1.15)
        d.line([(16, 9.7), (16, 14.2)], paper, width: 1.15)
        d.line([(12, 14.5), (12, 18.2)], paper, width: 1.15)
    }

    static func hammer(_ d: inout Drawing) {
        d.poly([(4.2, 5.2), (7.1, 2.9), (16.5, 13.1), (13.5, 16.2)], hide)
        d.poly([(8.4, 15.9), (12.4, 19.7), (15.1, 19.4), (21.4, 13.8),
                (17.2, 9.9), (13.9, 13.7), (10.4, 13.3)], slate)
        d.line([(12.4, 18.4), (17.6, 14)], sky, width: 1.2)
    }
}

private extension GameIcons {
    static func star(_ d: inout Drawing, tint: CGColor) {
        let points = (0..<10).map { index -> (CGFloat, CGFloat) in
            let angle = CGFloat(index) * .pi / 5 + .pi / 2
            let radius: CGFloat = index.isMultiple(of: 2) ? 10 : 4.8
            return (12 + cos(angle) * radius, 11.8 + sin(angle) * radius)
        }
        d.poly(points, tint, width: 1.35)
        d.line([(8.5, 13.4), (11.2, 13.8), (12, 17.2)], cream, width: 1.4)
    }

    static func heart(_ d: inout Drawing) {
        d.path(red) { p in
            p.move((12, 4)); p.curve((4.3, 10.1), (10.1, 5.1), (6.2, 7.7)); p.curve((8.9, 19.2), (0, 15), (4.3, 20.2))
            p.curve((12, 16.8), (10.4, 18.8), (11.3, 17.9)); p.curve((15.1, 19.2), (12.7, 17.9), (13.6, 18.8))
            p.curve((19.7, 10.1), (19.7, 20.2), (24, 15)); p.curve((12, 4), (17.8, 7.7), (13.9, 5.1)); p.closeSubpath()
        }
        d.path(nil, stroke: rose, width: 1.6) { p in
            p.move((5.6, 14.1)); p.curve((8.5, 16.8), (5.6, 15.6), (6.7, 16.8))
        }
    }

    static func trophy(_ d: inout Drawing) {
        for x: CGFloat in [3, 14.5] {
            d.oval(x, 11, 6.5, 7.3, gold, width: 1.1)
            d.oval(x + 1.65, 12.6, 3.2, 4.05, cream, width: 0.9)
        }
        d.box(10.2, 4.8, 3.6, 7.5, 0.6, honey, width: 1.1)
        d.box(6.8, 3, 10.4, 3.6, 0.8, hide, width: 1.1)
        d.path(gold) { p in
            p.move((6.5, 20)); p.line((17.5, 20)); p.curve((12, 9.5), (18, 14), (15.9, 9.5))
            p.curve((6.5, 20), (8.1, 9.5), (6, 14)); p.closeSubpath()
        }
        d.line([(9.2, 17.4), (9.6, 14.4)], cream, width: 1.5)
    }

    static func medal(_ d: inout Drawing) {
        d.poly([(6, 20.8), (10.2, 20.8), (15, 10), (9.9, 10)], lake, width: 1.1)
        d.poly([(18, 20.8), (13.8, 20.8), (9, 10), (14.1, 10)], red, width: 1.1)
        d.oval(5.9, 2.4, 12.2, 12.2, honey, width: 1.25)
        d.oval(7.3, 3.8, 9.4, 9.4, gold, width: 0.85)
        d.poly([(12, 11.3), (13, 9.2), (15.3, 8.9), (13.6, 7.5), (14.1, 5.4),
                (12, 6.6), (9.9, 5.4), (10.4, 7.5), (8.7, 8.9), (11, 9.2)], cream, stroke: nil)
    }

    static func crown(_ d: inout Drawing) {
        d.poly([(3.2, 17.9), (7.8, 13.8), (12, 20.6), (16.2, 13.8), (20.8, 17.9),
                (18, 6.1), (6, 6.1)], gold)
        d.box(6, 4.5, 12, 3.4, 0.8, honey, width: 1.1)
        d.oval(10.6, 9.3, 2.8, 3.3, red, width: 0.9)
    }

    static func gift(_ d: inout Drawing) {
        d.oval(5, 15, 7, 5.1, rose, width: 1.1)
        d.oval(12, 15, 7, 5.1, rose, width: 1.1)
        d.box(4.2, 3.9, 15.6, 11.8, 1.5, gold)
        d.box(3, 13, 18, 4.1, 1.1, gold)
        d.box(10.4, 4.2, 3.2, 12.6, 0.6, red, width: 1)
    }

    static func party(_ d: inout Drawing) {
        d.poly([(4.1, 3.5), (7.1, 16), (16.2, 7.4)], gold)
        d.line([(5.8, 8.5), (12.4, 6.2)], honey, width: 1.6)
        d.line([(8.8, 13.1), (13, 10.9)], honey, width: 1.3)
        d.line([(13.1, 14.8), (16.1, 19.7)], red, width: 2)
        d.line([(16.2, 12.3), (20.9, 14.9)], moss, width: 2)
        d.oval(10.4, 18.4, 2.2, 2.2, lake, stroke: nil)
        d.oval(18.4, 17.8, 2.2, 2.2, red, stroke: nil)
    }

    static func bulb(_ d: inout Drawing) {
        d.path(gold) { p in
            p.move((8.6, 7.4)); p.curve((5.8, 13.8), (8.4, 10), (5.8, 11)); p.curve((12, 20.7), (5.8, 18.3), (8, 20.7))
            p.curve((18.2, 13.8), (16, 20.7), (18.2, 18.3)); p.curve((15.4, 7.4), (18.2, 11), (15.6, 10)); p.closeSubpath()
        }
        d.box(8.9, 3.5, 6.2, 4.5, 0.95, stone, width: 1.15)
        d.line([(9.2, 15.6), (12, 13.1), (14.8, 15.6)], honey, width: 1.25)
        d.line([(12, 13.1), (12, 8.2)], honey, width: 1.25)
        d.line([(3.9, 17.4), (2.7, 19)], honey, width: 1.45)
        d.line([(20.1, 17.4), (21.3, 19)], honey, width: 1.45)
    }

    static func fire(_ d: inout Drawing) {
        d.path(red) { p in
            p.move((4, 10.2)); p.curve((10.4, 20.7), (4, 14.3), (8.4, 16)); p.curve((14.7, 14.8), (12.1, 20), (14.3, 18))
            p.curve((17.1, 16.8), (15.6, 15), (16.7, 16)); p.curve((20.1, 8.5), (19.8, 14.3), (21.3, 11.5))
            p.curve((11.7, 3.4), (19.2, 5), (16, 2.7)); p.curve((4, 10.2), (6.5, 3.7), (3.8, 6.2)); p.closeSubpath()
        }
        d.path(gold, stroke: nil) { p in
            p.move((8, 8.9)); p.curve((12.2, 14.8), (8.2, 10.9), (10.5, 11.3)); p.curve((16.8, 8.5), (14, 13.7), (16.5, 11))
            p.curve((12.4, 4.5), (16.8, 5.8), (14.9, 4.5)); p.curve((8, 8.9), (10.3, 4.5), (8, 6.1)); p.closeSubpath()
        }
    }

    static func diamond(_ d: inout Drawing) {
        d.poly([(3, 14.2), (7, 19.4), (17, 19.4), (21, 14.2), (12, 3.9)], sky)
        d.poly([(3.5, 14.2), (8.4, 14.2), (12, 4.7)], lake, stroke: nil)
        d.poly([(20.5, 14.2), (15.6, 14.2), (12, 4.7)], lake, stroke: nil)
        d.line([(3.5, 14.2), (20.5, 14.2)], slate, width: 1)
        d.line([(10.5, 18.8), (8.4, 14.2), (12, 4.7), (15.6, 14.2), (13.4, 18.8)], slate, width: 1)
        d.line([(6.1, 15.8), (7.6, 17.7), (9.1, 17.7)], white, width: 1.1)
    }

    static func rocket(_ d: inout Drawing) {
        d.poly([(8.7, 9.9), (3.3, 8), (3.8, 13), (9.8, 16.1)], red, width: 1.15)
        d.poly([(14.2, 9.6), (16.5, 12.7), (17, 6.3), (12.4, 4)], red, width: 1.15)
        d.poly([(8.8, 9.1), (5.6, 8.4), (3.4, 3), (9.2, 5.1), (10.7, 8)], gold, width: 1.05)
        d.path(cream) { p in
            p.move((8.4, 10.2)); p.curve((20.6, 21), (10.7, 17.4), (15.8, 20)); p.curve((13.3, 7.2), (20, 14.5), (17.5, 10.1))
            p.curve((8.4, 10.2), (11.4, 7.5), (9.7, 8.5)); p.closeSubpath()
        }
        d.oval(13.6, 13.3, 4.25, 4.25, sky, width: 1)
    }

    static func skull(_ d: inout Drawing) {
        d.path(cream) { p in
            p.move((4, 11.8)); p.curve((12, 20.2), (3.9, 17.2), (7.1, 20.2)); p.curve((20, 11.8), (16.9, 20.2), (20.1, 17.2))
            p.curve((17.3, 8), (20.1, 9.6), (18.9, 8.7)); p.line((17, 4.4)); p.line((7, 4.4))
            p.line((6.7, 8)); p.curve((4, 11.8), (5.1, 8.7), (3.9, 9.6)); p.closeSubpath()
        }
        d.oval(6.6, 10.3, 4.1, 4.6, ink, stroke: nil)
        d.oval(13.3, 10.3, 4.1, 4.6, ink, stroke: nil)
        d.poly([(11, 8.8), (12, 10.4), (13, 8.8)], hide, stroke: nil)
        d.line([(10, 4.8), (10, 6.5)], hide, width: 1)
        d.line([(14, 4.8), (14, 6.5)], hide, width: 1)
    }

    static func medicine(_ d: inout Drawing) {
        d.box(8.8, 17, 6.4, 3.7, 0.65, slate, width: 1.15)
        d.path(paper) { p in
            p.move((6.3, 3.8)); p.line((6.3, 14)); p.curve((9.4, 17), (6.3, 15.2), (8, 16.7))
            p.line((14.6, 17)); p.curve((17.7, 14), (16, 16.7), (17.7, 15.2)); p.line((17.7, 3.8))
            p.line((6.3, 3.8)); p.closeSubpath()
        }
        d.box(7.5, 6, 9, 7.6, 0.8, cream, stroke: nil)
        d.line([(9.6, 9.8), (14.4, 9.8)], red, width: 1.8)
        d.line([(12, 7.4), (12, 12.2)], red, width: 1.8)
    }

    static func syringe(_ d: inout Drawing) {
        d.line([(4, 4), (8.2, 8.2)], slate, width: 1.4)
        d.poly([(7, 8.1), (15.9, 17), (19.3, 13.6), (10.4, 4.7)], sky, width: 1.15)
        d.line([(15.9, 17), (20.1, 21.2)], slate, width: 1.7)
        d.line([(18.4, 22.1), (21.1, 19.4)], ink, width: 1.55)
        d.line([(13.8, 15), (17.3, 11.5)], ink, width: 1.35)
        d.line([(11.4, 12.7), (12.7, 11.4)], lake, width: 1)
    }

    static func vial(_ d: inout Drawing) {
        d.poly([(4.8, 4.5), (3.5, 7.2), (15.6, 20.4), (20.6, 15.8), (8.9, 3.9)], sky)
        d.poly([(5, 7.3), (9.8, 12.5), (14.2, 8.3), (8.4, 4.8), (5.9, 4.9)], leaf, stroke: nil)
        d.line([(14.4, 21.3), (21.7, 14.6)], ink, width: 2)
        d.line([(8.5, 10.6), (10.1, 9)], cream, width: 1)
    }

    static func germ(_ d: inout Drawing) {
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4
            let radius: CGFloat = i.isMultiple(of: 2) ? 8.8 : 7.9
            let x = cos(angle), y = sin(angle)
            d.line([(12 + x * 4, 12 + y * 4), (12 + x * radius, 12 + y * radius)], ink, width: 1.65)
            d.oval(10.7 + x * radius, 10.7 + y * radius, 2.6, 2.6, leaf, width: 0.85)
        }
        d.oval(5.7, 5.7, 12.6, 12.6, moss)
        d.oval(9, 11.5, 2.7, 2.7, leaf, stroke: nil)
        d.oval(13.2, 8.6, 2, 2, leaf, stroke: nil)
    }

    static func sun(_ d: inout Drawing) {
        for i in 0..<8 {
            let a = CGFloat(i) * .pi / 4
            let x = cos(a), y = sin(a)
            d.line([(12 + 8.1 * x, 12 + 8.1 * y), (12 + 10.6 * x, 12 + 10.6 * y)], honey, width: 1.6)
        }
        d.oval(6.1, 6.1, 11.8, 11.8, gold, stroke: honey, width: 1.5)
        d.oval(8.4, 12.4, 3.3, 3.3, cream, stroke: nil)
    }

    static func moon(_ d: inout Drawing) {
        d.path(lavender) { p in
            p.move((15.1, 20.2)); p.curve((20.2, 7.1), (9.7, 14.2), (13.1, 10)); p.curve((4.2, 8.3), (14.1, 1), (7.2, 2.7))
            p.curve((15.1, 20.2), (0.9, 15), (7, 21.5)); p.closeSubpath()
        }
        d.line([(19.1, 16.8), (19.1, 21.2)], gold, width: 1.45)
        d.line([(16.9, 19), (21.3, 19)], gold, width: 1.45)
    }

    static func snowflake(_ d: inout Drawing) {
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3
            let x = cos(a), y = sin(a)
            let tip = (12 + 9 * x, 12 + 9 * y)
            d.line([(12, 12), tip], slate, width: 2.8)
            d.line([(12, 12), tip], sky, width: 1.35)
            d.line([(12 + 5.7 * x - 2.3 * y, 12 + 5.7 * y + 2.3 * x), (12 + 7.8 * x, 12 + 7.8 * y),
                    (12 + 5.7 * x + 2.3 * y, 12 + 5.7 * y - 2.3 * x)], slate, width: 1.45)
        }
    }

    static func snowman(_ d: inout Drawing) {
        d.oval(5, 2.8, 14, 12.8, white)
        d.oval(7.2, 10.2, 9.6, 9.6, white)
        d.box(6.1, 17.2, 11.8, 2.15, 0.7, slate, width: 1.05)
        d.box(9.1, 19, 5.8, 3.3, 0.6, slate, width: 1.05)
        d.line([(8.4, 10.9), (15.9, 10.4)], red, width: 2.25)
        d.oval(10, 14.7, 1.4, 1.4, ink, stroke: nil)
        d.poly([(12.1, 14.3), (17.1, 13.6), (12.1, 12.9)], honey, width: 0.65)
    }

    enum Weather { case snow, rain, sun }

    static func cloud(_ d: inout Drawing, weather: Weather) {
        if weather == .sun {
            d.oval(3, 12, 11, 9.5, gold, stroke: honey, width: 1.15)
        }
        d.path(weather == .rain ? stone : white) { p in
            p.move((5, 9.4)); p.curve((6.7, 16.7), (1.7, 10), (2, 16))
            p.curve((15.5, 17.4), (8.6, 22.2), (13.9, 22)); p.curve((20.5, 15.1), (17.8, 18.3), (19.5, 17))
            p.curve((17.6, 9.4), (23, 12), (21.2, 9.3)); p.line((5, 9.4)); p.closeSubpath()
        }
        for x: CGFloat in [7.5, 12.2, 16.9] {
            if weather == .snow { d.oval(x - 1.3, 4.1, 2.6, 2.6, sky, stroke: slate, width: 0.7) }
            if weather == .rain { d.line([(x, 6.7), (x - 1.4, 3.8)], lake, width: 1.65) }
        }
    }

    static func wind(_ d: inout Drawing) {
        let rows: [(CGFloat, CGFloat, CGFloat)] = [(3, 17.1, 13), (3, 12.1, 17.5), (6, 7.1, 15)]
        for (x, y, end) in rows {
            d.path(nil, stroke: lake, width: 1.9) { p in
                p.move((x, y)); p.line((end, y)); p.curve((end + 1, y + 4.7), (end + 3.6, y), (end + 3.8, y + 3.9))
            }
        }
    }

    static func water(_ d: inout Drawing) {
        d.path(sky) { p in
            p.move((12, 21)); p.curve((19.8, 8.3), (15.5, 15.3), (20, 12.2)); p.curve((12, 3.8), (19.5, 5.7), (16.7, 3.8))
            p.curve((4.2, 8.3), (7.3, 3.8), (4.5, 5.7)); p.curve((12, 21), (4, 12.2), (8.5, 15.3)); p.closeSubpath()
        }
        d.path(nil, stroke: white, width: 1.6) { p in
            p.move((7.5, 9)); p.curve((9.2, 12.6), (7.2, 10.2), (8.2, 11.7))
        }
    }

    static func globe(_ d: inout Drawing) {
        d.oval(3.2, 3.2, 17.6, 17.6, sky)
        d.poly([(4.3, 13.8), (7, 18.1), (10.7, 19.7), (11, 17), (13.7, 15.9),
                (12.3, 13.5), (7.1, 12.2)], moss, width: 0.7)
        d.poly([(11.1, 10.4), (15.4, 10.9), (16.9, 8.4), (14.1, 5.5), (11.4, 4.6), (12.2, 7.2)], moss, width: 0.7)
        d.path(nil, stroke: white, width: 1.1) { p in
            p.move((15.6, 18.5)); p.curve((18.4, 14.8), (16.8, 17.7), (17.8, 16.6))
        }
    }

    static func butterfly(_ d: inout Drawing) {
        d.oval(3, 11.4, 9, 7.7, sky, width: 1.15)
        d.oval(12, 11.4, 9, 7.7, sky, width: 1.15)
        d.oval(5, 5.7, 7.3, 7.3, lavender, width: 1.15)
        d.oval(11.7, 5.7, 7.3, 7.3, lavender, width: 1.15)
        d.box(10.8, 6.2, 2.4, 10.8, 1.05, ink, stroke: nil)
        d.line([(9.1, 20.2), (12, 16.5), (14.9, 20.2)], ink, width: 1.1)
    }

    static func face(_ d: inout Drawing, calm: Bool) {
        d.oval(3.2, 3.2, 17.6, 17.6, calm ? gold : sand)
        d.oval(7.6, 12, 2.2, 2.2, ink, stroke: nil)
        d.oval(14.2, 12, 2.2, 2.2, ink, stroke: nil)
        if calm {
            d.path(nil, width: 1.45) { p in
                p.move((8.5, 9.4)); p.curve((15.5, 9.4), (10.2, 6), (13.8, 6))
            }
        } else {
            d.oval(9, 6.2, 6, 3.8, cream, width: 1.1)
            d.line([(7.2, 16.4), (10, 17)], hide, width: 1.05)
            d.line([(14, 17), (16.8, 16.4)], hide, width: 1.05)
        }
    }

    static func hand(_ d: inout Drawing) {
        d.path(sand) { p in
            p.move((7.5, 4)); p.curve((4.2, 11.1), (6.4, 6.5), (4.5, 8.8))
            p.curve((6.8, 12.4), (3.8, 13.1), (5.6, 14)); p.line((8.7, 10.9)); p.line((8.6, 18.7))
            p.curve((11.7, 18.7), (8.7, 21.7), (11.8, 21.7)); p.line((11.7, 14.9))
            p.curve((14.5, 15.6), (12.3, 17.4), (14.2, 17.4)); p.curve((17.2, 14.3), (15.5, 16.8), (17.2, 15.7))
            p.curve((19.7, 12.1), (18.8, 15.6), (20.1, 13.8)); p.curve((16.5, 4), (19.5, 8), (18.5, 6.6))
            p.closeSubpath()
        }
        d.line([(9.4, 7), (14.7, 7)], hide, width: 1)
    }

    static func person(_ d: inout Drawing) {
        d.path(lake) { p in
            p.move((4.5, 4.6)); p.curve((12, 12), (4.5, 9), (7, 12)); p.curve((19.5, 4.6), (17, 12), (19.5, 9))
            p.curve((4.5, 4.6), (15.4, 2.7), (8.6, 2.7)); p.closeSubpath()
        }
        d.oval(7.3, 11.3, 9.4, 9.4, sand)
        d.path(hide, width: 1) { p in
            p.move((7.4, 16.1)); p.curve((16.6, 16.1), (6.5, 22.5), (17.4, 22.5))
            p.curve((7.4, 16.1), (14.7, 16.1), (11, 18.2)); p.closeSubpath()
        }
        d.oval(9.3, 14.3, 1.1, 1.1, ink, stroke: nil)
        d.oval(13.6, 14.3, 1.1, 1.1, ink, stroke: nil)
    }

    static func garment(_ d: inout Drawing) {
        d.poly([(8, 20), (16, 20), (21, 15), (22, 8), (18.5, 7), (17.2, 11),
                (17.2, 4.3), (6.8, 4.3), (6.8, 11), (5.5, 7), (2, 8), (3, 15)], lake)
        d.line([(12, 16.8), (12, 5)], ink, width: 1.1)
        d.poly([(8.4, 19.5), (12, 16), (15.6, 19.5), (14.4, 16), (9.6, 16)], sky, width: 0.9)
    }

    static func bowl(_ d: inout Drawing) {
        d.path(sky) { p in
            p.move((3.5, 13.5)); p.line((20.5, 13.5)); p.curve((16.2, 5.5), (19.8, 9.4), (18.1, 6.9))
            p.line((7.8, 5.5)); p.curve((3.5, 13.5), (5.9, 6.9), (4.2, 9.4)); p.closeSubpath()
        }
        d.oval(3.5, 11.2, 17, 4.5, paper)
        for x: CGFloat in [8.5, 14] {
            d.path(nil, stroke: hide, width: 1.15) { p in
                p.move((x, 17.5)); p.curve((x + 0.7, 21), (x - 1.2, 18.5), (x + 1, 19.5))
            }
        }
    }

    static func food(_ d: inout Drawing) {
        d.poly([(3.5, 13), (18.9, 19.5), (21, 14.2), (6, 8.2)], cream)
        d.poly([(6, 8.2), (21, 14.2), (19.8, 7.7), (5.1, 3.8), (3.5, 13)], gold)
        for point: (CGFloat, CGFloat) in [(7, 8), (12.5, 8.5), (16.7, 10.5)] {
            d.oval(point.0, point.1, 2.4, 2.3, honey, stroke: nil)
        }
    }

    static func cake(_ d: inout Drawing) {
        d.box(3.3, 4.2, 17.4, 10, 1.9, sand)
        d.path(rose, width: 1.05) { p in
            p.move((3.8, 10.5)); p.line((3.8, 12.8)); p.line((20.2, 12.8)); p.line((20.2, 10.5))
            p.curve((16, 9.2), (18.5, 8.6), (17.2, 8.6)); p.curve((11.8, 9.2), (14.7, 10), (13.5, 10))
            p.curve((3.8, 10.5), (9.4, 7.2), (6.5, 10.2)); p.closeSubpath()
        }
        d.box(10.7, 13.2, 2.6, 4.1, 0.45, sky, width: 0.85)
        d.oval(10.7, 18.2, 2.6, 3.3, gold, stroke: honey, width: 0.85)
    }

    static func island(_ d: inout Drawing) {
        d.oval(2.7, 3.4, 18.6, 6, lake, width: 1.15)
        d.oval(5.2, 4.9, 13.6, 3.8, gold, stroke: nil)
        d.path(nil, stroke: hide, width: 2.2) { p in
            p.move((11, 6.5)); p.curve((13, 16.9), (11, 10), (12.4, 14.6))
        }
        d.path(moss, width: 1.1) { p in
            p.move((13, 16)); p.curve((6, 18), (10, 16.5), (7.8, 17)); p.curve((13, 18.2), (7.6, 20), (11.6, 20.7))
            p.curve((19.9, 19.9), (15.8, 21), (18.2, 21.3)); p.curve((14.7, 17), (19.1, 18.2), (17.8, 17.4))
            p.curve((20.2, 14), (17.6, 17), (19.8, 15.8)); p.curve((13, 16), (17.6, 13.5), (15.2, 15)); p.closeSubpath()
        }
    }

    static func tent(_ d: inout Drawing) {
        d.poly([(3, 5), (11.4, 20.2), (13.5, 20.4), (21, 5)], red)
        d.poly([(7, 5), (12, 16.7), (17, 5)], cream, width: 1.1)
        d.line([(12, 16.7), (12, 5)], hide, width: 1.35)
        d.line([(3, 5), (21, 5)], ink, width: 1.55)
    }

    static func truck(_ d: inout Drawing) {
        d.box(2.6, 7, 12.5, 9.1, 1.4, moss)
        d.poly([(14.7, 7), (14.7, 17), (18.6, 17), (21.5, 12), (21.5, 7)], red)
        d.poly([(15.9, 12.4), (15.9, 15.8), (17.6, 15.8), (19.8, 12.4)], sky, stroke: nil)
        d.oval(5, 4, 5.7, 5.7, slate, width: 1.15)
        d.oval(15.7, 4, 5.7, 5.7, slate, width: 1.15)
        d.oval(6.7, 5.7, 2.3, 2.3, stone, stroke: nil)
        d.oval(17.4, 5.7, 2.3, 2.3, stone, stroke: nil)
    }

    static func boat(_ d: inout Drawing) {
        d.poly([(4.1, 10.2), (20.9, 10.2), (18, 4.9), (7.1, 4.9)], lake)
        d.line([(10, 19.6), (10, 10.5)], ink, width: 1.4)
        d.poly([(10.4, 19.2), (18.6, 12.5), (10.4, 12.5)], cream, width: 1.05)
        d.line([(4, 3.3), (20, 3.3)], sky, width: 1.1)
    }

    static func plane(_ d: inout Drawing) {
        d.poly([(3, 10), (10, 13), (9, 20), (12.5, 20), (15, 14.5), (20, 15.8), (22, 14), (16, 10.5),
                (16, 6), (13, 5.1), (12, 9.4), (7, 8), (5, 5.7), (3, 5.5)], sky)
        d.line([(16, 13.4), (19.4, 14.5)], cream, width: 1.1)
    }

    static func wheel(_ d: inout Drawing) {
        d.line([(7, 3.5), (12, 13), (17, 3.5)], ink, width: 1.45)
        d.oval(4.3, 5.8, 15.4, 15.4, paper, width: 1.2)
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3
            let x = 12 + 7.7 * cos(a), y = 13.5 + 7.7 * sin(a)
            d.line([(12, 13.5), (x, y)], hide, width: 1)
            d.box(x - 1.8, y - 1.5, 3.6, 3, 0.8, i.isMultiple(of: 2) ? red : moss, width: 0.85)
        }
        d.oval(10.2, 11.7, 3.6, 3.6, lake, width: 1)
        d.line([(5, 3.5), (19, 3.5)], ink, width: 1.35)
    }
}
