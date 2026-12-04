// 放羊 · 第 4 轮：银行与杠杆
// 草原信用社（额度 = 净资产一半）· 钱庄高利贷 · 利息进账单 · 到期还本 · 违约 · 破产重来 · 急用钱时的抉择
import Cocoa

struct Loan: Codable {
    var kind: Int          // 0 = 信用社，1 = 钱庄
    var principal: Int
    var rate: Double       // 年息（游戏里 1 年 = 1 小时，所以也是每小时的利率）
    var due: Int           // 第几年结算时到期
    var startAge: Int
}

enum Bank {
    static let baseRate = 0.06
    static let defaultPenaltyRate = 0.02     // 每违约一次，信用社利率 +2%
    static let maxRate = 0.16
    static let term = 5
    static let limitRatio = 0.5              // 额度 = 净资产 × 50%
    static let sharkRate = 0.30
    static let sharkTerm = 2
    static let sharkPerLevel = 300
    static let maxLoans = 8
    static let restartCoins = 30
    static let names = [lz("🏦 信用社"), lz("💀 钱庄老马")]
}

extension Game {
    // MARK: 额度与利息
    var bankDebt: Int { s.loans.filter { $0.kind == 0 }.reduce(0) { $0 + $1.principal } }
    var sharkDebt: Int { s.loans.filter { $0.kind == 1 }.reduce(0) { $0 + $1.principal } }
    var totalDebt: Int { bankDebt + sharkDebt }
    var bankRate: Double { max(0.03, min(Bank.maxRate, Bank.baseRate + Bank.defaultPenaltyRate * Double(s.defaults) + repRateAdj)) }
    var bankLimit: Int { max(0, Int(Double(max(0, wealth)) * Bank.limitRatio)) }
    var bankAvailable: Int { max(0, (bankLimit - bankDebt) / 10 * 10) }
    var sharkLimit: Int { Bank.sharkPerLevel * (levelIndex + 1) }
    var sharkAvailable: Int { max(0, (sharkLimit - sharkDebt) / 10 * 10) }
    var interestPerHour: Double { s.loans.reduce(0) { $0 + Double($1.principal) * $1.rate } }
    /// 今年结算时要还的本金
    var principalDueNow: Int { s.loans.filter { $0.due <= s.year }.reduce(0) { $0 + $1.principal } }
    /// 资产总额（不扣负债）
    var grossAssets: Int { max(0, s.coins) + herdValue + bizValue + propertyValue }
    var debtRatio: Double { grossAssets <= 0 ? (totalDebt > 0 ? 1 : 0) : Double(totalDebt) / Double(grossAssets) }

    var bankTip: String {
        totalDebt > 0
            ? lz("🏦 负债 {0}💰 · 利息 -{1}/时", fmt(totalDebt), rateStr(interestPerHour)) + (principalDueNow > 0 ? lz(" · ⚠️ 今年到期 {0}", fmt(principalDueNow)) : "") + lz(" · 点开银行")
            : lz("🏦 无负债 · 信用社可借 {0}💰（年息 {1}%）· 点开银行", fmt(bankAvailable), Market.pct(bankRate))
    }

