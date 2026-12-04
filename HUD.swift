// 放羊 · 牧场顶部几块信息面板的尺寸和排版工具
// 英文、法文比中文长：面板会加宽一些；所有文字先量宽度再画，放不下先缩小字号，再截断成「…」
// 图标和文字用同一套宽度度量，确保换用牧场图标后仍然对齐。
import Cocoa

enum HUD {
    static let wide = Lang.current != .zh

    /// 右上角金币面板：最窄 coinMinW，数字变长时跟着加宽（每帧量一次，最宽 coinMaxW）
    static let coinMinW: CGFloat = 132
    static let coinMaxW: CGFloat = 210
    static var coinW: CGFloat = coinMinW
    /// 金币左边的羊价面板
    static let tickerW: CGFloat = wide ? 150 : 132
    /// 金币下面的现金流面板：同样按内容加宽
    static let finMinW: CGFloat = wide ? 200 : 150
    static let finMaxW: CGFloat = 260
    static var finW: CGFloat = finMinW
    static let finH: CGFloat = 54

    /// 左上角等级面板里文字区的宽度
    static func statusPW(_ W: CGFloat) -> CGFloat { W < 420 ? 118 : (wide && W >= 640 ? 214 : 170) }
    /// 等级面板下面的主线卷轴
    static func trackerW(_ W: CGFloat) -> CGFloat { W < 420 ? 164 : (wide && W >= 640 ? 260 : 226) }
    static let trackerH: CGFloat = 52
    /// 牧场太窄时不显示羊价面板
    static func showTicker(_ W: CGFloat) -> Bool { W >= (wide ? 700 : 640) }
}

/// 把一行字放进 maxW：先缩小字号（最多缩到 minScale），还放不下就截断。返回 (字符串, 字体, 宽度)
func hudFit(_ s: String, _ maxW: CGFloat, size: CGFloat = 12, minScale: CGFloat = 0.8,
            font: (CGFloat) -> NSFont) -> (String, NSFont, CGFloat) {
    var sz = size
    let lowest = size * minScale
    while true {
        let f = font(sz)
        let w = GameIcons.textSize(s, with: [.font: f]).width
        if w <= maxW { return (s, f, w) }
        if sz - 0.5 < lowest {
            let t = fitLine(s, f, maxW)
            return (t, f, GameIcons.textSize(t, with: [.font: f]).width)
        }
        sz -= 0.5
    }
}

/// 画一行字：x 是左边（right = true 时是右边），y 和 NSString.draw(at:) 一样是字的底边。返回画出来的宽度
@discardableResult
func hudText(_ s: String, x: CGFloat, y: CGFloat, maxW: CGFloat, size: CGFloat, color: NSColor, right: Bool = false,
             minScale: CGFloat = 0.8, font: (CGFloat) -> NSFont) -> CGFloat {
    guard maxW > 6, !s.isEmpty else { return 0 }
    let (t, f, w) = hudFit(s, maxW, size: size, minScale: minScale, font: font)
    // 字号缩小了就往上挪一点，保持和原来同一条中线
    let full = font(size)
    let dy = ((full.ascender - full.descender) - (f.ascender - f.descender)) / 2
    GameIcons.drawText(t, at: NSPoint(x: right ? x - w : x, y: y + dy), with: [.font: f, .foregroundColor: color])
    return w
}

/// 量一行字按原字号要多宽（给面板算宽度用）
func hudWidth(_ s: String, _ f: NSFont) -> CGFloat { ceil(GameIcons.textSize(s, with: [.font: f]).width) }

/// 用 draw(at:) 画在 y 处的一行字，它的视觉中线（给旁边的图标对齐用）
func hudMid(_ y: CGFloat, _ f: NSFont) -> CGFloat { y - f.descender + f.capHeight / 2 }

/// "🚀 快车道 " → ("🚀", "快车道")；开头不是图标就返回 ("", 原文)
func splitIcon(_ s: String) -> (String, String) {
    let t = s.trimmingCharacters(in: .whitespaces)
    guard let u = t.unicodeScalars.first, u.properties.isEmojiPresentation || u.value >= 0x2190,
          let sp = t.firstIndex(of: " ") else { return ("", t) }
    return (String(t[..<sp]), String(t[t.index(after: sp)...]).trimmingCharacters(in: .whitespaces))
}
