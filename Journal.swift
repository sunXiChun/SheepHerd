// 放羊 · 第 9 轮：人生日记
// 📖 人生日记 · 💡 感悟集（10/20/30/40 条有奖励）· 📅 今日账单（每天 18:00）· 🔟 十年复盘（选下一个十年的方向）
import Cocoa

enum Journal {
    static let insightGoal = 40
    static let marks = [10, 20, 30, 40]
    static let summaryHour = 18
    static let minPlay: Double = 300
    static let focusNames = [lz("还没定"), lz("🛡 稳字当头"), lz("🚀 放手一搏"), lz("❤️ 多陪家人")]
    static let focusEffects = ["", lz("保险费 −20%"), lz("产业收益 +5%"), lz("幸福 +5")]
    static let reviewKeys = [lz("梦想"), lz("财务自由"), lz("快车道"), lz("破产"), lz("买下"), lz("贱卖"), lz("借了"), lz("进入"), lz("成家"), lz("嘎查长"),
                             lz("暴跌"), lz("暴涨"), lz("羊瘟"), lz("白灾"), lz("火灾"), lz("旱灾"), lz("跑路"), lz("赢回"), lz("冻死"), lz("住进了医院")]
    static let badWords = [lz("破产"), lz("贱卖"), lz("死了"), lz("冻死"), lz("跑路"), lz("没了"), lz("罚"), lz("违约"), lz("暴跌"), lz("叼走"), lz("医院"), lz("挨饿")]
    static let goodWords = [lz("梦想"), lz("财务自由"), lz("快车道"), lz("成家"), lz("买下"), lz("实现"), lz("赢回"), lz("翻倍"), lz("分到"), lz("感悟")]
}

extension Game {
    // MARK: 工具
    func todayKey() -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func dayLabel(_ key: String) -> String {
        let p = key.split(separator: "-")
        guard p.count == 3, let m = Int(p[1]), let d = Int(p[2]) else { return lz("今天") }
        return lz("{0}月{1}日", m, d)
    }

    func signed(_ n: Int) -> String { (n >= 0 ? "+" : "") + fmt(n) }
    var nextReviewAge: Int { s.reviewAge + 10 }
    var nextInsightMark: Int? { Journal.marks.first { $0 > s.insightMark } }
    var focusName: String { Journal.focusNames[min(3, max(0, s.focus))] }
    var focusEffect: String { Journal.focusEffects[min(3, max(0, s.focus))] }