    // MARK: 每帧
    func tickBank(_ dt: Double) {
        if s.bizIntro && !s.bankIntro && introReady(3) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.bankIntro = true
            queueChoice(bankIntroCard(), after: 3)
        }
    }

    // MARK: 借钱 / 还钱
    func bankAction(_ a: String) {
        let parts = a.split(separator: ":").map(String.init)
        guard parts.count >= 2 else { return }
        switch parts[0] {
        case "borrow":
            guard parts.count >= 3, let kind = Int(parts[1]), let amt = Int(parts[2]) else { return }
            borrow(kind, amt == -1 ? (kind == 0 ? bankAvailable : sharkAvailable) : amt)
        case "repay":
            guard parts.count >= 3, let i = Int(parts[1]), let amt = Int(parts[2]) else { return }
            repay(i, amt)
        default:
            break
        }
        save()
    }

    @discardableResult
    func borrow(_ kind: Int, _ amtIn: Int, quiet: Bool = false) -> Bool {
        let avail = kind == 0 ? bankAvailable : sharkAvailable
        let amt = min(amtIn, avail)
        guard amt >= 10 else {
            say(kind == 0 ? lz("🏦 信用社额度不够：最多借净资产的一半") : lz("💀 老马说：再借就不给了"))
            sfx("Funk", 0.25)
            return false
        }
        guard s.loans.count < Bank.maxLoans else { say(lz("贷款笔数太多了，先还掉一些")); sfx("Funk", 0.25); return false }
        let first = s.loans.isEmpty && s.everBorrowed == 0
        let rate = kind == 0 ? bankRate : Bank.sharkRate
        let term = kind == 0 ? Bank.term : Bank.sharkTerm
        s.loans.append(Loan(kind: kind, principal: amt, rate: rate, due: s.year + term, startAge: age))
        s.coins += amt
        s.everBorrowed += amt
        let (tx, ty) = coinTarget
        float("+\(fmt(amt))💰", tx, ty - 30, .systemYellow, 14)
        coinsFly(from: W / 2, H / 2, n: 6)
        diary(lz("向{0}借了 {1}💰，年息 {2}%，{3} 岁到期", Bank.names[kind], fmt(amt), Market.pct(rate), age + term))
        if !quiet {
            var msg = lz("{0} 借到 {1}💰\n年息 {2}% · 每小时利息 {3} · {4} 岁还本", Bank.names[kind], fmt(amt), Market.pct(rate), rateStr(Double(amt) * rate), age + term)
            let tip = kind == 1 ? lz("急用钱时借的钱，最贵。") : (first ? lz("杠杆让你赢得更快，也输得更快。") : "")
            if !tip.isEmpty {
                let isNew = learn(tip)
                msg += "\n💡 \(tip)" + (isNew ? lz("（新感悟）") : "")
            }
            banner(msg, 5)
        }
        sfx(kind == 1 ? "Basso" : "Purr", 0.3)
        return true
    }

    func repay(_ i: Int, _ amtIn: Int) {
        guard s.loans.indices.contains(i) else { return }
        let want = amtIn == -1 ? s.loans[i].principal : min(amtIn, s.loans[i].principal)
        let pay = min(want, max(0, s.coins))
        guard pay > 0 else { say(lz("现金不够还款")); sfx("Funk", 0.25); return }
        let kind = s.loans[i].kind
        s.coins -= pay
        s.loans[i].principal -= pay
        if s.loans[i].principal <= 0 { s.loans.remove(at: i) }
        diary(lz("还给{0} {1}💰", Bank.names[kind], fmt(pay)))
        if s.loans.isEmpty {
            let tip = lz("无债一身轻。")
            let isNew = learn(tip)
            banner(lz("🎉 贷款全部还清了！\n💡 {0}", tip) + (isNew ? lz("（新感悟）") : ""), 4)
            sfx("Hero", 0.4)
        } else {
            say(lz("还款 {0}💰 · 还欠 {1}💰", fmt(pay), fmt(totalDebt)), 5)
            sfx("Pop", 0.3)
        }
    }

    // MARK: 年终结算用
    /// 取出今年到期的本金（从贷款列表里移除）
    func takeDuePrincipal() -> (Int, Bool) {
        let due = s.loans.filter { $0.due <= s.year }
        guard !due.isEmpty else { return (0, false) }
        s.loans.removeAll { $0.due <= s.year }
        return (due.reduce(0) { $0 + $1.principal }, due.contains { $0.kind == 1 })
    }

    func noteDefault(shark: Bool) -> String {
        s.defaults += shark ? 2 : 1
        adjRep(-10)
        diary(lz("💔 贷款到期还不上，资产被拍卖（违约第 {0} 次）", s.defaults))
        let tip = lz("借钱时想着赚，到期时才想起还。")
        let isNew = learn(tip)
        return lz("\n💔 贷款到期还不上，资产被拍卖抵债；信用社利率涨到 {0}%", Market.pct(bankRate))
            + (isNew ? "\n💡 \(tip)" : "")
    }

    /// 资产卖光还欠钱：破产，从放羊娃重新开始
    func goBankrupt(_ debt: Int) -> String {
        s.bankruptcies += 1
        s.loans = []
        s.shares = 0
        s.shareCost = 0
        s.biz = [:]
        s.bizSpent = [:]
        bizAcc = [:]
        s.lifestyle = 0
        resetProperty()
        adjRep(-15)
        adjHappy(-20)
        s.lockLeft = 0
        s.lockQty = 0
        s.freedomMark = 0
        s.coins = Bank.restartCoins
        for i in 0..<2 { addLambAtGate(i) }
        diary(lz("💥 破产了：资产卖光还欠 {0}💰，只剩两只小羊（第 {1} 次）", fmt(debt), s.bankruptcies))
        onNotify?(lz("💥 破产了"), lz("资产卖光还欠 {0}💰。债务清零，只剩两只小羊和草棚", debt))
        queueChoice(bankruptCard(debt), after: 7)
        sfx("Sosumi", 0.5)
        return lz("\n💥 资产卖光还欠 {0}💰：破产了\n债务清零，只剩两只小羊和一间草棚", fmt(debt))
    }

    func bankruptCard(_ debt: Int) -> Choice {
        let n = s.bankruptcies
        let body = lz("资产卖光，还欠 {0}💰。信用社把账一笔勾销，你搬回草棚，只剩两只小羊和 {1}💰。\n", fmt(debt), Bank.restartCoins)
            + (n > 1 ? lz("这已经是第 {0} 次了。", n) : "") + lz("人生没有结束，你 {0} 岁，还来得及。", age)
        return Choice(icon: "💥", title: n > 1 ? lz("又一次跌到谷底") : lz("人生低谷"), body: body, options: [
            ChoiceOption(title: lzk("🐑 从头再来"), detail: lz("从两只小羊开始"), result: lz("🐑 你牵着两只小羊，重新出发"),
                         insight: lz("跌倒不可怕，可怕的是不知道为什么跌倒。"), apply: {}),
            ChoiceOption(title: lzk("📒 先复盘"), detail: lz("翻翻账本，看钱去哪了"), result: lz("📒 你翻开了账本"),
                         insight: lz("复盘一次失败，胜过侥幸一次成功。"), apply: { [weak self] in self?.onOpenLedger?() }),
        ])
    }

    // MARK: 急用钱：结算前 10 分钟现金不够
    func offerEmergencyLoan(need: Int) {
        guard emergencyYear != s.year, need > 0 else { return }
        emergencyYear = s.year
        let amt = (need + 9) / 10 * 10
        var opts: [ChoiceOption] = []
        if bankAvailable >= amt {
            let r = bankRate
            opts.append(ChoiceOption(title: lzk("🏦 找信用社借 {0}", fmt(amt)), detail: lz("年息 {0}% · {1} 岁还", Market.pct(r), age + Bank.term),
                                     result: lz("🏦 信用社借给你 {0}💰，账单够付了", fmt(amt)),
                                     insight: lz("借来的钱，也要算清还的那天。"),
                                     apply: { [weak self] in _ = self?.borrow(0, amt, quiet: true) }))
        }
        let sAmt = min(amt, sharkAvailable)
        if sAmt >= 10 {
            opts.append(ChoiceOption(title: lzk("💀 找老马借 {0}", fmt(sAmt)), detail: lz("年息 30% · {0} 岁还", age + Bank.sharkTerm) + (sAmt < amt ? lz(" · 还差一点") : ""),
                                     result: lz("💀 老马数了 {0}💰 给你：「到期不还，后果自负」", fmt(sAmt)),
                                     insight: lz("急用钱时借的钱，最贵。"),
                                     apply: { [weak self] in _ = self?.borrow(1, sAmt, quiet: true) }))
        }
        opts.append(ChoiceOption(title: lzk("🔨 不借了"), detail: lz("到时会被逼借高利贷，借不到才贱卖"), result: lz("🔨 你决定先不借钱，到时候再说"),
                                 insight: lz("宁可贱卖，也不背债：这也是一种底线。"),
                                 apply: { [weak self] in self?.diary(lz("账单不够付，决定不借钱")) }))
        let due = principalDueNow
        let body = lz("离年终结算不到 10 分钟，预计要付 {0}💰", fmt(Int(projectedBill.rounded()))) + (due > 0 ? lz("（含到期本金 {0}）", fmt(due)) : "")
            + lz("，你只有 {0}💰，还差 {1}💰。\n不够的话，会先被逼找老马借高利贷（年息 30%）；借不到，羊按市价 7 折贱卖，再不够就卖股票、产业；全卖光还不够，就破产。\n", fmt(s.coins), fmt(need))
            + lz("也可以先借一笔：今天的窟窿补上了，明年要多付利息。")
        let c = Choice(icon: "🆘", title: lzk("账单快到期，钱不够了"), body: body, options: opts)
        choiceQueue.insert((Date(), c), at: 0)
    }

    func bankIntroCard() -> Choice {
        Choice(icon: "🏦", title: lzk("新玩法：银行与杠杆"),
               body: lz("草原信用社开张了：最多借你净资产的一半，年息 {0}%，{1} 年后还本。利息每年进账单，本金到期一次还清。\n", Market.pct(bankRate), Bank.term)
                   + lz("产业一年大约能赚回本钱的 8%–14%，借钱买产业，赚的比利息多——前提是不遇上暴跌、不被逼着贱卖。\n")
                   + lz("到期还不上，资产拍卖抵债、利率上涨；全部卖光还不够，就破产，从两只小羊重新开始。钱庄老马也放贷，随借随有，年息 30%。"),
               options: [
                ChoiceOption(title: lzk("🏦 去银行看看"), detail: lz("看看能借多少"), result: lz("🏦 银行页打开了"),
                             insight: lz("杠杆是工具，不是胆量。"), apply: { [weak self] in self?.onOpenBank?() }),
                ChoiceOption(title: lzk("🙅 我不借钱"), detail: lz("慢一点，稳一点"), result: lz("🙅 你决定不碰杠杆"),
                             insight: lz("不借钱，走得慢，但睡得香。"), apply: {}),
               ])
    }

    var bankRulesText: String {
        [
            lz("• 🏦 信用社：最多借净资产（扣掉负债后）的 50%，年息 {0}%，{1} 年后一次还本。随时可以提前还，不收手续费", Market.pct(Bank.baseRate), Bank.term),
            lz("• 💀 钱庄老马：额度 {0} × 等级，年息 30%，{1} 年到期。来钱快，利息是信用社的 5 倍", Bank.sharkPerLevel, Bank.sharkTerm),
            lz("• 利息每小时记进账单（游戏里 1 年 = 1 小时），算在支出里：借得越多，现金流越差，离财务自由越远"),
            lz("• 到期那年的年终结算要连本金一起付。现金不够 → 贱卖羊 → 卖股票 → 卖产业；被逼拍卖就算违约，信用社利率 +2%（借老马违约算 2 次）"),
            lz("• 全部卖光还欠钱 → 破产：债务清零，搬回草棚，只剩 2 只小羊和 {0}💰（等级保留）", Bank.restartCoins),
            lz("• 结算前 10 分钟钱不够，会让你选：借信用社、借老马，还是到时候贱卖"),
            lz("• 财富值 = 净资产，借来的钱不算你的。负债率 = 负债 ÷ 资产，超过 50% 一次暴跌就可能被逼卖"),
            lz("现在：负债 {0}💰 · 可借 {1}💰 · 利息 {2}/时 · 违约 {3} 次 · 破产 {4} 次", fmt(totalDebt), fmt(bankAvailable), rateStr(interestPerHour), s.defaults, s.bankruptcies),
        ].joined(separator: "\n")
    }
}

