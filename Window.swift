// 放羊 · 牧场是一个普通窗口
// • 和别的窗口一样排在中间：点它就到最前面，被别的窗口盖住也没关系（不再钉在桌面最底层）
// • 能拖动：按住草地空白处拖，或者拖顶部的 ⠿ 把手；🙈 隐藏按钮保留
// • 第一次打开游戏：先在屏幕上拖动鼠标，圈一块地方当牧场
import Cocoa

/// 牧场窗口：无边框，但能成为当前窗口（点它会把游戏切到前台）
final class PastureWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

extension Game {
    /// 点的地方有没有能互动的东西（狼、小动物、掉落的金币、羊）：有的话这一下是点击，不是拖窗口
    func hitsSomething(_ p: CGPoint) -> Bool {
        let x = Double(p.x), y = Double(p.y)
        if wolfActive && hypot(x - wolfX, y - wolfY) < 38 { return true }
        if critters.contains(where: { hit($0, x, y) }) { return true }
        if drops.contains(where: { hypot($0.x - x, $0.y - y) < 17 }) { return true }
        return sheepAt(x, y) != nil
    }

    /// 老玩家第一次用到「普通窗口」版本：说一声，顺便问要不要重新圈地
    func windowModeCard() -> Choice {
        Choice(icon: "🪟", title: lzk("牧场变成普通窗口了"),
               body: lz("牧场不再钉在桌面最底层，而是一个普通窗口：点它就到最前面，被别的窗口盖住也没关系。")
                   + "\n" + lz("按住草地空白处，或者拖顶部的 ⠿ 把手，就能把它挪到任何地方；点 🙈 可以先藏起来。"),
               options: [
                opt(lzk("✋ 好的，就这样"), lz("现在的大小和位置不变"), lz("🪟 牧场随你拖"), ""),
                opt(lzk("🖱 重新圈一块地"), lz("在屏幕上拖出新的大小和位置"), lz("🖱 拖动鼠标圈出新牧场"), "") { [weak self] in
                    self?.onSettingAction?("select", 0)
                },
               ])
    }
}

// MARK: - 牧场：⠿ 拖动把手
extension PastureView {
    var gripRect: NSRect { NSRect(x: bounds.midX - 34, y: bounds.maxY - 12, width: 68, height: 12) }

    func drawGrip(_ g: Game) {
        let r = gripRect
        let hover = dragMoved || (g.hoverPoint.map { r.insetBy(dx: -6, dy: -4).contains($0) } ?? false)
        let cap = NSRect(x: r.minX, y: r.minY + 2, width: r.width, height: 8)
        let p = NSBezierPath(roundedRect: cap, xRadius: 4, yRadius: 4)
        NSColor(white: 0, alpha: hover ? 0.45 : 0.22).setFill()
        p.fill()
        NSColor(white: 1, alpha: hover ? 0.95 : 0.6).setFill()
        for i in 0..<6 {
            let x = cap.minX + 14 + CGFloat(i) * 8
            for dy: CGFloat in [2, 5] {
                NSBezierPath(ovalIn: NSRect(x: x, y: cap.minY + dy - 0.5, width: 2.2, height: 2.2)).fill()
            }
        }
    }

    func gripHoverTip(_ g: Game, _ hp: NSPoint) -> Bool {
        guard gripRect.insetBy(dx: -6, dy: -4).contains(hp) else { return false }
        pill(lz("✋ 按住拖动牧场 · 草地空白处也能拖"), fontSize: 10.5, anchor: NSPoint(x: gripRect.midX, y: gripRect.minY - 22), centered: true)
        return true
    }

    /// 开始可能的拖动（mouseDown 时调用）；click 为松手时没拖动要补做的点击
    func beginDrag(_ click: CGPoint?) {
        guard let w = window else { return }
        dragStart = NSEvent.mouseLocation
        dragOrigin = w.frame.origin
        dragMoved = false
        dragClick = click
    }

    /// 返回 true 表示这次拖动由我们处理了
    func continueDrag() -> Bool {
        guard let s = dragStart, let w = window else { return false }
        let cur = NSEvent.mouseLocation
        let dx = cur.x - s.x, dy = cur.y - s.y
        if !dragMoved {
            guard hypot(dx, dy) >= 4 else { return true }
            dragMoved = true
            game?.hoverPoint = nil
            NSCursor.closedHand.push()
        }
        w.setFrameOrigin(NSPoint(x: dragOrigin.x + dx, y: dragOrigin.y + dy))
        return true
    }

    func endDrag() {
        guard dragStart != nil else { return }
        let moved = dragMoved
        let click = dragClick
        dragStart = nil
        dragMoved = false
        dragClick = nil
        guard let g = game else { return }
        if moved {
            NSCursor.pop()
            guard let w = window else { return }
            // 别拖到屏幕外面：至少留 80 × 40 在某块屏幕里
            var f = w.frame
            let screens = NSScreen.screens.map { $0.visibleFrame }
            if !screens.contains(where: { $0.intersection(f).width >= 80 && $0.intersection(f).height >= 40 }),
               let s = (w.screen ?? NSScreen.main)?.visibleFrame {
                f.origin.x = min(max(f.origin.x, s.minX - f.width + 80), s.maxX - 80)
                f.origin.y = min(max(f.origin.y, s.minY), s.maxY - 40)
                w.setFrame(f, display: true, animate: true)
            }
            g.s.pasture = [Double(f.origin.x), Double(f.origin.y), Double(f.width), Double(f.height)]
            g.save()
        } else if let p = click, !g.aiControl {
            g.click(p)
        }
    }
}