    // MARK: 每帧
    func tickJournal(_ dt: Double) {
        let key = todayKey()
        if s.dayKey != key {
            if s.journalIntro && !s.dayKey.isEmpty && !s.daySummaryShown && s.dayPlay >= Journal.minPlay {
                showDailySummary(late: true)
            }
            startDay(key)
        }
        s.dayPlay += dt
        if s.stageIntro && !s.journalIntro && introReady(8) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.journalIntro = true
            if s.diaryTotal < s.diary.count { s.diaryTotal = s.diary.count }
            snapshotReview()
            queueChoice(journalIntroCard(), after: 3)
            return
        }
        guard s.journalIntro else { return }
        let hour = Calendar.current.component(.hour, from: Date())
        if hour >= Journal.summaryHour && !s.daySummaryShown && s.dayPlay >= Journal.minPlay
            && choice == nil && choiceQueue.isEmpty && !wolfActive && tutorialStep == nil {
            showDailySummary(late: false)
        }
        if !s.retired && age >= nextReviewAge && choice == nil && choiceQueue.isEmpty && !wolfActive && tutorialStep == nil {
            queueChoice(decadeCard(), after: 1)
        }
        if let m = nextInsightMark, s.insights.count >= m, Date().timeIntervalSince(bannerBorn) > bannerLife + 0.5 {
            rewardInsights(m)
        }
    }

    func startDay(_ key: String) {
        s.dayKey = key
        s.dayIncome = 0
        s.dayExpense = 0
        s.dayBill = 0
        s.dayChoices = 0
        s.dayPlay = 0
        s.daySummaryShown = false
        rebaseDay()
    }

    func rebaseDay() {
        s.dayStartWealth = wealth
        s.dayStartInsights = s.insights.count
        s.dayStartSold = s.sold
        s.dayStartDriven = s.wolvesDriven
        s.dayStartAge = age
    }

    // MARK: 📅 今日账单
    func showDailySummary(late: Bool) {
        s.daySummaryShown = true
        let label = dayLabel(s.dayKey)
        let inc = s.dayIncome
        let exp = s.dayExpense + Int(s.dayBill.rounded())
        let dw = wealth - s.dayStartWealth
        let newCount = max(0, s.insights.count - s.dayStartInsights)
        let newIns = Array(s.insights.suffix(newCount))
        let years = max(0, age - s.dayStartAge)
        let sold = max(0, s.sold - s.dayStartSold)
        let driven = max(0, s.wolvesDriven - s.dayStartDriven)
        let mins = Int(s.dayPlay / 60)
        let key = s.dayKey
        let mk = { lz("{0}：收入 +{1} · 支出 -{2} · 净资产 {3}", self.dayLabel(key), fmt(inc), fmt(exp), self.signed(dw)) }
        s.dailyLog.append(lzMulti(mk))
        if s.dailyLog.count > 30 { s.dailyLog.removeFirst(s.dailyLog.count - 30) }
        diary("📅 " + mk())
        let tip: String
        if let t = newIns.last {
            tip = lz("今天学到的：") + lzX(t)
        } else if let t = s.insights.randomElement() {
            tip = lz("翻出一条旧感悟：") + lzX(t)
        } else {
            tip = lz("今天也认真放羊了。")
        }
        var verdict = dw > 0 ? lz("今天的你，比早上富有一点。") : (dw < 0 ? lz("今天亏了一些，明天再来。") : lz("今天不赚不亏。"))
        if inc > 0 && exp > inc { verdict = lz("今天花的比赚的多，去账本里看看钱去哪了。") }
        let body = lz("今天放了 {0} 分钟羊，人生走过了 {1} 年。\n", mins, years)
            + lz("💰 收入 +{0} · 支出 -{1} · 净资产 {2}\n", fmt(inc), fmt(exp), signed(dw))
            + lz("🐑 卖羊 {0} 只 · 🐺 赶狼 {1} 次 · 🎴 抉择 {2} 次 · 💡 新感悟 {3} 条\n", sold, driven, s.dayChoices, newCount)
            + verdict + "\n💡 " + tip
        onNotify?(lz("📅 {0}账单：净资产 {1}", late ? lz("昨天") : lz("今日"), signed(dw)), lz("收入 +{0} · 支出 -{1}", inc, exp))
        queueChoice(Choice(icon: "📅", title: late ? lz("昨天的账单 · {0}", label) : lz("今日账单 · {0}", label), body: body, options: [
            opt(lzk("📖 翻翻日记"), lz("回头看看"), lz("📖 日记翻开了"), "") { [weak self] in self?.onOpenJournal?() },
            opt(lzk("👋 下班了"), lz("明天接着放羊"), lz("👋 辛苦了，明天见"), ""),
        ]), after: late ? 2 : 0.5)
        save()
    }

    // MARK: 🔟 十年复盘
    func snapshotReview() {
        s.reviewAge = age
        s.reviewWealth = wealth
        s.reviewEarned = s.totalEarned
        s.reviewLost = s.totalLost
        s.reviewSold = s.sold
        s.reviewBorn = s.born
        s.reviewInsights = s.insights.count
        s.reviewDiaryTotal = s.diaryTotal
    }

    func decadeCard() -> Choice {
        let from = s.reviewAge, to = age
        let w0 = s.reviewWealth, w1 = wealth
        let dw = w1 - w0
        let earned = max(0, s.totalEarned - s.reviewEarned)
        let lost = max(0, s.totalLost - s.reviewLost)
        let sold = max(0, s.sold - s.reviewSold)
        let born = max(0, s.born - s.reviewBorn)
        let ins = max(0, s.insights.count - s.reviewInsights)
        let n = min(s.diary.count, max(0, s.diaryTotal - s.reviewDiaryTotal))
        let recent = Array(s.diary.suffix(n))
        let hl = recent.filter { e in Journal.reviewKeys.contains { e.contains($0) } }.suffix(3).map(lzShow)
        var body = lz("从 {0} 岁到 {1} 岁这 {2} 年：\n", from, to, to - from)
            + lz("💰 净资产 {0} → {1}（{2}）\n", fmt(w0), fmt(w1), signed(dw))
            + lz("赚了 {0} · 损失 {1} · 卖羊 {2} 只 · 新生小羊 {3} 只 · 新感悟 {4} 条", fmt(earned), fmt(lost), sold, born, ins)
        if !hl.isEmpty {
            let items = hl.map { $0.components(separatedBy: " · ").dropFirst().joined(separator: " · ") }
            body += lz("\n这些年记得的事：") + items.joined(separator: lz("；"))
        }
        body += "\n" + (dw >= 0 ? lz("这十年，你往前走了。") : lz("这十年，不容易。")) + lz("下一个十年，你想怎么过？（现在：{0}）", focusName)
        let line = { lz("{0}–{1} 岁：净资产 {2}", from, to, self.signed(dw)) }
        let bold = stage == .old ? lz("人生能有几回搏。") : lz("趁还年轻，多试几次。")
        return Choice(icon: "🔟", title: lzk("十年复盘 · {0} 岁", to), body: body, options: [
            opt(lzk("🛡 稳字当头"), lz("保险费 −20%"), lz("🛡 接下来十年，稳一点"), lz("慢慢变富，才不会突然变穷。")) { [weak self] in
                self?.finishReview(1, line)
            },
            opt(lzk("🚀 放手一搏"), lz("产业收益 +5%"), lz("🚀 接下来十年，拼一把"), bold) { [weak self] in
                self?.finishReview(2, line)
            },
            opt(lzk("❤️ 多陪家人"), lz("幸福 +5"), lz("❤️ 接下来十年，多陪陪家人"), lz("陪伴，是最长情的告白。")) { [weak self] in
                self?.finishReview(3, line)
            },
        ])
    }

    func finishReview(_ k: Int, _ line: @escaping () -> String) {
        s.focus = k
        let fn = focusName
        s.reviewLog.append(lzMulti { line() + lz(" · 方向：") + lzv(fn) })
        if s.reviewLog.count > 10 { s.reviewLog.removeFirst(s.reviewLog.count - 10) }
        diary(lz("🔟 十年复盘：") + line() + lz("，下一个十年") + lzv(fn))
        snapshotReview()
    }

    // MARK: 💡 感悟集奖励
    func rewardInsights(_ m: Int) {
        s.insightMark = m
        let reward = 3 * m * lvK
        payIn(reward)
        adjRep(3)
        let full = m >= Journal.insightGoal
        let next = nextInsightMark ?? m
        banner(lz("📖 人生感悟集收集到 {0} 条！\n奖励 {1}💰 · ⭐ +3", m, fmt(reward))
               + (full ? lz("\n🏅 集齐 {0} 条：你把日子过成了一本书", m) : lz("\n下一个目标：{0} 条", next)), 5)
        confetti()
        sfx("Hero", 0.4)
        diary(lz("📖 收集到第 {0} 条感悟", m))
        save()
    }

    // MARK: 介绍
    func journalIntroCard() -> Choice {
        Choice(icon: "📖", title: lzk("新玩法：人生日记"),
               body: lz("你做过的选择、遇到的事，都写进了 📖 人生日记；学到的道理收进 💡 感悟集，收集到 10 / 20 / 30 / 40 条各有奖励。\n")
                   + lz("每天 18:00 会出一张 📅 今日账单：今天赚了多少、花了多少、学到了什么。每过 10 年还有一次 🔟 十年复盘：回头看看，再决定下一个十年怎么过。\n")
                   + lz("你已经收集了 {0} 条感悟。", s.insights.count),
               options: [
                opt(lzk("📖 翻开日记"), lz("看看这些年"), lz("📖 日记翻开了"), lz("回头看，才知道自己走了多远。")) { [weak self] in self?.onOpenJournal?() },
                opt(lzk("👍 知道了"), lz("接着放羊"), lz("👍 日记会一直记着"), lz("回头看，才知道自己走了多远。")),
               ])
    }

    var journalRulesText: String {
        [
            lz("📖 人生日记：买卖、抉择、天灾、成家、破产……人生里的大事都会自动记下来（最多 300 条），在「📖 日记」页翻看。"),
            lz("• 💡 感悟集：抉择、揭晓、交易都可能学到一句感悟。收集到 10 / 20 / 30 / 40 条各有奖励（金币 + ⭐3），开始新的一生也会保留"),
            lz("• 📅 今日账单：每天 {0}:00 以后（当天放羊满 5 分钟）出一张，写着今天的收入、支出、净资产变化和今天学到的感悟。当天没看到，第二天打开会补上昨天的", Journal.summaryHour),
            lz("• 🔟 十年复盘：每过 10 年回顾一次净资产变化、赚了多少亏了多少、这些年的大事，再选下一个十年的方向：🛡 稳字当头（保险费 −20%）· 🚀 放手一搏（产业收益 +5%）· ❤️ 多陪家人（幸福 +5）"),
            lz("现在：感悟 {0} 条 · 下一次复盘 {1} 岁 · 方向 {2}", s.insights.count, nextReviewAge, focusName),
        ].joined(separator: "\n")
    }
}

