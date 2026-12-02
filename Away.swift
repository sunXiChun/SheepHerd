// 放羊 · 📮 你不在的时候
// 牧场藏起来、被别的窗口挡住、人走开了（3 分钟没碰鼠标键盘）时发生的事，都记下来：
//   • 动态：横幅、气泡、通知里说过的事，按时间排好，没看到的标红点
//   • 离开报告：这次离开了多久、羊 / 金币 / 净资产的变化、羊都去哪了
// 入口：牧场上的 📮（有红色数字 = 有没看到的事）、菜单栏 🐑、Dock 右键菜单、屏幕顶部「游戏」菜单 ⌘E
// 回来时如果出了大事（羊少了很多、钱少了很多、破产……），报告会自己弹出来
import Cocoa

struct FeedItem: Codable {
    var t: Double          // 现实时间（timeIntervalSince1970）
    var age: Int
    var text: String
    var n: Int = 1         // 同样的事连续发生了几次
    var seen: Bool
    var bad: Bool
}

struct AwayRecord: Codable {
    var start: Double
    var end: Double = 0
    var age0: Int, age1: Int = 0
    var coins0: Int, coins1: Int = 0
    var sheep0: Int, sheep1: Int = 0
    var wealth0: Int, wealth1: Int = 0
    var lost: [String: Int] = [:]     // 羊去哪了（原因 → 只数）
    var events: Int = 0
    var bankrupt0: Int = 0, bankrupt1: Int = 0
}

enum Away {
    static let feedCap = 300
    static let idleLimit: Double = 180          // 3 分钟没碰鼠标键盘 = 人走开了
    static let minAway: Double = 120            // 离开不到 2 分钟不算
    static let badMarks = ["🐺", "😱", "💥", "⚠️", "📉", "🔨", "🦅", "🌨", "🔥", "🦠", "⚡", "💀", "🌧", "😣", "🚫"]

    static func goneReason(_ icon: String) -> String {
        switch icon {
        case "🦠": return lz("🦠 羊瘟病死")
        case "🔥": return lz("🔥 大火烧死")
        case "🌨️", "🌨": return lz("🌨️ 白灾冻死")
        case "🐺": return lz("🐺 狼叼走")
        case "💀": return lz("💀 意外死了")
        case "🏚️": return lz("🏚️ 羊圈塌了")
        default: return lz("{0} 意外损失", icon)
        }
    }
}

extension Game {
    var feedUnseen: Int { s.feed.reduce(0) { $0 + ($1.seen ? 0 : 1) } }
    var feedUnseenBad: Bool { s.feed.contains { !$0.seen && $0.bad } }

    // MARK: 记一笔动态
    func logFeed(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !snapshotting, !text.hasPrefix("📮") else { return }
        let now = Date().timeIntervalSince1970
        lastFeedAt = Date()
        let bad = Away.badMarks.contains { text.hasPrefix($0) || text.contains("\n" + $0) } || Journal.badWords.contains { text.contains($0) }
        if var last = s.feed.last, last.text == text, now - last.t < 600 {
            last.n += 1
            last.t = now
            last.seen = last.seen && watching
            s.feed[s.feed.count - 1] = last
        } else {
            s.feed.append(FeedItem(t: now, age: age, text: text, seen: watching, bad: bad))
            if s.feed.count > Away.feedCap { s.feed.removeFirst(s.feed.count - Away.feedCap) }
        }
        if !watching { s.away?.events += 1 }
    }

    /// 羊少了：记下原因（只在离开期间统计）
    func noteGone(_ reason: String, _ n: Int = 1) {
        guard n > 0, s.away != nil else { return }
        s.away?.lost[reason, default: 0] += n
    }

