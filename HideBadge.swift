// 放羊 · 牧场藏起来时，屏幕右上角的小羊图标
// • 点一下：牧场回来；按住可以拖到别的地方（位置会记住）；右键：看现在出了什么事、赶狼、显示牧场
// • 狼来了、大劫要来、天灾预警、羊在挨饿、年终钱不够、快车道告急：图标上闪红色感叹号
// • 有抉择卡在等你：右下角一个紫色小点（不闪）；AI 经理人在经营：左下角 🤖，不闪（交给它处理）
// • 开始闪的时候响一声（每种危险只响一次）；狼一直没赶走，每 30 秒再提醒一声
import Cocoa

/// 应用图标：藏起来时的小图标、牧场左上角的头像都用它
enum AppArt {
    static let icon: NSImage? = {
        if let u = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"), let im = NSImage(contentsOf: u) { return im }
        if let im = NSImage(named: "AppIcon") { return im }
        let im = NSApp.applicationIconImage
        return (im?.size.width ?? 0) > 0 ? im : nil
    }()
    /// 图标里圆角方块占整张图的比例（macOS 标准：824 / 1024），圆角半径的比例
    static let body: CGFloat = 0.805
    static let corner: CGFloat = 0.182
    static var avatars: [Int: NSImage] = [:]

    /// 图标里像素最多的那一张（1024 × 1024）
    static let bestCG: CGImage? = {
        guard let im = icon else { return nil }
        var best: CGImage?
        for rep in im.representations {
            if let b = rep as? NSBitmapImageRep, let cg = b.cgImage, cg.width > (best?.width ?? 0) { best = cg }
        }
        if best == nil {
            var r = NSRect(x: 0, y: 0, width: 1024, height: 1024)
            best = im.cgImage(forProposedRect: &r, context: nil, hints: nil)
        }
        return best
    }()

    /// 圆形头像：取图标中间的画（羊和草原），裁成圆
    static func avatar(_ d: CGFloat) -> NSImage? {
        guard let im = icon else { return nil }
        let key = Int((d * 2).rounded())
        if let a = avatars[key] { return a }
        let a = rasterize(NSSize(width: d, height: d)) {
            let r = NSRect(x: 0, y: 0, width: d, height: d)
            NSBezierPath(ovalIn: r).addClip()
            if let cg = bestCG, let ctx = NSGraphicsContext.current?.cgContext {
                // 从 1024 的大图里裁出中间 70%（羊和草原），高质量缩小
                let W = CGFloat(cg.width), H = CGFloat(cg.height)
                let crop = CGRect(x: W * 0.15, y: H * 0.15, width: W * 0.7, height: H * 0.7).integral
                if let part = cg.cropping(to: crop) {
                    ctx.interpolationQuality = .high
                    ctx.draw(part, in: r)
                }
            } else {
                let w = im.size.width, h = im.size.height
                im.draw(in: r, from: NSRect(x: w * 0.15, y: h * 0.15, width: w * 0.7, height: h * 0.7), operation: .sourceOver, fraction: 1)
            }
            return true
        }
        avatars[key] = a
        return a
    }

    /// 画整个应用图标，让圆角方块正好落在 body 里；返回圆角方块的位置
    @discardableResult
    static func drawIcon(body r: NSRect) -> NSRect {
        guard let im = icon else { return r }
        let full = r.width / body
        let ir = NSRect(x: r.midX - full / 2, y: r.midY - full / 2, width: full, height: full)
        NSGraphicsContext.current?.imageInterpolation = .high
        if let cg = bestCG, let ctx = NSGraphicsContext.current?.cgContext {
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: ir)
        } else {
            im.draw(in: ir, from: .zero, operation: .sourceOver, fraction: 1)
        }
        return r
    }
}

/// 一条提醒：图标、文字、要不要闪
struct HideAlert {
    let icon: String
    let text: String
    let urgent: Bool
}

