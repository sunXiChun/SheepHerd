// 放羊 · 窗口、警报、负债、暂停（TestFlight 反馈改进）
// • 牧场是普通窗口：按住空白处（天空、草地）就能拖动；🙈 隐藏照旧；打开设置等大面板时窗口太小会临时放大，关掉后恢复
// • 第一次启动：引导你在屏幕上拖出一块地放羊（建议 900×300 以上，最小 560×230）
// • ⚠️ 警报：所有让面板变红的原因都列出来；左上角红条可以点开看全部，财富庄园对应的页签有红点，页面底部写着原因和怎么办
// • 💀 负债：年终现金不够时，先被逼着找老马借高利贷（再不够才贱卖）；欠着高利贷时金币面板下面挂一块红色负债牌
// • ⏸ 暂停：按钮放在牧场上；暂停时画面上写清楚什么停了、什么没停；合上电脑 / 锁屏 / 睡眠 / 退出 / 走开 10 分钟都会自动暂停
import Cocoa

enum PastureSize {
    static let minW: CGFloat = 560, minH: CGFloat = 230        // 再小就玩不了
    static let recW: CGFloat = 900, recH: CGFloat = 300        // 推荐：设置页、规则页不挤
    static let roomW: CGFloat = 780, roomH: CGFloat = 340      // 打开大面板时临时放大到至少这么大
    static let idlePause: Double = 600                         // 10 分钟没碰电脑：自动暂停
}

// MARK: - 牧场窗口（普通窗口：能成为当前窗口，能拖动）
final class PastureWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - 警报
struct GameAlert {
    let id: String
    let icon: String
    let text: String       // 一句话：出了什么事
    let fix: String        // 怎么办
    let tab: Int           // 去财富庄园哪一页处理（-1 = 就在牧场上）
    let level: Int         // 2 = 红色危险 · 1 = 橙色注意
}

extension Game {
    /// 年终结算时还差多少钱（预计账单 + 到期本金 − 现金）
    var yearShortfall: Int { max(0, Int((projectedBill - Double(s.coins)).rounded(.up))) }
    /// 现在把大羊全按 7 折卖掉、股票按 9 折卖掉，能凑出多少
    var quickCash: Int {
        adults.reduce(0) { $0 + max(1, Int(Double(marketValue($1)) * Finance.fireSale)) } + Int(Double(s.shares) * s.sharePrice * 0.9)
    }
    var sharkLoanTotal: Int { s.loans.filter { $0.kind == 1 }.reduce(0) { $0 + $1.principal } }
    /// 最早到期的高利贷还剩几年
    var sharkDueYears: Int? { s.loans.filter { $0.kind == 1 }.map { $0.due - s.year }.min() }