// MARK: - 财富庄园窗口：📖 日记页
extension WealthView {
    func handleJournalClick(_ g: Game, _ p: NSPoint) -> Bool {
        guard tab == 8, let h = journalHits.first(where: { $0.0.contains(p) }) else { return false }
        switch h.1 {
        case "dprev": journalPage = max(0, journalPage - 1)
        case "dnext": journalPage += 1
        case "iprev": insightPage = max(0, insightPage - 1)
        case "inext": insightPage += 1
        default: break
        }
        g.sfx("Tink", 0.2)
        return true
    }

    /// 单行文字，放不下就截断成「…」
    func line1(_ s: String, _ r: NSRect, _ size: CGFloat, _ color: NSColor, weight: NSFont.Weight = .semibold, right: Bool = false) {
        let ps = NSMutableParagraphStyle()
        ps.lineBreakMode = .byTruncatingTail
        ps.alignment = right ? .right : .left
        gameAttributedText(s, attributes: [
            .font: gameFont(size, weight), .foregroundColor: color, .paragraphStyle: ps,
        ]).draw(in: r)
    }

    func drawJournal(_ g: Game, _ r: NSRect, t: CGFloat) {
        journalHits = []
        let gap: CGFloat = 14
        let lw = (r.width - gap) * 0.54
        let rx = r.minX + lw + gap, rw = r.width - lw - gap
        let ih = r.height * 0.56
        drawDiaryCard(g, NSRect(x: r.minX, y: r.minY, width: lw, height: r.height))
        drawInsightCard(g, NSRect(x: rx, y: r.maxY - ih, width: rw, height: ih))
        drawReviewCard(g, NSRect(x: rx, y: r.minY, width: rw, height: r.height - ih - 12))
        drawToast(g)
    }