extension Game {
    var hideAlerts: [HideAlert] {
        var a: [HideAlert] = []
        if wolfActive {
            a.append(wolfOverdue ? HideAlert(icon: "😱", text: lz("狼在吃羊！已经拖走 {0} 只", wolfBites), urgent: true)
                                 : HideAlert(icon: "🐺", text: lz("狼来了！还剩 {0} 秒", max(0, Int(wolfDeadline.timeIntervalSinceNow * timeScale))), urgent: true))
        }
        if !s.catKind.isEmpty {
            a.append(HideAlert(icon: "⚡", text: lz("人生大劫：{0}", Catas.names[s.catKind] ?? s.catKind), urgent: true))
        } else if !s.catPending.isEmpty {
            a.append(HideAlert(icon: "⚡", text: lz("大劫要来了：{0}", Catas.names[s.catPending] ?? s.catPending), urgent: true))
        }
        if s.disasterWarned {
            a.append(HideAlert(icon: "⚠️", text: lz("预警：{0} · 约 {1} 分钟后", Risk.names[s.disaster] ?? "", disasterMinutes), urgent: true))
        }
        if hungry { a.append(HideAlert(icon: "😣", text: lz("羊饿了在掉身价，快买草料"), urgent: true)) }
        if billWarned {
            a.append(HideAlert(icon: "💸", text: lz("{0} 分钟后年终结算，现金不够", Int(ceil(yearLeft / 60))), urgent: true))
        }
        if s.fastTrack && s.ftGrace > 0 {
            a.append(HideAlert(icon: "📉", text: lz("快车道告急：{0} 分钟内被动收入回不来就掉出去", Int(ceil(s.ftGrace / 60))), urgent: true))
        }
        if droughtActive { a.append(HideAlert(icon: "☀️", text: lz("旱灾中：要吃草料"), urgent: false)) }
        if let c = choice { a.append(HideAlert(icon: "📜", text: lz("待抉择：{0}", c.title), urgent: false)) }
        if marketOpen { a.append(HideAlert(icon: "🛒", text: lz("集市营业中：卖价 ×1.5"), urgent: false)) }
        return a
    }
}