    var alerts: [GameAlert] {
        var a: [GameAlert] = []
        let mins = Int(ceil(yearLeft / 60))
        if s.coins < 0 {
            a.append(GameAlert(id: "neg", icon: "💸", text: lz("现金是负的：{0}💰", fmt(s.coins)),
                               fix: lz("剪毛、卖羊，或去银行借一笔"), tab: 1, level: 2))
        }
        let short = yearShortfall
        if short > 0 {
            let dead = short > quickCash + bankAvailable + sharkAvailable
            a.append(GameAlert(id: "short", icon: dead ? "☠️" : "📒",
                               text: dead ? lz("撑不过年终：{0} 分钟后结算，还差 {1}💰，卖光大羊、借满钱也补不上", mins, fmt(short))
                                          : lz("年终缺口 {0}💰：{1} 分钟后结算", fmt(short), mins),
                               fix: dead ? lz("马上降低开销（搬回小房子、卖车、退保险），否则会破产")
                                         : lz("剪毛、卖羊、借钱补上；到时不够会被逼借高利贷，再不够就 7 折贱卖羊"),
                               tab: 1, level: (dead || yearLeft < 600) ? 2 : 1))
        }
        if cashflowPerHour < 0 && passivePerHour + 0.5 < expensePerHour && short == 0 && s.financeIntro {
            a.append(GameAlert(id: "cf", icon: "🔻", text: lz("入不敷出：被动收入每小时少 {0}，全靠剪毛卖羊补", rateStr(expensePerHour - passivePerHour)),
                               fix: lz("现金还够 {0} 年开销；想长久，就多买产业", String(format: "%.1f", runwayYears)), tab: 1, level: 1))
        }
        if sharkLoanTotal > 0 {
            let y = sharkDueYears ?? 0
            a.append(GameAlert(id: "shark", icon: "💀", text: lz("欠老马高利贷 {0}💰（年息 30%）", fmt(sharkLoanTotal))
                                + (y <= 0 ? lz("，今年年终到期！") : lz("，{0} 年后到期", y)),
                               fix: lz("有钱先还高利贷；到期还不上会被拍卖资产、声望大跌"), tab: 4, level: 2))
        }
        if principalDueNow > 0 && sharkLoanTotal == 0 {
            a.append(GameAlert(id: "due", icon: "🏦", text: lz("今年年终有贷款到期：{0}💰", fmt(principalDueNow)),
                               fix: lz("年终前留够现金，或者提前还掉"), tab: 4, level: Double(s.coins) < projectedBill ? 2 : 1))
        }
        if wolfActive {
            a.append(GameAlert(id: "wolf", icon: "🐺", text: wolfOverdue ? lz("狼在吃羊！已经被拖走 {0} 只", wolfBites) : lz("狼来了！"),
                               fix: lz("点狼，或点右下角「🐕 赶狼」"), tab: -1, level: 2))
        }
        // 人生大劫：小图标会因为它闪红色感叹号，牧场里也必须看得到
        if !s.catKind.isEmpty {
            a.append(GameAlert(id: "cat", icon: "⚡", text: lz("人生大劫：{0}", Catas.names[s.catKind] ?? s.catKind),
                               fix: lz("正在发生：去「🛡 风险」页看看还能做什么"), tab: 5, level: 2))
        } else if !s.catPending.isEmpty {
            let m = Int(ceil(max(0, s.catAt - lifeNow) / 60))
            a.append(GameAlert(id: "catPending", icon: "⚡",
                               text: m > 0 ? lz("大劫要来了：{0}，约 {1} 分钟后", Catas.names[s.catPending] ?? s.catPending, m)
                                           : lz("大劫要来了：{0}", Catas.names[s.catPending] ?? s.catPending),
                               fix: lz("趁现在去「🛡 风险」页买保险、修羊圈或防火带，留够现金"), tab: 5, level: 2))
        }
        if s.disasterWarned {
            a.append(GameAlert(id: "disaster", icon: "⚠️", text: lz("天灾预警：{0}，约 {1} 分钟后", Risk.names[s.disaster] ?? "", disasterMinutes),
                               fix: lz("去「🛡 风险」页买保险、打疫苗、修羊圈或防火带"), tab: 5, level: 2))
        }
        if hungry {
            a.append(GameAlert(id: "hungry", icon: "😣", text: lz("羊饿了，在掉身价"), fix: lz("点右下角「🌾 草料」买几捆"), tab: -1, level: 2))
        }
        if s.fastTrack && s.ftGrace > 0 {
            a.append(GameAlert(id: "ft", icon: "📉", text: lz("快车道告急：{0} 分钟内被动收入回不到 95% 就掉出去", Int(ceil(s.ftGrace / 60))),
                               fix: lz("买稳的产业、降低开销"), tab: 7, level: 1))
        }
        if s.lifeIntro && s.happy < 30 {
            a.append(GameAlert(id: "happy", icon: "😞", text: lz("幸福只有 {0}：羊长得慢，容易出事", Int(s.happy.rounded())),
                               fix: lz("去「❤️ 人生」页带家人度假、换好点的房子"), tab: 6, level: 1))
        }
        return a.sorted { $0.level > $1.level }
    }

    func alertTabs() -> Set<Int> { Set(alerts.filter { $0.tab >= 0 }.map { $0.tab }) }