    // MARK: 在不在看
    func setWatching(_ w: Bool) {
        if w == watching { return }
        watching = w
        let now = Date().timeIntervalSince1970
        if !w {
            if s.away == nil {
                s.away = AwayRecord(start: now, age0: age, coins0: s.coins, sheep0: s.sheep.count, wealth0: wealth, bankrupt0: s.bankruptcies)
            }
            return
        }
        guard var a = s.away else { return }
        s.away = nil
        a.end = now
        a.age1 = age
        a.coins1 = s.coins
        a.sheep1 = s.sheep.count
        a.wealth1 = wealth
        a.bankrupt1 = s.bankruptcies
        let changed = a.events > 0 || a.sheep1 != a.sheep0 || abs(a.coins1 - a.coins0) > 0
        guard a.end - a.start >= Away.minAway, changed else { return }
        s.lastAway = a
        save()
        announceReturn(a)
    }

    func awayIsBad(_ a: AwayRecord) -> Bool {
        let lostSheep = a.lost.values.reduce(0, +)
        return a.bankrupt1 > a.bankrupt0
            || (a.sheep0 > 0 && Double(a.sheep1) < Double(a.sheep0) * 0.7)
            || lostSheep >= 3
            || (a.wealth0 > 200 && Double(a.wealth1) < Double(a.wealth0) * 0.85)
    }

    func announceReturn(_ a: AwayRecord) {
        let mins = Int(((a.end - a.start) / 60).rounded())
        if awayIsBad(a) && tutorialStep == nil {
            openAway()
            sfx("Sosumi", 0.35)
        } else {
            let ds = a.sheep1 - a.sheep0, dc = a.coins1 - a.coins0
            banner(lz("📮 你不在的 {0} 分钟里：发生了 {1} 件事\n🐑 {2} · 💰 {3}\n点牧场上的 📮 看看", mins, a.events,
                      (ds >= 0 ? "+" : "") + "\(ds)", (dc >= 0 ? "+" : "") + fmt(dc)), 6)
        }
    }

    // MARK: 面板
    func openAway() {
        guard !(aiControl && AIManager.shared.acting) else { return }
        rulesOpen = false
        mainOpen = false
        settingsOpen = false
        awayFresh = Set(s.feed.filter { !$0.seen }.map { $0.t })
        for i in s.feed.indices { s.feed[i].seen = true }
        awayPage = 0
        awayOpen = true
        sfx("Tink", 0.2)
        onLevelChange?()
    }

    func closeAway() {
        guard awayOpen else { return }
        awayOpen = false
        awayFresh = []
        save()
        onLevelChange?()
    }

    func awayAction(_ a: String) {
        switch a {
        case "prev": awayPage = max(0, awayPage - 1)
        case "next": awayPage += 1
        case "diary":
            closeAway()
            onOpenJournal?()
        case "clear":
            s.feed = []
            s.lastAway = nil
            awayPage = 0
        default: closeAway()
        }
        sfx("Tink", 0.2)
    }
}

// MARK: - 牧场：📮 按钮 + 面板
extension PastureView {
    func drawAwayButton(_ g: Game, t: CGFloat) {
        let base = hideBtnRect
        guard base.width > 0 else { awayBtnRect = .zero; return }
        let r = bounds.width < 460
            ? NSRect(x: base.minX, y: base.minY - base.height - 4, width: base.width, height: base.height)
            : NSRect(x: base.minX - base.width - 4, y: base.minY, width: base.width, height: base.height)
        awayBtnRect = r
        let n = g.feedUnseen
        let bad = n > 0 && g.feedUnseenBad
        let k: CGFloat = bad ? 0.07 * sin(t * 5) : 0
        let c = r.insetBy(dx: 4 - r.width * k / 2, dy: 4 - r.height * k / 2)
        rgb(0.45, 0.25, 0.1).setFill()
        NSBezierPath(ovalIn: c.offsetBy(dx: 0, dy: -2)).fill()
        let face = NSBezierPath(ovalIn: c)
        let hover = g.hoverPoint.map { r.contains($0) } ?? false
        NSGradient(colors: hover ? [rgb(1, 0.92, 0.75), rgb(0.95, 0.7, 0.4)] : [rgb(1, 0.88, 0.65), rgb(0.88, 0.6, 0.32)])?.draw(in: face, angle: -90)
        inkStroke(face, inkBrown, 1.8)
        drawEmoji("📮", at: NSPoint(x: c.midX, y: c.midY), size: 14, flip: false)
        if n > 0 {
            let s = n > 99 ? "99+" : "\(n)"
            let f = gameFont(9, .heavy)
            let w = max(15, (s as NSString).size(withAttributes: [.font: f]).width + 7)
            let br = NSRect(x: c.maxX - w * 0.55, y: c.maxY - 9, width: w, height: 15)
            let bp = NSBezierPath(roundedRect: br, xRadius: 7.5, yRadius: 7.5)
            (bad ? NSColor.systemRed : rgb(0.9, 0.45, 0.1)).setFill()
            bp.fill()
            NSColor.white.setStroke()
            bp.lineWidth = 1.2
            bp.stroke()
            let sz = (s as NSString).size(withAttributes: [.font: f])
            (s as NSString).draw(at: NSPoint(x: br.midX - sz.width / 2, y: br.midY - sz.height / 2), withAttributes: [.font: f, .foregroundColor: NSColor.white])
        }
    }