    func pager(_ r: NSRect, page: Int, pages: Int, prev: String, next: String) {
        let bw: CGFloat = 64
        let pr = NSRect(x: r.minX, y: r.minY, width: bw, height: r.height)
        let nr = NSRect(x: r.maxX - bw, y: r.minY, width: bw, height: r.height)
        bizButton(pr, lz("◀ 较新"), enabled: page > 0, style: 1)
        if page > 0 { journalHits.append((pr, prev)) }
        bizButton(nr, lz("较早 ▶"), enabled: page < pages - 1, style: 1)
        if page < pages - 1 { journalHits.append((nr, next)) }
        drawText("\(page + 1) / \(max(1, pages))", center: NSPoint(x: r.midX, y: r.midY), size: 10.5,
                 color: NSColor(white: 1, alpha: 0.6), weight: .bold)
    }

    func drawDiaryCard(_ g: Game, _ r: NSRect) {
        card(r, lz("📖 人生日记"))
        let dim = NSColor(white: 1, alpha: 0.55)
        txt(lz("记下了 {0} 件事 · 第 {1} 世", fmt(max(g.s.diaryTotal, g.s.diary.count)), g.s.lives.count + 1), r.maxX - 14, r.maxY - 21, 10.5, dim,
            weight: .bold, right: true)
        let entries = g.s.diary.reversed().map(lzShow)
        guard !entries.isEmpty else {
            drawText(lz("还没有故事。去放羊吧"), center: NSPoint(x: r.midX, y: r.midY), size: 12, color: dim, weight: .semibold)
            return
        }
        let rowH: CGFloat = 19
        let top = r.maxY - 40, bottom = r.minY + 42
        let per = max(1, Int((top - bottom) / rowH))
        let pages = (entries.count + per - 1) / per
        if journalPage >= pages { journalPage = pages - 1 }
        var y = top - rowH
        var lastAge = ""
        for e in entries.dropFirst(journalPage * per).prefix(per) {
            let parts = e.components(separatedBy: " · ")
            let ageStr = parts.count > 1 ? parts[0] : ""
            let body = parts.count > 1 ? parts.dropFirst().joined(separator: " · ") : e
            if ageStr != lastAge {
                txt(ageStr, r.minX + 14, y + 4, 10.5, gold, weight: .heavy)
                lastAge = ageStr
            }
            var col = NSColor(white: 1, alpha: 0.8)
            if Journal.badWords.contains(where: { body.contains($0) }) {
                col = rgb(1, 0.62, 0.52)
            } else if Journal.goodWords.contains(where: { body.contains($0) }) {
                col = rgb(1, 0.86, 0.45)
            }
            line1(body, NSRect(x: r.minX + 62, y: y, width: r.width - 76, height: rowH), 11, col)
            y -= rowH
        }
        pager(NSRect(x: r.minX + 14, y: r.minY + 10, width: r.width - 28, height: 24), page: journalPage, pages: pages,
              prev: "dprev", next: "dnext")
    }