final class HideBadgeView: NSView {
    weak var game: Game?
    var onClick: (() -> Void)?
    var onMenu: ((NSEvent) -> Void)?
    var onMoved: ((NSPoint) -> Void)?
    private var downAt: NSPoint?
    private var origin = NSPoint.zero
    private var moved = false
    private var hover = false
    private var tracking: NSTrackingArea?
    private var lastTip = ""
    private let born = Date()

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }
    override func mouseEntered(with event: NSEvent) { hover = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hover = false; needsDisplay = true }

    /// 鼠标停在图标上：显示现在出了什么事
    func refreshTip() {
        guard let g = game else { return }
        let al = g.hideAlerts
        var tip = al.isEmpty ? (AutoCollapse.auto ? lz("🐑 牧场被别的窗口盖住，先收在这里 · 一切平安") : lz("🐑 牧场藏起来了 · 一切平安"))
                             : al.map { $0.icon + " " + $0.text }.joined(separator: "\n")
        if AutoCollapse.aiReportPending { tip = lz("📋 AI 经理人的任期报告出来了") + "\n" + tip }
        if g.aiControl { tip = lz("🤖 AI 经理人在经营") + "\n" + tip }
        tip += "\n" + lz("点一下回到牧场 · 按住拖动 · 右键更多")
        if tip != lastTip { lastTip = tip; toolTip = tip }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .high
        guard let g = game else { return }
        let t = CGFloat(Date().timeIntervalSince(born))
        let al = g.hideAlerts
        let urgent = !g.aiControl && al.contains { $0.urgent }
        let pulse = 0.5 + 0.5 * sin(t * 7)
        let c = NSRect(x: 9, y: 9, width: bounds.width - 18, height: bounds.height - 18)
        let scale: CGFloat = urgent ? 1 + 0.05 * pulse : (hover ? 1.05 : 1)
        let r = NSRect(x: c.midX - c.width * scale / 2, y: c.midY - c.height * scale / 2, width: c.width * scale, height: c.height * scale)

        // 影子
        NSColor(white: 0, alpha: 0.3).setFill()
        NSBezierPath(ovalIn: r.offsetBy(dx: 0, dy: -3)).fill()
        if urgent {
            // 危险：外面一圈红光一明一暗
            let glow = NSBezierPath(ovalIn: r.insetBy(dx: -5, dy: -5))
            NSColor.systemRed.withAlphaComponent(0.25 + 0.45 * pulse).setFill()
            glow.fill()
        }
        let face = NSBezierPath(ovalIn: r)
        if let av = AppArt.avatar(c.width) {
            // 圆形：应用图标中间的画（羊和草原），和牧场左上角的头像一样
            av.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1)
            if hover && !urgent {
                NSColor(white: 1, alpha: 0.12).setFill()
                face.fill()
            }
        } else {
            // 找不到应用图标时：退回原来的小羊圆牌
            NSGradient(colors: [rgb(0.8, 0.95, 0.68), rgb(0.45, 0.75, 0.35)])?.draw(in: face, angle: -90)
            drawEmoji("🐑", at: NSPoint(x: r.midX, y: r.midY + 1), size: r.width * 0.5, flip: false)
        }
        // 边框：棕色描边 + 金色内圈（和头像一样）
        inkStroke(face, urgent ? rgb(0.6, 0.08, 0.05) : inkBrown, 2.6)
        let ring = NSBezierPath(ovalIn: r.insetBy(dx: 2.8, dy: 2.8))
        (urgent ? rgb(1, 0.55, 0.45) : rgb(1, 0.82, 0.35)).setStroke()
        ring.lineWidth = 1.5
        ring.stroke()

        // 左下：AI 在经营 / 最要紧的那件事
        if g.aiControl {
            drawEmoji("🤖", at: NSPoint(x: r.minX + r.width * 0.15, y: r.minY + r.height * 0.15), size: 15, flip: false)
        } else if let first = al.first(where: { $0.urgent }) {
            drawEmoji(first.icon, at: NSPoint(x: r.minX + r.width * 0.15, y: r.minY + r.height * 0.15), size: 15, flip: false)
        }
        // 右下：有抉择卡在等你（紫点，不闪）
        if g.choice != nil {
            let dot = NSRect(x: r.maxX - r.width * 0.15 - 6, y: r.minY + r.height * 0.15 - 6, width: 12, height: 12)
            rgb(0.55, 0.3, 0.9).setFill()
            NSBezierPath(ovalIn: dot).fill()
            NSColor.white.setStroke()
            let dp = NSBezierPath(ovalIn: dot)
            dp.lineWidth = 1.5
            dp.stroke()
        }
        // 右上：红色感叹号，闪
        if urgent {
            let br = NSRect(x: r.maxX - r.width * 0.15 - 11, y: r.maxY - r.height * 0.15 - 11, width: 22, height: 22)
            let bp = NSBezierPath(ovalIn: br)
            NSColor.systemRed.withAlphaComponent(0.55 + 0.45 * pulse).setFill()
            bp.fill()
            NSColor.white.setStroke()
            bp.lineWidth = 1.8
            bp.stroke()
            let f = gameFont(15, .black)
            let s = "!" as NSString
            let sz = s.size(withAttributes: [.font: f])
            s.draw(at: NSPoint(x: br.midX - sz.width / 2, y: br.midY - sz.height / 2),
                   withAttributes: [.font: f, .foregroundColor: NSColor.white.withAlphaComponent(0.6 + 0.4 * pulse)])
        }
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { onMenu?(event); return }
        downAt = NSEvent.mouseLocation
        origin = window?.frame.origin ?? .zero
        moved = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let s = downAt, let w = window else { return }
        let p = NSEvent.mouseLocation
        let dx = p.x - s.x, dy = p.y - s.y
        if !moved && hypot(dx, dy) < 4 { return }
        moved = true
        w.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        guard downAt != nil else { return }
        downAt = nil
        if moved {
            if let o = window?.frame.origin { onMoved?(o) }
        } else {
            onClick?()
        }
    }

    override func rightMouseDown(with event: NSEvent) { onMenu?(event) }
}