// MARK: - 财富庄园窗口：🏦 银行页
extension WealthView {
    func handleBankClick(_ g: Game, _ p: NSPoint) -> Bool {
        guard tab == 4, let h = bankHits.first(where: { $0.0.contains(p) }) else { return false }
        g.bankAction(h.1)
        return true
    }

    func drawBank(_ g: Game, _ r: NSRect, t: CGFloat) {
        bankHits = []
        let gap: CGFloat = 14
        let lw = (r.width - gap) * 0.45
        let rx = r.minX + lw + gap, rw = r.width - lw - gap
        let bankH = r.height * 0.52
        let bankR = NSRect(x: r.minX, y: r.maxY - bankH, width: lw, height: bankH)
        let sharkR = NSRect(x: r.minX, y: r.minY, width: lw, height: r.height - bankH - 12)
        let loansH = r.height * 0.56
        let loansR = NSRect(x: rx, y: r.maxY - loansH, width: rw, height: loansH)
        let checkR = NSRect(x: rx, y: r.minY, width: rw, height: r.height - loansH - 12)
        drawCreditUnion(g, bankR)
        drawShark(g, sharkR)
        drawLoans(g, loansR)
        drawLeverage(g, checkR)
        drawToast(g)
    }

    private func borrowRow(_ g: Game, _ kind: Int, _ r: NSRect, _ amounts: [Int], _ avail: Int) {
        let gap: CGFloat = 8
        let n = CGFloat(amounts.count + 1)
        let bw = (r.width - gap * (n - 1)) / n
        for (i, a) in amounts.enumerated() {
            let br = NSRect(x: r.minX + CGFloat(i) * (bw + gap), y: r.minY, width: bw, height: r.height)
            let ok = avail >= a
            bizButton(br, lz("借 {0}", fmt(a)), enabled: ok, style: kind == 1 ? 2 : 0)
            if ok { bankHits.append((br, "borrow:\(kind):\(a)")) }
        }
        let br = NSRect(x: r.minX + CGFloat(amounts.count) * (bw + gap), y: r.minY, width: bw, height: r.height)
        let ok = avail >= 10
        bizButton(br, ok ? lz("借满 {0}", fmt(avail)) : lz("没额度"), enabled: ok, style: 1)
        if ok { bankHits.append((br, "borrow:\(kind):-1")) }
    }