    // MARK: 💀 年终被逼借高利贷
    /// 年终结算现金不够时调用：先找老马借（借不满再贱卖）。返回借到多少
    func forcedSharkLoan() -> Int {
        guard s.coins < 0, s.loans.count < Bank.maxLoans else { return 0 }
        let need = (-s.coins + 9) / 10 * 10
        let amt = min(need, sharkAvailable)
        guard amt >= 10 else { return 0 }
        s.loans.append(Loan(kind: 1, principal: amt, rate: Bank.sharkRate, due: s.year + 1 + Bank.sharkTerm, startAge: age))
        s.coins += amt
        s.everBorrowed += amt
        s.forcedLoans += 1
        diary(lz("💀 年终付不起账单，被逼找老马借了高利贷 {0}💰（年息 30%）", fmt(amt)))
        onNotify?(lz("💀 付不起账单，借了高利贷"), lz("找钱庄老马借了 {0}💰，年息 30%，{1} 年后连本还", fmt(amt), Bank.sharkTerm))
        return amt
    }

    // MARK: 😴 自动暂停
    func awayMessage(_ away: Double) -> String {
        let m = Int(away / 60)
        let d = m >= 120 ? lz("{0} 小时", String(format: "%.1f", Double(m) / 60)) : lz("{0} 分钟", m)
        return lz("😴 你离开了 {0}，游戏一直是暂停的\n狼没来、账单没涨、人生时钟停着", d)
    }
}

// MARK: - 牧场：拖动、警报条、负债牌、暂停卡
extension PastureView {
    /// 这个点上有没有可以点的东西（羊、狼、小动物、掉落的金币）
    func hitsSomething(_ g: Game, _ p: NSPoint) -> Bool {
        let x = Double(p.x), y = Double(p.y)
        if g.wolfActive && hypot(x - g.wolfX, y - g.wolfY) < 38 { return true }
        if g.critters.contains(where: { g.hit($0, x, y) }) { return true }
        if g.drops.contains(where: { hypot($0.x - x, $0.y - y) < 17 }) { return true }
        return g.sheepAt(x, y) != nil
    }

    /// 顶部中间的拖动把手（提示这是可以拖的窗口）
    func drawDragGrip(_ g: Game) {
        let W = bounds.width, H = bounds.height
        let r = NSRect(x: W / 2 - 21, y: H - 9, width: 42, height: 5)
        let hover = g.hoverPoint.map { NSRect(x: W / 2 - 60, y: H - 18, width: 120, height: 18).contains($0) } ?? false
        let grip = NSBezierPath(roundedRect: r, xRadius: 2.5, yRadius: 2.5)
        PastureUI.ink.withAlphaComponent(hover ? 0.74 : 0.42).setFill()
        grip.fill()
        PastureUI.cream.withAlphaComponent(hover ? 1 : 0.8).setFill()
        for offset in [CGFloat(-7), 0, 7] {
            NSBezierPath(ovalIn: NSRect(x: r.midX + offset - 1, y: r.midY - 1, width: 2, height: 2)).fill()
        }
        if hover { pill(lz("✋ 按住天空或草地的空白处，可以拖动牧场"), fontSize: 10.5, anchor: NSPoint(x: W / 2, y: H - 40), centered: true) }
    }