enum HideBadge {
    static var panel: NSPanel?
    static var view: HideBadgeView?
    static let size: CGFloat = 72
    /// 上一帧在闪的危险（按图标区分），用来判断「新出现的」
    static var lastUrgent = Set<String>()
    /// 刚显示出来：已经存在的危险不响，只记下来
    static var armed = false
    static var lastBeep = Date.distantPast
    static var lastWolfBeep = Date.distantPast
}

extension AppDelegate {
    /// 每帧调一次：牧场藏起来了就显示右上角的小图标
    func updateHideBadge() {
        let want = pastureHidden && g.s.hideBadge
        guard want else {
            if let p = HideBadge.panel, p.isVisible { p.orderOut(nil) }
            HideBadge.armed = false
            return
        }
        badgeSound()
        if HideBadge.panel == nil { makeHideBadge() }
        guard let p = HideBadge.panel, let v = HideBadge.view else { return }
        if !p.isVisible {
            p.setFrameOrigin(badgeOrigin())
            p.orderFrontRegardless()
        }
        if frameCount % 2 == 0 { v.needsDisplay = true }
        if frameCount % 15 == 0 { v.refreshTip() }
    }

    func badgeOrigin() -> NSPoint {
        let sz = HideBadge.size
        if let o = g.s.badgePos, o.count == 2 {
            let f = NSRect(x: o[0], y: o[1], width: sz, height: sz)
            if NSScreen.screens.contains(where: { $0.frame.intersection(f).width >= sz * 0.6 && $0.frame.intersection(f).height >= sz * 0.6 }) {
                return f.origin
            }
        }
        let v = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        return NSPoint(x: v.maxX - sz - 12, y: v.maxY - sz - 8)
    }