    func drawCreditUnion(_ g: Game, _ r: NSRect) {
        card(r, lz("🏦 草原信用社"))
        let x = r.minX + 14
        let dim = NSColor(white: 1, alpha: 0.6)
        txt(lz("可借额度"), x, r.maxY - 52, 11, dim, weight: .semibold)
        txt(fmt(g.bankAvailable) + "💰", x, r.maxY - 82, 26, gold, weight: .heavy, mono: true)
        txt(lz("年息 {0}%", Market.pct(g.bankRate)), r.maxX - 14, r.maxY - 58, 15, g.s.defaults > 0 ? rgb(1, 0.6, 0.45) : .white,
            weight: .heavy, right: true)
        txt(lz("{0} 年后还本", Bank.term), r.maxX - 14, r.maxY - 78, 11, dim, weight: .semibold, right: true)
        let lines = [
            lz("额度 = 净资产 {0} × 50% = {1}，已借 {2}", fmt(max(0, g.wealth)), fmt(g.bankLimit), fmt(g.bankDebt)),
            g.s.defaults > 0 ? lz("⚠️ 违约过 {0} 次，利率上浮了 {1}%", g.s.defaults, g.s.defaults * 2) : lz("信用良好：按时还款，利率不变"),
            lz("借 1000 每小时利息 {0}；产业每小时大约赚回本钱的 8%–14%", rateStr(1000 * g.bankRate)),
        ]
        var y = r.maxY - 108
        for l in lines {
            txt(l, x, y, 10.5, l.hasPrefix("⚠️") ? rgb(1, 0.65, 0.4) : dim, weight: .semibold)
            y -= 17
        }
        borrowRow(g, 0, NSRect(x: x, y: r.minY + 12, width: r.width - 28, height: 30), [100, 500, 1000], g.bankAvailable)
    }