    func drawInsightCard(_ g: Game, _ r: NSRect) {
        card(r, lz("💡 感悟集"))
        let n = g.s.insights.count, goal = Journal.insightGoal
        let dim = NSColor(white: 1, alpha: 0.55)
        txt("\(n) / \(goal)", r.maxX - 14, r.maxY - 22, 12, gold, weight: .heavy, right: true, mono: true)
        let bar = NSRect(x: r.minX + 14, y: r.maxY - 44, width: r.width - 28, height: 8)
        lifeMeter(bar, min(100, Double(n) / Double(goal) * 100), rgb(1, 0.9, 0.45), rgb(0.95, 0.6, 0.15))
        for m in Journal.marks {
            let x = bar.minX + bar.width * CGFloat(m) / CGFloat(goal)
            (n >= m ? gold : NSColor(white: 1, alpha: 0.4)).setFill()
            NSRect(x: x - 1, y: bar.minY - 3, width: 2, height: bar.height + 6).fill()
        }
        let nextText = g.nextInsightMark.map { lz("再收集 {0} 条，奖励 {1}💰 · ⭐ +3", max(0, $0 - n), fmt(3 * $0 * g.lvK)) } ?? lz("🏅 已经集齐，你把日子过成了一本书")
        txt(nextText, r.minX + 14, r.maxY - 64, 10, dim, weight: .semibold)
        let list = Array(g.s.insights.reversed())
        guard !list.isEmpty else {
            drawText(lz("还没有感悟。做出选择，等待结果"), center: NSPoint(x: r.midX, y: r.midY - 20), size: 11.5, color: dim, weight: .semibold)
            return
        }
        let rowH: CGFloat = 18
        let top = r.maxY - 72, bottom = r.minY + 40
        let per = max(1, Int((top - bottom) / rowH))
        let pages = (list.count + per - 1) / per
        if insightPage >= pages { insightPage = pages - 1 }
        var y = top - rowH
        for ins in list.dropFirst(insightPage * per).prefix(per) {
            let a = g.s.insightAt[ins].map { lz("{0}岁", $0) } ?? ""
            line1("💡 " + lzX(ins), NSRect(x: r.minX + 14, y: y, width: r.width - 70, height: rowH), 11, NSColor(white: 1, alpha: 0.85))
            txt(a, r.maxX - 14, y + 3, 10, dim, weight: .semibold, right: true)
            y -= rowH
        }
        pager(NSRect(x: r.minX + 14, y: r.minY + 8, width: r.width - 28, height: 24), page: insightPage, pages: pages,
              prev: "iprev", next: "inext")
    }

    func drawReviewCard(_ g: Game, _ r: NSRect) {
        card(r, lz("📅 账单与复盘"))
        let x = r.minX + 14, w = r.width - 28
        let dim = NSColor(white: 1, alpha: 0.55)
        var y = r.maxY - 48
        let exp = g.s.dayExpense + Int(g.s.dayBill.rounded())
        line1(lz("今天：收入 +{0} · 支出 -{1} · 已放羊 {2} 分钟", fmt(g.s.dayIncome), fmt(exp), Int(g.s.dayPlay / 60)),
              NSRect(x: x, y: y, width: w, height: 17), 11.5, .white, weight: .bold)
        y -= 17
        line1(g.s.daySummaryShown ? lz("✓ 今日账单已经出过了") : lz("每天 {0}:00 以后出今日账单（当天放羊满 5 分钟）", Journal.summaryHour),
              NSRect(x: x, y: y, width: w, height: 15), 10, dim)
        y -= 21
        let focus = g.focusEffect.isEmpty ? g.focusName : lz("{0}（{1}）", g.focusName, g.focusEffect)
        line1(lz("🔟 下一次十年复盘：{0} 岁 · 方向：{1}", g.nextReviewAge, focus), NSRect(x: x, y: y, width: w, height: 16), 10.5, gold, weight: .bold)
        y -= 20
        let logs = g.s.reviewLog.suffix(3).reversed().map { "🔟 " + lzShow($0) } + g.s.dailyLog.suffix(8).reversed().map { "📅 " + lzShow($0) }
        if logs.isEmpty {
            line1(lz("第一张今日账单和十年复盘出来后，会记在这里"), NSRect(x: x, y: y, width: w, height: 15), 10.5, dim)
            return
        }
        for l in logs {
            if y < r.minY + 6 { break }
            line1(l, NSRect(x: x, y: y, width: w, height: 15), 10.5, NSColor(white: 1, alpha: 0.75))
            y -= 15
        }
    }
}