    func awayHoverTip(_ g: Game, _ hp: NSPoint) -> Bool {
        guard awayBtnRect.contains(hp) else { return false }
        let n = g.feedUnseen
        pill(n > 0 ? lz("📮 你不在的时候：有 {0} 件事你还没看到", n) : lz("📮 你不在的时候发生了什么"), fontSize: 10.5,
             anchor: NSPoint(x: awayBtnRect.midX, y: awayBtnRect.minY - 22), centered: true)
        return true
    }

    /// 返回 true 表示点击已被处理
    func handleAwayClick(_ g: Game, _ p: NSPoint) -> Bool {
        if g.awayOpen {
            if let h = awayHits.first(where: { $0.0.contains(p) }) {
                g.awayAction(h.1)
            } else if awayCloseRect.contains(p) || !awayCardRect.contains(p) {
                g.closeAway()
            }
            return true
        }
        if awayBtnRect.contains(p) && g.tutorialStep == nil {
            g.openAway()
            return true
        }
        return false
    }

    func drawAway(_ g: Game, t: CGFloat) {
        let W = bounds.width, H = bounds.height
        NSColor(white: 0, alpha: 0.35).setFill()
        bounds.fill(using: .sourceOver)
        let cw = min(860, W - 20), ch = H - 14
        let card = NSRect(x: (W - cw) / 2, y: 7, width: cw, height: ch)
        awayCardRect = card
        awayHits = []
        parchment(card, radius: 14)
        let brown = rgb(0.35, 0.2, 0.05), ink = rgb(0.22, 0.13, 0.05), soft = rgb(0.45, 0.32, 0.18)
        let red = rgb(0.75, 0.18, 0.1), green = rgb(0.18, 0.5, 0.12)

        // 标题栏
        let ty = card.maxY - 30
        hudText(lz("📮 你不在的时候"), x: card.minX + 14, y: ty + 3, maxW: 260, size: 14.5, color: brown) { handFont($0) }
        awayCloseRect = NSRect(x: card.maxX - 32, y: ty, width: 22, height: 22)
        let cbp = wobblyPath(awayCloseRect, radius: 11, amp: 0.4, seed: 9)
        rgb(0.85, 0.55, 0.2).setFill()
        cbp.fill()
        inkStroke(cbp, inkBrown, 1.6)
        centered("✕", in: awayCloseRect, size: 12, color: .white)
        // 小按钮：看日记 / 清空
        let bf = gameFont(10.5, .heavy)
        var bx = awayCloseRect.minX - 8
        for (title, act) in [(lz("🧹 清空"), "clear"), (lz("📖 完整日记"), "diary")] {
            let w = (title as NSString).size(withAttributes: [.font: bf]).width + 16
            let r = NSRect(x: bx - w, y: ty, width: w, height: 22)
            let p = wobblyPath(r, radius: 9, amp: 0.4, seed: Int(r.minX))
            rgb(0.96, 0.88, 0.7).setFill()
            p.fill()
            inkStroke(p, inkBrown.withAlphaComponent(0.6), 1.1)
            centered(title, in: r, size: 10.5, color: soft, weight: .heavy)
            awayHits.append((r, act))
            bx = r.minX - 6
        }

        let area = NSRect(x: card.minX + 14, y: card.minY + 10, width: cw - 28, height: ty - 8 - (card.minY + 10))
        let wide = cw >= 640
        let sumW = wide ? min(300, area.width * 0.38) : area.width
        let sumR = wide ? NSRect(x: area.minX, y: area.minY, width: sumW, height: area.height)
                        : NSRect(x: area.minX, y: area.maxY - min(area.height * 0.5, 96), width: area.width, height: min(area.height * 0.5, 96))
        let listR = wide ? NSRect(x: sumR.maxX + 16, y: area.minY, width: area.maxX - sumR.maxX - 16, height: area.height)
                         : NSRect(x: area.minX, y: area.minY, width: area.width, height: sumR.minY - 8 - area.minY)

        // ① 离开报告
        rgb(0.55, 0.38, 0.15, 0.08).setFill()
        NSBezierPath(roundedRect: sumR.insetBy(dx: -4, dy: 0), xRadius: 10, yRadius: 10).fill()
        var y = sumR.maxY - 20
        let lineH: CGFloat = wide ? 19 : 16
        func row(_ s: String, _ c: NSColor, _ size: CGFloat = 11.5, _ w: NSFont.Weight = .bold) {
            guard y > sumR.minY + 2 else { return }
            hudText(s, x: sumR.minX + 6, y: y, maxW: sumR.width - 12, size: size, color: c) { gameFont($0, w) }
            y -= lineH
        }
        if let a = g.s.lastAway {
            let mins = max(1, Int(((a.end - a.start) / 60).rounded()))
            let df = DateFormatter()
            df.dateFormat = "HH:mm"
            let dur = mins >= 120 ? lz("{0} 小时", String(format: "%.1f", Double(mins) / 60)) : lz("{0} 分钟", mins)
            row(lz("上次离开：{0}–{1} · {2}", df.string(from: Date(timeIntervalSince1970: a.start)), df.string(from: Date(timeIntervalSince1970: a.end)), dur), brown, 12, .heavy)
            row(a.age1 > a.age0 ? lz("游戏里过了 {0} 年（{1} → {2} 岁）", a.age1 - a.age0, a.age0, a.age1) : lz("游戏里还是 {0} 岁", a.age1), soft, 10.5, .semibold)
            y -= 3
            func delta(_ icon: String, _ name: String, _ v0: Int, _ v1: Int) {
                let d = v1 - v0
                row("\(icon) \(name)  \(fmt(v0)) → \(fmt(v1))  (\(d >= 0 ? "+" : "")\(fmt(d)))", d < 0 ? red : (d > 0 ? green : ink), 12, .heavy)
            }
            delta("🐑", lz("羊"), a.sheep0, a.sheep1)
            delta("💰", lz("金币"), a.coins0, a.coins1)
            delta("📈", lz("净资产"), a.wealth0, a.wealth1)
            if a.bankrupt1 > a.bankrupt0 { row(lz("💥 这期间破产了"), red, 12, .heavy) }
            if !a.lost.isEmpty {
                y -= 3
                row(lz("羊去哪了："), brown, 11.5, .heavy)
                for (k, v) in a.lost.sorted(by: { $0.value > $1.value }) {
                    row(lz("  {0} × {1}", lzShow(k), v), k.hasPrefix("💰") ? soft : red, 11, .semibold)
                }
            }
            y -= 3
            row(lz("这期间记下了 {0} 件事", a.events), soft, 10.5, .semibold)
        } else {
            row(lz("👀 还没有离开记录"), brown, 12, .heavy)
            row(lz("牧场藏起来、被挡住，或者你走开 3 分钟以上，"), soft, 10.5, .semibold)
            row(lz("这期间发生的事都会记在这里"), soft, 10.5, .semibold)
        }
        if g.choice != nil { row(lz("📜 有一张抉择卡在等你"), rgb(0.45, 0.22, 0.7), 11.5, .heavy) }

        // ② 动态列表（新的在上）
        let items = Array(g.s.feed.reversed())
        hudText(lz("🗒 动态（{0} 条 · 红点 = 你没看到的）", items.count), x: listR.minX, y: listR.maxY - 16, maxW: listR.width, size: 11.5, color: brown) { gameFont($0, .heavy) }
        let rowH: CGFloat = 19
        let top = listR.maxY - 24, bottom = listR.minY + 30
        let per = max(1, Int((top - bottom) / rowH))
        let pages = max(1, (items.count + per - 1) / per)
        if g.awayPage >= pages { g.awayPage = pages - 1 }
        var ly = top - rowH
        let df = DateFormatter()
        df.dateFormat = "M/d HH:mm"
        let today = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        let tf = DateFormatter()
        tf.dateFormat = "HH:mm"
        if items.isEmpty {
            hudText(lz("还没有动态"), x: listR.minX + 4, y: ly, maxW: listR.width, size: 11, color: soft) { gameFont($0, .semibold) }
        }
        for it in items.dropFirst(g.awayPage * per).prefix(per) {
            let fresh = g.awayFresh.contains(it.t)
            if fresh {
                rgb(1, 0.85, 0.4, 0.35).setFill()
                NSBezierPath(roundedRect: NSRect(x: listR.minX - 4, y: ly - 3, width: listR.width + 8, height: rowH), xRadius: 6, yRadius: 6).fill()
                NSColor.systemRed.setFill()
                NSBezierPath(ovalIn: NSRect(x: listR.minX, y: ly + 4, width: 7, height: 7)).fill()
            }
            let when = it.t >= today ? tf.string(from: Date(timeIntervalSince1970: it.t)) : df.string(from: Date(timeIntervalSince1970: it.t))
            let ww = hudText(when + lz(" · {0}岁", it.age), x: listR.minX + 12, y: ly, maxW: 120, size: 9.5, color: soft) { gameMono($0, .semibold) }
            let line = lzShow(it.text).replacingOccurrences(of: "\n", with: "  ") + (it.n > 1 ? " ×\(it.n)" : "")
            hudText(line, x: listR.minX + 12 + max(ww, 84) + 8, y: ly, maxW: listR.maxX - (listR.minX + 12 + max(ww, 84) + 8), size: 11,
                    color: it.bad ? red : ink, minScale: 0.9) { gameFont($0, fresh ? .heavy : .medium) }
            ly -= rowH
        }
        // 翻页
        if pages > 1 {
            let by = listR.minY + 2
            let pr = NSRect(x: listR.minX, y: by, width: 74, height: 22), nr = NSRect(x: listR.maxX - 74, y: by, width: 74, height: 22)
            for (r, title, act, on) in [(pr, lz("◀ 较新"), "prev", g.awayPage > 0), (nr, lz("较早 ▶"), "next", g.awayPage < pages - 1)] {
                let p = wobblyPath(r, radius: 9, amp: 0.4, seed: Int(r.minX))
                (on ? rgb(0.96, 0.85, 0.6) : rgb(0.9, 0.86, 0.78)).setFill()
                p.fill()
                inkStroke(p, inkBrown.withAlphaComponent(on ? 0.7 : 0.3), 1.1)
                centered(title, in: r, size: 10.5, color: on ? soft : soft.withAlphaComponent(0.4), weight: .heavy)
                if on { awayHits.append((r, act)) }
            }
            centered("\(g.awayPage + 1) / \(pages)", in: NSRect(x: listR.midX - 40, y: by, width: 80, height: 22), size: 10.5, color: soft, weight: .bold)
        }
    }
}

// MARK: - App：判断「在不在看」+ 菜单入口
extension AppDelegate {
    func checkWatching() {
        let types: [CGEventType] = [.mouseMoved, .keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel, .leftMouseDragged]
        let idle = types.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 0
        let visible = !pastureHidden && (pastureWindow?.occlusionState.contains(.visible) ?? false) && g.lockReasons.isEmpty
        // AI 托管时这段时间算 AI 的任期（有任期报告），不记离开、不自动弹报告
        g.setWatching(g.aiControl || (visible && idle < Away.idleLimit))
    }

    @objc func openAwayMenu() {
        if pastureHidden { showPastureAgain() }
        g.openAway()
        applyLevel()
        NSApp.activate(ignoringOtherApps: true)
    }
}