    /// 左上角的警报条：最严重的一条 + 一共几条，点开看全部
    func drawAlertPill(_ g: Game, anchor: NSPoint) -> Bool {
        let list = g.alerts
        guard let top = list.first else { alertPillRect = .zero; return false }
        var text = top.icon + " " + top.text
        if list.count > 1 { text += lz(" · 共 {0} 条，点开看", list.count) } else { text += lz(" · 点开看怎么办") }
        let (label, font, width) = hudFit(text, max(120, bounds.width * 0.48), size: 10.5, minScale: 1) { gameFont($0, .semibold) }
        let tint = top.level >= 2 ? rgb(0.69, 0.23, 0.17) : rgb(0.58, 0.36, 0.15)
        let r = NSRect(x: anchor.x, y: anchor.y, width: width + 16, height: 20)
        let hover = g.hoverPoint.map(r.contains) ?? false
        alertPillRect = r
        let p = NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8)
        if top.level >= 2 {
            // 要紧的事：外面一圈红光一明一暗
            let pulse = 0.5 + 0.5 * sin(CGFloat(Date().timeIntervalSinceReferenceDate) * 5)
            let glow = NSBezierPath(roundedRect: r.insetBy(dx: -3, dy: -3), xRadius: 10, yRadius: 10)
            rgb(1, 0.3, 0.2, 0.25 + 0.45 * pulse).setFill()
            glow.fill()
        }
        (hover ? tint.highlight(withLevel: 0.15) ?? tint : tint).setFill()
        p.fill()
        inkStroke(p, tint.shadow(withLevel: 0.38) ?? PastureUI.ink, 1.2)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: PastureUI.cream]
        let size = GameIcons.textSize(label, with: attrs)
        GameIcons.drawText(label, at: NSPoint(x: r.minX + 8, y: r.midY - size.height / 2), with: attrs)
        return true
    }

    /// 金币面板下面：负债牌（欠高利贷时红色跳动）
    func drawDebtTag(_ g: Game, t: CGFloat) {
        debtTagRect = .zero
        let debt = g.totalDebt
        guard debt > 0, financeRect.width > 0 else { return }
        let shark = g.sharkLoanTotal
        let s: String
        if shark > 0 {
            let y = g.sharkDueYears ?? 0
            s = lz("💀 负债 {0} · 高利贷 {1}", fmt(debt), fmt(shark)) + (y <= 0 ? lz(" · 今年到期") : lz(" · {0} 年后到期", y))
        } else {
            s = lz("🏦 负债 {0} · 利息 -{1}/时", fmt(debt), rateStr(g.interestPerHour))
        }
        let (txt, font, width) = hudFit(s, financeRect.width + 60, size: 10.5) { gameFont($0, .bold) }
        let r = NSRect(x: financeRect.maxX - width - 16, y: financeRect.minY - 24, width: width + 16, height: 20)
        debtTagRect = r
        let k: CGFloat = shark > 0 ? 0.5 + 0.5 * sin(t * 4) : 0
        let p = NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7)
        (shark > 0 ? rgb(0.60 + 0.08 * k, 0.20, 0.16) : rgb(0.25, 0.40, 0.44)).setFill()
        p.fill()
        inkStroke(p, PastureUI.ink, 1.1)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: PastureUI.cream]
        let sz = GameIcons.textSize(txt, with: attrs)
        GameIcons.drawText(txt, at: NSPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2), with: attrs)
    }

    /// 暂停时：画面中间一张卡，写清楚什么停了
    func drawPausedCard(_ g: Game) {
        guard g.paused || !g.lockReasons.isEmpty, !g.aiControl else { return }
        let W = bounds.width, H = bounds.height
        PastureUI.fieldShadow.withAlphaComponent(0.23).setFill()
        bounds.fill(using: .sourceOver)
        let idle = g.lockReasons.contains("idle")
        let title = g.paused ? lz("⏸ 游戏暂停中") : (idle ? lz("😴 你走开了，游戏自动暂停") : lz("😴 游戏自动暂停"))
        let lines = [lz("🐺 狼不会来 · 📒 账单不涨 · ⏳ 人生时钟停住 · 🎴 不出新卡"),
                     g.paused ? lz("点右下角「▶️ 继续」接着放羊") : lz("动一下鼠标就继续")]
        let cw = min(478, W - 36)
        let card = NSRect(x: W / 2 - cw / 2, y: H / 2 - 42, width: cw, height: 84)
        parchment(card, radius: 15)
        let (heading, headingFont, headingWidth) = hudFit(title, cw - 28, size: 17) { handFont($0) }
        GameIcons.drawText(heading, at: NSPoint(x: card.midX - headingWidth / 2, y: card.maxY - 31),
                           with: [.font: headingFont, .foregroundColor: PastureUI.ink])
        let rule = NSBezierPath()
        rule.move(to: NSPoint(x: card.minX + 18, y: card.maxY - 36))
        rule.line(to: NSPoint(x: card.maxX - 18, y: card.maxY - 36))
        inkStroke(rule, PastureUI.paperShadow, 0.85)
        for (index, line) in lines.enumerated() {
            let (text, font, width) = hudFit(line, cw - 32, size: 11) { gameFont($0, .semibold) }
            GameIcons.drawText(text, at: NSPoint(x: card.midX - width / 2, y: card.maxY - 54 - CGFloat(index) * 16),
                               with: [.font: font, .foregroundColor: PastureUI.mutedInk])
        }
    }

    /// 警报列表（点左上角红条打开）
    func drawAlertPanel(_ g: Game) {
        guard g.alertsOpen else { alertCardRect = .zero; return }
        let list = g.alerts
        guard !list.isEmpty else { g.alertsOpen = false; return }
        let W = bounds.width, H = bounds.height
        alertHits = []
        let cw = min(680, W - 24)
        let rowH: CGFloat = 34
        let ch = min(H - 14, 42 + CGFloat(list.count) * rowH + 10)
        let card = NSRect(x: (W - cw) / 2, y: H - 7 - ch, width: cw, height: ch)
        alertCardRect = card
        parchment(card, radius: 14)
        hudText(lz("⚠️ 现在要注意的事（{0} 条）", list.count), x: card.minX + 15, y: card.maxY - 29, maxW: cw - 60, size: 16, color: PastureUI.ink) { handFont($0) }
        alertCloseRect = NSRect(x: card.maxX - 32, y: card.maxY - 30, width: 22, height: 22)
        iconButton("✕", in: alertCloseRect, accent: PastureUI.honey, hover: g.hoverPoint.map(alertCloseRect.contains) ?? false)
        var y = card.maxY - 42
        for a in list {
            guard y - rowH > card.minY else { break }
            let row = NSRect(x: card.minX + 12, y: y - rowH + 3, width: cw - 24, height: rowH - 3)
            let keyColor = a.level >= 2 ? rgb(0.59, 0.19, 0.14) : rgb(0.55, 0.35, 0.17)
            let rowFace = NSBezierPath(roundedRect: row, xRadius: 7, yRadius: 7)
            keyColor.withAlphaComponent(0.095).setFill()
            rowFace.fill()
            inkStroke(rowFace, keyColor.withAlphaComponent(0.19), 0.7)
            drawEmoji(a.icon, at: NSPoint(x: row.minX + 17, y: row.midY), size: 20, flip: false)
            let bw: CGFloat = a.tab >= 0 ? 88 : 0
            let tx = row.minX + 34, tw = row.width - 46 - bw
            hudText(a.text, x: tx, y: row.midY, maxW: tw, size: 11.5, color: keyColor, minScale: 0.85) { gameFont($0, .heavy) }
            hudText(a.fix, x: tx, y: row.midY - 13, maxW: tw, size: 10.5, color: PastureUI.mutedInk, minScale: 0.85) { gameFont($0, .semibold) }
            if a.tab >= 0 {
                let br = NSRect(x: row.maxX - bw - 4, y: row.midY - 12, width: bw, height: 24)
                let hover = g.hoverPoint.map(br.contains) ?? false
                let face = inkButton(br, top: PastureUI.cream, bottom: PastureUI.honey, edge: keyColor, hover: hover, seed: Int(br.minY))
                let (bt, bf, _) = hudFit(lz("去处理 ›"), bw - 10, size: 11) { gameFont($0, .bold) }
                inkText(bt, center: NSPoint(x: face.midX, y: face.midY), font: bf, color: PastureUI.ink, outline: nil)
                alertHits.append((br, a.tab))
            }
            y -= rowH
        }
    }

    func handleAlertClick(_ g: Game, _ p: NSPoint) -> Bool {
        if g.alertsOpen {
            if let h = alertHits.first(where: { $0.0.contains(p) }) {
                g.alertsOpen = false
                g.sfx("Tink", 0.2)
                g.openWealthTab?(h.1)
            } else if alertCloseRect.contains(p) || !alertCardRect.contains(p) {
                g.alertsOpen = false
            }
            return true
        }
        let panelOpen = g.settingsOpen || g.rulesOpen || g.mainOpen || g.awayOpen || g.tutorialStep != nil
        if alertPillRect.contains(p) && !panelOpen {
            g.alertsOpen = true
            g.sfx("Tink", 0.2)
            return true
        }
        if debtTagRect.contains(p) && !panelOpen {
            g.sfx("Tink", 0.2)
            g.openWealthTab?(4)
            return true
        }
        return false
    }
}