    func drawShark(_ g: Game, _ r: NSRect) {
        card(r, lz("💀 钱庄老马"))
        let x = r.minX + 14
        txt(lz("年息 30% · {0} 年到期 · 额度 {1}（已借 {2}）", Bank.sharkTerm, fmt(g.sharkLimit), fmt(g.sharkDebt)), x, r.maxY - 46, 11,
            rgb(1, 0.6, 0.5), weight: .bold)
        para(lz("「随借随有，不看你家底。」借 1000，一年利息 300，两年后连本带利一起来要。到期还不上，违约算 2 次。"),
             NSRect(x: x, y: r.minY + 50, width: r.width - 28, height: max(10, r.maxY - 56 - (r.minY + 50))), 10.5,
             NSColor(white: 1, alpha: 0.58))
        borrowRow(g, 1, NSRect(x: x, y: r.minY + 12, width: r.width - 28, height: 30), [200, 500], g.sharkAvailable)
    }

    func drawLoans(_ g: Game, _ r: NSRect) {
        card(r, lz("📋 我的贷款"))
        let red = rgb(1, 0.55, 0.45), dim = NSColor(white: 1, alpha: 0.6)
        if !g.s.loans.isEmpty {
            txt(lz("合计 {0}💰 · 利息 -{1}/时", fmt(g.totalDebt), rateStr(g.interestPerHour)), r.maxX - 14, r.maxY - 21, 11, red,
                weight: .bold, right: true)
        }
        guard !g.s.loans.isEmpty else {
            let seal = NSRect(x: r.midX - 18, y: r.midY - 5, width: 36, height: 36)
            iconButton("🕊", in: seal, accent: PastureUI.sage)
            drawText(lz("无债一身轻"), center: NSPoint(x: r.midX, y: r.midY - 20), size: 14, color: PastureUI.cream)
            let font = gameFont(10.5, .semibold)
            let note = fitLine(lz("借钱能让你更快买下产业，也能让你一夜回到草棚"), font, r.width - 28)
            inkText(note, center: NSPoint(x: r.midX, y: r.midY - 41), font: font, color: dim, outline: nil)
            return
        }
        let rowH = min(44, (r.height - 44) / CGFloat(max(4, g.s.loans.count)))
        var y = r.maxY - 40 - rowH
        for (i, l) in g.s.loans.enumerated() {
            let row = NSRect(x: r.minX + 10, y: y, width: r.width - 20, height: rowH - 4)
            let left = l.due - g.s.year
            let urgent = left <= 0
            let rp = NSBezierPath(roundedRect: row, xRadius: 8, yRadius: 8)
            (urgent ? rgb(0.6, 0.12, 0.1, 0.45) : NSColor(white: 1, alpha: l.kind == 1 ? 0.07 : 0.05)).setFill()
            rp.fill()
            let bw: CGFloat = 70
            let payAll = NSRect(x: row.maxX - 6 - bw, y: row.midY - 12, width: bw, height: 24)
            let pay100 = NSRect(x: payAll.minX - 6 - 54, y: row.midY - 12, width: 54, height: 24)
            let tx = row.minX + 8
            let textWidth = pay100.minX - tx - 8
            let name = Bank.names[l.kind]
            let dueText = urgent ? lz("⚠️ 今年到期") : lz("{0} 岁到期（还剩 {1} 年）", g.age + left, left)
            let nameW = hudText(name, x: tx, y: row.midY + 1, maxW: textWidth * 0.47, size: 11,
                                color: l.kind == 1 ? red : PastureUI.cream) { gameFont($0, .heavy) }
            hudText(dueText, x: tx + nameW + 8, y: row.midY + 1, maxW: textWidth - nameW - 8, size: 10.5,
                    color: urgent ? rgb(1, 0.7, 0.4) : dim) { gameFont($0, .bold) }
            hudText(lz("{0}💰 · 年息 {1}% · 利息 {2}/时", fmt(l.principal), Market.pct(l.rate), rateStr(Double(l.principal) * l.rate)),
                    x: tx, y: row.midY - 14, maxW: textWidth, size: 10, color: dim) { gameFont($0, .semibold) }
            let canAll = g.s.coins >= l.principal
            bizButton(payAll, lz("还清"), enabled: canAll, style: 0)
            if canAll { bankHits.append((payAll, "repay:\(i):-1")) }
            let can100 = g.s.coins >= min(100, l.principal) && l.principal > 100
            bizButton(pay100, lz("还 100"), enabled: can100, style: 1)
            if can100 { bankHits.append((pay100, "repay:\(i):100")) }
            y -= rowH
            if y < r.minY + 6 { break }
        }
    }