// MARK: - 第一次打开：引导圈地
extension SelectionView {
    func startWelcomeTimer() {
        guard welcome, showCard, demoTimer == nil else { return }
        demoTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.start == nil { self.needsDisplay = true }
        }
    }

    func stopWelcomeTimer() {
        demoTimer?.invalidate()
        demoTimer = nil
    }

    /// 欢迎卡片：说明怎么圈地 + 一段小动画演示
    func drawWelcome() {
        let t = CGFloat(Date().timeIntervalSince(bornAt))
        // 默认位置的虚线框
        if let s = suggest {
            let p = NSBezierPath(rect: s.insetBy(dx: 1, dy: 1))
            p.setLineDash([10, 7], count: 2, phase: t * 20)
            p.lineWidth = 2
            NSColor(white: 1, alpha: 0.55).setStroke()
            p.stroke()
            let a: [NSAttributedString.Key: Any] = [.font: gameFont(13, .bold), .foregroundColor: NSColor(white: 1, alpha: 0.8)]
            (lz("默认位置（按回车直接用）") as NSString).draw(at: NSPoint(x: s.minX + 10, y: s.maxY + 6), withAttributes: a)
        }
        let cw: CGFloat = min(620, bounds.width - 60), ch: CGFloat = 400
        let card = NSRect(x: bounds.midX - cw / 2, y: bounds.midY - ch / 2 + 40, width: cw, height: ch)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowBlurRadius = 24
        sh.shadowOffset = NSSize(width: 0, height: -8)
        sh.shadowColor = NSColor(white: 0, alpha: 0.5)
        sh.set()
        parchment(card, radius: 20)
        NSGraphicsContext.restoreGraphicsState()
        let brown = rgb(0.35, 0.2, 0.05), soft = rgb(0.45, 0.32, 0.18)
        let x = card.minX + 30, w = card.width - 60
        var y = card.maxY - 54
        hudText(lz("🐑 欢迎来到《放羊》"), x: x, y: y, maxW: w, size: 28, color: brown) { handFont($0) }
        y -= 34
        hudText(lz("第一步：给你的羊群圈一块草原"), x: x, y: y, maxW: w, size: 16, color: brown) { gameFont($0, .heavy) }

        // 演示：在一块小屏幕上，鼠标拖出一个绿色的框
        let demo = NSRect(x: x, y: card.minY + 92, width: 200, height: 125)
        let dp = NSBezierPath(roundedRect: demo, xRadius: 10, yRadius: 10)
        rgb(0.25, 0.32, 0.45).setFill()
        dp.fill()
        inkStroke(dp, inkBrown, 2)
        let cycle: CGFloat = 2.6
        let k = min(1, max(0, (t.truncatingRemainder(dividingBy: cycle) - 0.3) / 1.6))
        let a = NSPoint(x: demo.minX + 22, y: demo.maxY - 34)
        let b = NSPoint(x: demo.maxX - 18, y: demo.minY + 18)
        let cur = NSPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
        let sel = NSRect(x: a.x, y: min(a.y, cur.y), width: cur.x - a.x, height: abs(a.y - cur.y))
        if k > 0 {
            NSColor(calibratedRed: 0.45, green: 0.8, blue: 0.35, alpha: 0.35).setFill()
            sel.fill()
            NSColor.systemGreen.setStroke()
            let sp = NSBezierPath(rect: sel)
            sp.lineWidth = 2
            sp.stroke()
        }
        if k >= 1 { drawEmoji("🐑", at: NSPoint(x: sel.midX, y: sel.midY), size: 22, flip: false) }
        drawEmoji("👆", at: NSPoint(x: cur.x + 6, y: cur.y - 10), size: 20, flip: false)

        // 说明文字
        let tx = demo.maxX + 22, tw = card.maxX - 30 - tx
        let lines: [(String, NSColor, CGFloat, NSFont.Weight)] = [
            (lz("① 按住鼠标"), brown, 14, .heavy),
            (lz("② 在屏幕上拖出一个长方形"), brown, 14, .heavy),
            (lz("③ 松开，那里就是你的牧场"), brown, 14, .heavy),
            (lz("建议宽一点、矮一点（至少 300 × 170）"), soft, 12, .semibold),
            (lz("以后随时可以拖动它、点 🙈 藏起来，"), soft, 12, .semibold),
            (lz("或在 ⚙️ 设置里重新圈地"), soft, 12, .semibold),
        ]
        var ly = demo.maxY - 18
        for (s, c, size, wt) in lines {
            hudText(s, x: tx, y: ly, maxW: tw, size: size, color: c) { gameFont($0, wt) }
            ly -= size + 9
        }
        // 底部提示
        let foot = lz("⏎ 回车：用默认位置（屏幕底部）   ·   现在就在屏幕任意地方开始拖")
        let pulse = 0.65 + 0.35 * sin(t * 3)
        hudText(foot, x: x, y: card.minY + 34, maxW: w, size: 12.5, color: rgb(0.65, 0.3, 0.05).withAlphaComponent(pulse)) { gameFont($0, .heavy) }
    }
}