    func makeHideBadge() {
        let sz = HideBadge.size
        let p = NSPanel(contentRect: NSRect(origin: badgeOrigin(), size: NSSize(width: sz, height: sz)),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .floating
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        let v = HideBadgeView(frame: NSRect(x: 0, y: 0, width: sz, height: sz))
        v.game = g
        v.onClick = { [weak self] in self?.badgeClicked() }
        v.onMoved = { [weak self] o in
            self?.g.s.badgePos = [Double(o.x), Double(o.y)]
            self?.g.save()
        }
        v.onMenu = { [weak self] e in self?.badgeMenu(e) }
        p.contentView = v
        HideBadge.panel = p
        HideBadge.view = v
    }

    func badgeClicked() {
        showPastureAgain()
        pastureWindow?.orderFrontRegardless()
        pastureWindow?.makeKey()
        NSApp.activate(ignoringOtherApps: true)
        g.sfx("Pop", 0.25)
        if g.wolfActive && !g.aiControl { g.say(lz("🐺 狼在这儿！点狼或按「🐕 赶狼」"), 5) }
        else { showUrgentAlerts() }
    }

    /// 小图标闪着红色感叹号回来的：直接把原因列出来（狼来了不用，狼就在眼前）
    func showUrgentAlerts() {
        guard !g.aiControl, !g.wolfActive, g.hideAlerts.contains(where: { $0.urgent }),
              g.alerts.contains(where: { $0.level >= 2 }),
              !(g.settingsOpen || g.rulesOpen || g.mainOpen || g.awayOpen || g.tutorialStep != nil) else { return }
        g.alertsOpen = true
    }

    func badgeMenu(_ e: NSEvent) {
        guard let v = HideBadge.view else { return }
        let m = NSMenu()
        m.autoenablesItems = false
        let al = g.hideAlerts
        if g.aiControl {
            let it = NSMenuItem(title: lz("🤖 AI 经理人在经营"), action: nil, keyEquivalent: "")
            it.isEnabled = false
            m.addItem(it)
        }
        if al.isEmpty {
            let it = NSMenuItem(title: lz("🐑 一切平安"), action: nil, keyEquivalent: "")
            it.isEnabled = false
            m.addItem(it)
        }
        for a in al {
            let it = NSMenuItem(title: a.icon + " " + a.text, action: nil, keyEquivalent: "")
            it.isEnabled = false
            m.addItem(it)
        }
        m.addItem(.separator())
        func item(_ t: String, _ sel: Selector) {
            let it = NSMenuItem(title: t, action: sel, keyEquivalent: "")
            it.target = self
            m.addItem(it)
        }
        if g.wolfActive && !g.aiControl { item(lz("🐕 赶狼！"), #selector(patrol)) }
        item(lz("👀 显示牧场"), #selector(badgeShowPasture))
        if AutoCollapse.aiReportPending { item(lz("📋 看 AI 任期报告"), #selector(openAIReport)) }
        item(lz("📮 你不在的时候"), #selector(openAwayMenu))
        m.addItem(.separator())
        let snd = NSMenuItem(title: lz("🔔 闪的时候响一声"), action: #selector(toggleBadgeSound), keyEquivalent: "")
        snd.target = self
        snd.state = g.s.badgeSound ? .on : .off
        m.addItem(snd)
        if !g.s.soundOn {
            let it = NSMenuItem(title: lz("（游戏音效关着，听不到）"), action: nil, keyEquivalent: "")
            it.isEnabled = false
            m.addItem(it)
        }
        let ac = NSMenuItem(title: lz("被挡住时自动收起"), action: #selector(toggleAutoCollapse), keyEquivalent: "")
        ac.target = self
        ac.state = g.s.autoCollapse ? .on : .off
        m.addItem(ac)
        item(lz("不再显示这个小图标"), #selector(toggleHideBadge))
        NSMenu.popUpContextMenu(m, with: e, for: v)
    }

    @objc func badgeShowPasture() { badgeClicked() }

    /// 闪的时候响一声：新出现一种危险就响；狼一直没赶走，每 30 秒再提醒一次
    func badgeSound() {
        let urgent = g.aiControl ? Set<String>() : Set(g.hideAlerts.filter { $0.urgent }.map { $0.icon })
        defer { HideBadge.lastUrgent = urgent }
        guard HideBadge.armed else {
            // 刚藏起来：已经在发生的事不响（你藏的时候已经知道了）
            HideBadge.armed = true
            HideBadge.lastWolfBeep = Date()
            return
        }
        guard g.s.badgeSound, !urgent.isEmpty else { return }
        let fresh = urgent.subtracting(HideBadge.lastUrgent)
        let now = Date()
        let wolf = urgent.contains("🐺") || urgent.contains("😱")
        if !fresh.isEmpty {
            // 狼来时游戏本身会叫一声：稍等一下再响，两个声音不叠在一起
            let isWolf = fresh.contains("🐺") || fresh.contains("😱")
            let name = isWolf ? "Sosumi" : (fresh.contains("⚡") ? "Submarine" : "Ping")
            HideBadge.lastBeep = now
            HideBadge.lastWolfBeep = now
            DispatchQueue.main.asyncAfter(deadline: .now() + (isWolf ? 0.6 : 0)) { [weak self] in
                self?.g.sfx(name, isWolf ? 0.55 : 0.45)
            }
        } else if wolf && now.timeIntervalSince(HideBadge.lastWolfBeep) >= 30 {
            HideBadge.lastWolfBeep = now
            g.sfx("Ping", 0.35)
        }
    }

    @objc func toggleBadgeSound() {
        g.s.badgeSound.toggle()
        g.save()
        g.sfx("Ping", 0.4)
    }

    @objc func toggleAutoCollapse() {
        g.s.autoCollapse.toggle()
        g.save()
        g.say(g.s.autoCollapse ? lz("🐑 被别的窗口挡住时，牧场会自动收成右上角的小图标") : lz("🐑 不再自动收起牧场"), 5)
    }

    @objc func toggleHideBadge() {
        g.s.hideBadge.toggle()
        g.save()
        if !g.s.hideBadge {
            g.say(lz("🐑 小图标关掉了：藏起来后，从 Dock 或菜单栏 🐑 叫回牧场"), 6)
        }
    }
}


// MARK: - 被别的应用盖住就收成右上角小图标
enum AutoCollapse {
    /// 牧场被别的应用的窗口盖住多少就收起来
    static let threshold = 0.15
    static var coveredSince: Date?
    /// 刚显示出来的一小会儿不判断（别的窗口还没退到后面）
    static var graceUntil = Date().addingTimeInterval(3)
    /// 现在藏着是不是因为被盖住（不是玩家自己点 🙈）
    static var auto = false
    /// AI 评测结束了、任期报告还没看
    static var aiReportPending = false
}

extension AppDelegate {
    /// 牧场被别的应用的普通窗口盖住的比例（0–1）
    func pastureCoverage() -> Double {
        guard let w = pastureWindow, w.isVisible, w.windowNumber > 0,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenAboveWindow, .excludeDesktopElements],
                                                    CGWindowID(UInt32(w.windowNumber))) as? [[String: Any]] else { return 0 }
        let mainH = NSScreen.screens.first?.frame.height ?? 0
        let f = w.frame
        let me = CGRect(x: f.minX, y: mainH - f.maxY, width: f.width, height: f.height)   // 换成左上角为原点的坐标
        let pid = Int(ProcessInfo.processInfo.processIdentifier)
        var rects: [CGRect] = []
        for wi in info {
            if ((wi[kCGWindowOwnerPID as String] as? NSNumber)?.intValue ?? -1) == pid { continue }      // 自己的窗口不算
            if ((wi[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0) != 0 { continue }           // 菜单栏、Dock、通知横幅不算
            if ((wi[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1) < 0.05 { continue }
            guard let bd = wi[kCGWindowBounds as String] as? NSDictionary,
                  let r = CGRect(dictionaryRepresentation: bd as CFDictionary), r.width >= 40, r.height >= 40 else { continue }
            let x = r.intersection(me)
            if !x.isNull && x.width > 1 && x.height > 1 { rects.append(x) }
        }
        guard !rects.isEmpty else { return 0 }
        // 网格采样算盖住的面积（几个窗口叠在一起也不会重复算）
        let nx = 40, ny = 12
        var hit = 0
        for i in 0..<nx {
            for j in 0..<ny {
                let p = CGPoint(x: me.minX + (CGFloat(i) + 0.5) * me.width / CGFloat(nx),
                                y: me.minY + (CGFloat(j) + 0.5) * me.height / CGFloat(ny))
                if rects.contains(where: { $0.contains(p) }) { hit += 1 }
            }
        }
        return Double(hit) / Double(nx * ny)
    }

    /// 每半秒检查一次：被盖住 0.6 秒以上就收起来
    func autoCollapseCheck() {
        guard g.s.autoCollapse, g.s.hideBadge, !pastureHidden, overlays.isEmpty, !wantsFront,
              Date() > AutoCollapse.graceUntil, let w = pastureWindow, w.isVisible, w.isOnActiveSpace,
              NSEvent.pressedMouseButtons == 0 else {   // 正在拖动 / 按着鼠标时不收
            AutoCollapse.coveredSince = nil
            return
        }
        let cov = w.occlusionState.contains(.visible) ? pastureCoverage() : 1
        guard cov >= AutoCollapse.threshold else { AutoCollapse.coveredSince = nil; return }
        if AutoCollapse.coveredSince == nil { AutoCollapse.coveredSince = Date() }
        if let t = AutoCollapse.coveredSince, Date().timeIntervalSince(t) >= 0.6 { collapsePasture() }
    }

    func collapsePasture() {
        AutoCollapse.coveredSince = nil
        AutoCollapse.auto = true
        pastureHidden = true
        pastureWindow?.orderOut(nil)
        g.save()
    }

    /// 点系统通知：AI 任期报告没看就打开报告，不然叫回牧场
    func notificationClicked() {
        if AutoCollapse.aiReportPending && !AIManager.shared.reportIds.isEmpty {
            AutoCollapse.aiReportPending = false
            showWealth(tab: 9)
        } else {
            badgeClicked()
        }
    }

    /// AI 评测结束：财富窗口开着就切到报告页；没开着就不弹，等你点小图标 / 通知 / 菜单再看
    func aiBatchDone() {
        if wealthWindow?.isVisible == true {
            showWealth(tab: 9)
        } else {
            AutoCollapse.aiReportPending = true
        }
    }

    @objc func openAIReport() {
        AutoCollapse.aiReportPending = false
        showWealth(tab: 9)
    }
}