// MARK: - 财富庄园：页面底部写清楚这一页为什么有红点
extension WealthView {
    /// 返回占用的高度
    @discardableResult
    func drawTabAlerts(_ g: Game, _ r: NSRect) -> CGFloat {
        let list = g.alerts.filter { $0.tab == tab }
        guard !list.isEmpty else { return 0 }
        let h: CGFloat = 26
        let band = NSRect(x: r.minX, y: r.minY, width: r.width, height: h)
        let p = NSBezierPath(roundedRect: band, xRadius: 9, yRadius: 9)
        let color = list[0].level >= 2 ? rgb(0.56, 0.18, 0.14) : rgb(0.48, 0.29, 0.13)
        color.setFill()
        p.fill()
        inkStroke(p, color.shadow(withLevel: 0.25) ?? PastureUI.ink, 1.15)
        let s = list.map { $0.icon + " " + $0.text + " 👉 " + $0.fix }.joined(separator: "   ·   ")
        hudText(s, x: band.minX + 12, y: band.midY - 7, maxW: band.width - 24, size: 11, color: PastureUI.cream, minScale: 0.75) { gameFont($0, .semibold) }
        return h + 8
    }
}

// MARK: - App：窗口、圈地引导、自动暂停
extension AppDelegate: NSWindowDelegate {
    func windowDidMove(_ notification: Notification) {
        guard let w = notification.object as? NSWindow, w === pastureWindow, !settingFrame else { return }
        if var b = pastureBaseFrame {
            // 临时放大时被拖动：原来的大小跟着移过去
            b.origin = w.frame.origin
            pastureBaseFrame = b
        } else {
            let r = w.frame
            g.s.pasture = [Double(r.origin.x), Double(r.origin.y), Double(r.width), Double(r.height)]
        }
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard let w = notification.object as? NSWindow, w === pastureWindow else { return }
        g.size = w.frame.size
    }