    func drawLeverage(_ g: Game, _ r: NSRect) {
        card(r, lz("⚖️ 杠杆体检"))
        let x = r.minX + 14
        let ratio = g.debtRatio
        let col = ratio < 0.3 ? rgb(0.55, 0.95, 0.45) : (ratio < 0.5 ? rgb(1, 0.78, 0.35) : rgb(1, 0.5, 0.42))
        txt(lz("负债率"), x, r.maxY - 50, 11, NSColor(white: 1, alpha: 0.6), weight: .semibold)
        txt("\(Market.pct(ratio))%", x, r.maxY - 78, 24, col, weight: .heavy, mono: true)
        let bar = NSRect(x: x + 90, y: r.maxY - 70, width: r.width - 28 - 90, height: 10)
        NSColor(white: 0, alpha: 0.45).setFill()
        NSBezierPath(roundedRect: bar, xRadius: 5, yRadius: 5).fill()
        if ratio > 0 {
            let f = NSRect(x: bar.minX, y: bar.minY, width: max(10, bar.width * CGFloat(min(1, ratio))), height: bar.height)
            col.setFill()
            NSBezierPath(roundedRect: f, xRadius: 5, yRadius: 5).fill()
        }
        for mark in [0.3, 0.5] {
            NSColor(white: 1, alpha: 0.5).setFill()
            NSRect(x: bar.minX + bar.width * CGFloat(mark), y: bar.minY - 3, width: 1, height: bar.height + 6).fill()
        }
        let interestShare = g.expensePerHour > 0 ? g.interestPerHour / g.expensePerHour : 0
        let due = g.principalDueNow
        var lines = [lz("资产 {0} · 负债 {1} · 净资产 {2}", fmt(g.grossAssets), fmt(g.totalDebt), fmt(g.wealth)),
                     lz("利息占支出 {0}%", Market.pct(interestShare)) + (due > 0 ? lz(" · ⚠️ 今年到期本金 {0}", fmt(due)) : "")]
        if ratio >= 0.5 {
            lines.append(lz("⚠️ 负债率超过 50%：一次暴跌、一次账单，就可能被逼着贱卖"))
        } else if ratio >= 0.3 {
            lines.append(lz("负债不低：记得给到期的本金留好现金"))
        } else if g.totalDebt > 0 {
            lines.append(lz("负债可控：借来的钱，要比利息赚得多才划算"))
        } else {
            lines.append(lz("没有负债。想加速，可以借钱买回报高于利息的产业"))
        }
        if g.s.bankruptcies > 0 || g.s.defaults > 0 {
            lines.append(lz("履历：违约 {0} 次 · 破产 {1} 次", g.s.defaults, g.s.bankruptcies))
        }
        var y = r.maxY - 100
        for l in lines {
            txt(l, x, y, 10.5, l.hasPrefix("⚠️") ? rgb(1, 0.65, 0.4) : NSColor(white: 1, alpha: 0.65), weight: .semibold)
            y -= 17
            if y < r.minY + 4 { break }
        }
    }
}