    func setPastureFrame(_ r: NSRect) {
        settingFrame = true
        pastureWindow?.setFrame(r, display: true)
        settingFrame = false
        g.size = r.size
    }

    /// 大面板（设置、规则、引导、主线、离开报告、警报）需要地方：窗口太小就临时放大，关掉后恢复
    func fitPastureForPanels() {
        guard let w = pastureWindow else { return }
        let need = g.settingsOpen || g.rulesOpen || g.awayOpen || g.mainOpen || g.tutorialStep != nil || g.alertsOpen
        if need, pastureBaseFrame == nil, w.frame.width < PastureSize.roomW || w.frame.height < PastureSize.roomH {
            let old = w.frame
            let scr = (w.screen ?? NSScreen.main)?.visibleFrame ?? old
            var r = old
            r.size.width = min(scr.width - 10, max(old.width, PastureSize.roomW))
            r.size.height = min(scr.height - 10, max(old.height, PastureSize.roomH))
            r.origin.x = min(max(scr.minX + 5, old.minX), scr.maxX - 5 - r.width)
            r.origin.y = min(max(scr.minY + 5, old.minY), scr.maxY - 5 - r.height)
            pastureBaseFrame = old
            setPastureFrame(r)
        } else if !need, let b = pastureBaseFrame {
            pastureBaseFrame = nil
            setPastureFrame(b)
        }
    }

    /// 推荐的位置：屏幕底部，宽一点、矮一点
    func recommendedRect() -> NSRect {
        let v = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let w = min(v.width - 40, max(PastureSize.recW, v.width * 0.8))
        let h = min(v.height - 40, max(PastureSize.recH, min(340, v.height * 0.32)))
        return NSRect(x: v.midX - w / 2, y: v.minY + 20, width: w, height: h)
    }

    /// 启动时：还没圈过地就先引导圈地；圈完再开始新手引导
    func launchAreaGuide(tutorialAfter: Bool) {
        tutorialAfterArea = tutorialAfter
        startSelection(firstRun: true)
    }

    @objc func startSelectionMenu() {
        guard !aiBlocked() else { return }
        startSelection(firstRun: false)
    }

    // MARK: 😴 走开 10 分钟自动暂停
    func checkIdlePause(_ idle: Double) {
        let on = g.s.autoPauseIdle && !g.aiControl && !g.paused
        if on && idle >= PastureSize.idlePause && !g.lockReasons.contains("idle") {
            g.lock("idle")
            g.diary(lz("😴 10 分钟没碰电脑，游戏自动暂停"))
        } else if g.lockReasons.contains("idle") && (idle < 3 || !on) {
            g.unlock("idle")
        }
    }
}
