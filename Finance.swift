// 放羊 · 第 1 轮：财务底座
// 生活开销 · 年终结算 · 现金流 · 财务自由进度 · 住处抉择 · 抉择卡片（后面几轮的机会卡也用它）
import Cocoa

// MARK: - 数值
enum Finance {
    /// 每个住处的生活费（💰/小时），下标 = 等级。住得越好越贵
    static let livingCost: [Double] = [12, 20, 35, 60, 100, 160, 250, 400]
    static let sheepUpkeep = 4.0            // 每只羊每小时的饲料和兽医
    static let inflation = 0.02             // 物价每年涨 2%：生活费、养羊、雇工都会慢慢变贵
    static let freeHands = 12               // 自己最多照看 12 只
    static let sheepPerWorker = 10          // 超出部分每 10 只雇 1 个人
    static let workerWage = 12.0
    static let yearLength: Double = 3600    // 人生时钟：游戏开着每 1 小时 = 1 年
    static let startAge = 18
    static let fireSale = 0.7               // 现金不够付账单时，羊按身价 7 折贱卖
}

/// 收支分类
enum Cat {
    static let wool = lz("✂️ 羊毛")
    static let sell = lz("💰 卖羊")
    static let bonus = lz("🎁 奖励")
    static let hay = lz("🌾 草料")
    static let theft = lz("🐁 被偷")
    static let biz = lz("🏪 产业")
    static let luck = lz("🎴 机会")
    static let claim = lz("🛡 理赔")
    static let rent = lz("🏠 租金")
    static let incomeOrder = [biz, rent, wool, sell, bonus, luck, claim]
}

struct LedgerEntry: Codable {
    var age: Int
    var income: Int
    var expense: Int
    var forcedSold: Int
    var debt: Int
}

func rateStr(_ v: Double) -> String {
    abs(v - v.rounded()) < 0.05 ? "\(Int(v.rounded()))" : String(format: "%.1f", v)
}

// MARK: - 抉择卡片
struct ChoiceOption {
    var title: String
    var detail: String
    var result: String
    var insight: String
    var apply: () -> Void
}

final class Choice {
    let icon: String
    let title: String
    let body: String
    let options: [ChoiceOption]

    init(icon: String, title: String, body: String, options: [ChoiceOption]) {
        self.icon = icon
        self.title = title
        self.body = body
        self.options = options
    }
}

// MARK: - 经济逻辑
extension Game {
    var age: Int { Finance.startAge + s.year }
    var homeIndex: Int { min(max(0, s.lifestyle), levels.count - 1) }
    var home: LevelInfo { levels[homeIndex] }
    /// 物价：18 岁时是 1，每过一年涨 2%
    var priceLevel: Double { pow(1 + Finance.inflation, Double(s.year) + s.yearElapsed / Finance.yearLength) }
    var livingCost: Double { Finance.livingCost[min(homeIndex, Finance.livingCost.count - 1)] * priceLevel }

    var workers: Int {
        let extra = s.sheep.count - Finance.freeHands
        return extra <= 0 ? 0 : (extra + Finance.sheepPerWorker - 1) / Finance.sheepPerWorker
    }

    /// 每小时支出明细
    var expenseRates: [(String, Double)] {
        [(lz("🏠 生活费"), livingCost),
         (lz("🐑 养羊"), Finance.sheepUpkeep * Double(s.sheep.count) * priceLevel),
         (lz("👷 雇工"), Finance.workerWage * Double(workers) * priceLevel),
         (lz("🏪 产业维护"), bizUpkeepPerHour),
         (lz("🏦 利息"), interestPerHour),
         (lz("🚗 养车"), s.carUpkeep),
         (lz("🛡 保险"), insurancePerHour),
         (lz("🔦 守护"), guardPerHour),
         (lz("🔑 房租"), homeRentCost),
         (lz("🏚 房车维护"), propertyUpkeep),
         (lz("👨‍👩‍👧 养家"), familyCost),
         (lz("💊 医疗"), medicalCost)]
    }

    var expensePerHour: Double { expenseRates.reduce(0) { $0 + $1.1 } }
    /// 被动收入（全年平均）：产业收益 + 股票分红
    var passivePerHour: Double { bizIncomePerHour(avg: true) + propertyIncome }
    var cashflowPerHour: Double { passivePerHour - expensePerHour }
    var freedom: Double { expensePerHour <= 0 ? 1 : min(1, passivePerHour / expensePerHour) }
    var billSoFar: Double { s.bill.values.reduce(0, +) }
    var paidSoFar: Int { s.paid.values.reduce(0, +) }
    var incomeSoFar: Int { s.income.values.reduce(0, +) }
    var yearLeft: Double { max(0, Finance.yearLength - s.yearElapsed) }
    var projectedBill: Double { billSoFar + expensePerHour * yearLeft / 3600 + Double(principalDueNow) }
    /// 现金够付几年开销（应急金）
    var runwayYears: Double { expensePerHour <= 0 ? 99 : max(0, Double(s.coins)) / expensePerHour }

    var financeTip: String {
        let cf = Int(cashflowPerHour.rounded())
        return lz("💸 现金流 {0}{1}/时 = 被动 +{2} − 支出 {3}", cf >= 0 ? "+" : "", cf, rateStr(passivePerHour), rateStr(expensePerHour))
            + lz(" · 本年已花 {0}💰 · ❤️{1} ⭐{2} · 点开看账本", Int(billSoFar.rounded()) + paidSoFar, Int(s.happy.rounded()), Int(s.rep.rounded()))
            + (alerts.first { $0.tab == 1 }.map { " · " + $0.icon + " " + $0.text } ?? "")
    }

    /// 收支分类在存档里统一存中文：切换语言后同一类不会被拆成两行
    func normalizeFinanceKeys() {
        func norm<V: AdditiveArithmetic>(_ d: [String: V]) -> [String: V] {
            var o: [String: V] = [:]
            for (k, v) in d { o[lzRaw(k), default: .zero] += v }
            return o
        }
        s.income = norm(s.income)
        s.paid = norm(s.paid)
        s.bill = norm(s.bill)
    }

    func recordIncome(_ n: Int, _ catIn: String) {
        guard n > 0 else { return }
        let cat = lzRaw(catIn)
        s.income[cat, default: 0] += n
        s.dayIncome += n
    }

    func recordPaid(_ n: Int, _ catIn: String) {
        guard n > 0 else { return }
        let cat = lzRaw(catIn)
        s.paid[cat, default: 0] += n
        s.dayExpense += n
    }

    @discardableResult
    func learn(_ insightIn: String) -> Bool {
        let insight = lzRaw(insightIn)   // 存档里统一存中文，显示时再翻译
        guard !insight.isEmpty, !s.insights.contains(insight) else { return false }
        s.insights.append(insight)
        s.insightAt[insight] = age
        return true
    }

    /// 写日记：三种语言各存一份，切换语言后也能正确显示
    func diary(_ text: @autoclosure () -> String) {
        let a = age
        s.diary.append(lzMulti { lz("{0}岁 · ", a) + text() })
        s.diaryTotal += 1
        if s.diary.count > 300 { s.diary.removeFirst(s.diary.count - 300) }
    }

    // MARK: 每帧
    func tickFinance(_ dt: Double) {
        if choice == nil, let k = choiceQueue.firstIndex(where: { $0.0 <= Date() }) {
            offer(choiceQueue.remove(at: k).1)
        }
        if !s.financeIntro && tutorialStep == nil && choice == nil { offerFinanceIntro() }

        if !financeKeysNormalized {
            financeKeysNormalized = true
            normalizeFinanceKeys()
        }
        for (k, v) in expenseRates where v > 0 {
            s.bill[lzRaw(k), default: 0] += v * dt / 3600
            s.dayBill += v * dt / 3600
        }
        s.yearElapsed += dt

        if !billWarned && yearLeft < 600 && Double(s.coins) < projectedBill {
            billWarned = true
            let need = Int(projectedBill.rounded()) - s.coins
            say(lz("📒 {0} 分钟后年终结算，现金还差 {1}💰，不够就要贱卖羊", Int(ceil(yearLeft / 60)), need), 10)
            onNotify?(lz("📒 账单快到期了"), lz("还差 {0}💰", need) + (principalDueNow > 0 ? lz("（含到期本金 {0}）", principalDueNow) : "")
                      + lz("。剪剪毛、卖只羊、借一笔，不然年终结算会按 7 折贱卖羊"))
            sfx("Funk", 0.3)
            offerEmergencyLoan(need: need)
        }
        if s.yearElapsed >= Finance.yearLength { settleYear() }
    }

    // MARK: 年终结算
    func settleYear() {
        let ageNow = age
        let billed = Int(billSoFar.rounded())
        let paid = paidSoFar
        let income = incomeSoFar
        s.coins -= billed
        let (principal, sharkDue) = takeDuePrincipal()
        s.coins -= principal

        // 现金不够：先被逼找钱庄老马借高利贷（年息 30%）；借不满，再卖最不值钱的大羊，没有大羊再卖最大的小羊
        let sharked = forcedSharkLoan()
        var forced = 0
        while s.coins < 0, let idx = fireSaleTarget() {
            let sh = s.sheep.remove(at: idx)
            motion[sh.id] = nil
            let cash = max(1, Int(Double(marketValue(sh)) * Finance.fireSale))
            s.coins += cash
            forced += 1
            noteGone(lz("🔨 年终现金不够，贱卖"))
            let (x, y) = pos(sh)
            leavers.append(Leaver(x: x, y: y, vx: (x < W / 2 ? -1 : 1) * 110, vy: 0, size: sheepSize(sh), emoji: "🐑",
                                  hop: true, life: 4))
            float(lz("🔨 贱卖 +{0}", cash), x, y + 22, .systemOrange, 13)
        }
        s.forcedSoldTotal += forced
        let soldAssets = fireSaleAssets()
        let debt = max(0, -s.coins)

        s.ledger.append(LedgerEntry(age: ageNow, income: income, expense: billed + paid, forcedSold: forced, debt: debt))
        if s.ledger.count > 60 { s.ledger.removeFirst(s.ledger.count - 60) }
        s.bill = [:]
        s.paid = [:]
        s.income = [:]
        s.yearElapsed = 0
        billWarned = false

        let net = income - billed - paid
        let (tx, ty) = coinTarget
        float("📒 -\(fmt(billed))💰", tx, ty - 30, .systemRed, 14)
        var msg = lz("📒 {0} 岁年终结算\n收入 +{1} · 支出 -{2} · 结余 {3}{4}", ageNow, fmt(income), fmt(billed + paid), net >= 0 ? "+" : "", fmt(net))
        if principal > 0 {
            msg += lz("\n🏦 还到期本金 -{0}", fmt(principal))
            diary(lz("还清到期贷款本金 {0}💰", fmt(principal)))
        }
        if sharked > 0 {
            msg += lz("\n💀 现金不够付账单，被逼找老马借了高利贷 {0}💰\n年息 30%，{1} 年后连本带利还，到期还不上会被拍卖", fmt(sharked), Bank.sharkTerm)
            let tip = lz("高利贷能救急，救不了穷。")
            if learn(tip) { msg += "\n💡 \(tip)" }
            sfx("Sosumi", 0.4)
        }
        if forced > 0 {
            msg += lz("\n🔨 现金不够，贱卖了 {0} 只羊", forced)
            diary(lz("现金不够付账，贱卖了 {0} 只羊", forced))
            let isNew = learn(lz("没有应急金，就只能贱卖资产。"))
            if isNew { msg += lz("\n💡 没有应急金，就只能贱卖资产。") }
            sfx("Sosumi", 0.4)
            onNotify?(lz("🔨 {0} 岁年终结算：贱卖了 {1} 只羊", ageNow, forced), lz("账单 {0}💰，现金不够，羊按 7 折卖掉了", billed))
        } else {
            sfx("Purr", 0.35)
        }
        if !soldAssets.isEmpty {
            msg += lz("\n🔨 还贱卖了：") + soldAssets.joined(separator: lz("、"))
            diary(lz("现金不够，贱卖了") + soldAssets.joined(separator: lz("、")))
            let tip = lz("资产被逼着卖，价格就由别人定。")
            if learn(tip) { msg += "\n💡 \(tip)" }
            sfx("Sosumi", 0.4)
        }
        if principal > 0 && (forced > 0 || !soldAssets.isEmpty || debt > 0) { msg += noteDefault(shark: sharkDue) }
        else if principal > 0 && sharkDue && sharked > 0 { msg += lz("\n🔁 旧的高利贷没钱还，只能借新的还旧的：越滚越大") }
        if debt > 0 { msg += goBankrupt(debt) }
        if net < 0 && forced == 0 && debt == 0 { msg += lz("\n这一年入不敷出，在吃老本") }
        s.year += 1   // 日记写完再长一岁
        banner(msg, sharked > 0 || forced > 0 ? 9 : 6)
        save()
    }

    func fireSaleTarget() -> Int? {
        let idxs = Array(s.sheep.indices)
        if let i = idxs.filter({ s.sheep[$0].isAdult }).min(by: { value(s.sheep[$0]) < value(s.sheep[$1]) }) { return i }
        return idxs.max(by: { s.sheep[$0].age < s.sheep[$1].age })
    }

    // MARK: 住处
    func setHome(_ i: Int) {
        let old = homeIndex
        s.lifestyle = min(max(0, i), levelIndex)
        guard homeIndex != old else { return }
        diary(lz("搬进{0}，生活费 {1} → {2}/时", home.houseName, Int(Finance.livingCost[old]), Int(livingCost)))
    }

    /// 在账本 / 人生页里搬家（没买的房子要交房租）
    func moveHome(_ i: Int) {
        guard i >= 0, i <= levelIndex, i != homeIndex else { return }
        let old = homeIndex
        let oc = Int(homeCostIfLive(old).rounded())
        setHome(i)
        let nc = Int(homeCostIfLive(homeIndex).rounded())
        let tip = i > old ? lz("享受当下，也要算清每月账单。") : lz("降低开销，是最快的加薪。")
        let isNew = learn(tip)
        var msg = lz("{0} 搬进了{1}\n住房开销 {2} → {3}💰/时", home.house, home.houseName, oc, nc)
        if rentFor(i) > 0 { msg += lz("（含房租 {0}）", rateStr(rentFor(i))) }
        if old > 0 && s.homesOwned.contains(old) { msg += lz("\n原来的{0}租出去了：+{1}/时", levels[old].houseName, rateStr(houseIncome(old))) }
        banner(msg + "\n💡 \(tip)" + (isNew ? lz("（新感悟）") : ""), 5)
        sfx("Pop")
        save()
    }

    func offerHomeUpgrade() {
        guard homeIndex < levelIndex else { return }
        let L = level
        let target = levelIndex
        let oc = Int(homeCostIfLive(homeIndex).rounded()), nc = Int(homeCostIfLive(target).rounded())
        let cur = home.houseName
        let price = Life.housePrice[target]
        var body = lz("你升到了 Lv{0}「{1}」，可以住进{2}{3}了。\n", target + 1, L.name, L.house, L.houseName)
            + lz("住进去，住房开销从 {0} 涨到 {1}💰/时", oc, nc) + (rentFor(target) > 0 ? lz("（租住，含房租 {0}）", rateStr(rentFor(target))) : "") + lz("。")
        var opts: [ChoiceOption] = [
            ChoiceOption(title: lzk("{0} 搬！", L.house), detail: lz("住房 {0}/时", nc), result: lz("{0} 搬进了{1}", L.house, L.houseName),
                         insight: lz("享受当下，也要算清每月账单。"), apply: { [weak self] in self?.setHome(target) }),
        ]
        if s.lifeIntro && !ownsHome(target) && s.coins >= price {
            opts.append(ChoiceOption(title: lzk("🔑 买下来住"), detail: lz("-{0}💰 · 不交房租", fmt(price)),
                                     result: lz("🔑 买下了{0}，搬了进去", L.houseName), insight: lz("房子是用来住的，也是一笔被锁住的钱。"),
                                     apply: { [weak self] in
                guard let self = self else { return }
                self.buyHome(target, quiet: true)
                self.setHome(target)
            }))
        }
        opts.append(ChoiceOption(title: lzk("💪 先不搬"), detail: lz("继续 {0}/时，省下的钱去投资", oc),
                                 result: lz("继续住{0}，每小时省下 {1}💰", cur, max(0, nc - oc)),
                                 insight: lz("收入涨了，开销不必跟着涨。"), apply: { [weak self] in self?.diary(lz("升级后没搬家，继续住{0}", cur)) }))
        if s.lifeIntro { body += lz("\n在「❤️ 人生」页也可以买房出租、换车。") }
        queueChoice(Choice(icon: L.house, title: lzk("要搬进{0}吗？", L.houseName), body: body, options: opts), after: 6.5)
    }

    func offerFinanceIntro() {
        s.financeIntro = true
        var body = lz("从今天起，日子要过，账要算。游戏开着每 1 小时 = 人生 1 年，你现在 {0} 岁。\n", age)
            + lz("每年要付：🏠 生活费、🐑 每只羊 {0}💰/时的饲料兽医，羊超过 {1} 只还要 👷 雇工。", rateStr(Finance.sheepUpkeep), Finance.freeHands)
            + lz("每小时年终结算一次：现金不够就按 7 折贱卖羊，卖光了就欠债。\n")
            + lz("右上角 💸 是现金流，🏝 是财务自由进度（被动收入 ÷ 支出），到 100% 就不用再靠剪毛卖羊过日子。")
        var opts: [ChoiceOption] = []
        if levelIndex > 0 {
            let L = level
            let lv = levelIndex
            let nc = Int(Finance.livingCost[lv]), c0 = Int(Finance.livingCost[0])
            body += lz("\n你已经是 Lv{0}，先选个住处：", lv + 1)
            opts.append(ChoiceOption(title: lzk("{0} 住{1}", L.house, L.houseName), detail: lz("生活费 {0}/时", nc), result: lz("{0} 住进了{1}", L.house, L.houseName),
                                     insight: lz("享受当下，也要算清每月账单。"), apply: { [weak self] in self?.setHome(lv) }))
            opts.append(ChoiceOption(title: lzk("🛖 先住草棚"), detail: lz("生活费 {0}/时，省钱投资", c0), result: lz("住回草棚，每小时省下 {0}💰", nc - c0),
                                     insight: lz("收入涨了，开销不必跟着涨。"), apply: { [weak self] in self?.setHome(0) }))
        } else {
            opts.append(ChoiceOption(title: lzk("📒 开始记账"), detail: lz("生活费 {0}/时", Int(Finance.livingCost[0])), result: lz("📒 账本开好了"),
                                     insight: lz("先算清账，再谈发财。"), apply: {}))
        }
        offer(Choice(icon: "📒", title: lzk("新玩法：生活开销"), body: body, options: opts))
    }

    // MARK: 抉择
    func offer(_ c: Choice) {
        if aiControl { aiChoicesOffered += 1 }
        choice = c
        choiceOpen = !aiControl   // AI 托管时卡片不弹开，交给 AI 去选
        sfx("Glass", 0.3)
    }

    func queueChoice(_ c: Choice, after secs: Double = 0) {
        choiceQueue.append((Date().addingTimeInterval(secs), c))
    }

    func choose(_ i: Int) {
        guard let c = choice, c.options.indices.contains(i) else { return }
        let o = c.options[i]
        choice = nil
        choiceOpen = false
        o.apply()
        s.dayChoices += 1
        let lifeNote = applyOptionLife(o.title)
        let isNew = learn(o.insight)
        banner(o.result + lifeNote + (o.insight.isEmpty ? "" : "\n💡 \(o.insight)") + (isNew ? lz("（新感悟）") : ""), 5)
        sfx(isNew ? "Hero" : "Pop", 0.35)
        save()
    }

    var billRulesText: String {
        [
            lz("游戏开着每 1 小时 = 人生 1 年（暂停、锁屏、睡眠、退出时人生时钟也停）。你现在 {0} 岁。", age),
            lz("• 每年要付：🏠 生活费（住处越好越贵：草棚 12 → 海岛 400💰/时）、🐑 每只羊 {0}💰/时饲料兽医、👷 羊超过 {1} 只每 {2} 只雇 1 人 {3}💰/时", rateStr(Finance.sheepUpkeep), Finance.freeHands, Finance.sheepPerWorker, Int(Finance.workerWage)),
            lz("• 📈 物价每年涨 2%：生活费、养羊、雇工都会慢慢变贵（现在是 18 岁时的 {0}%）。被动收入要跑赢物价", Int((priceLevel * 100).rounded())),
            lz("• 每小时年终结算一次（到期的贷款本金也在这时还）。现金不够 → 先被逼找钱庄老马借高利贷（年息 30%）→ 借不满再把大羊按身价 7 折贱卖 → 卖股票 → 卖产业；全卖光还不够 → 破产"),
            lz("• 左上角红条会提前告诉你：年终缺口多少、还剩几分钟、是不是已经撑不过去；欠着高利贷时，金币下面挂着红色的 💀 负债牌"),
            lz("• 结算前 10 分钟如果现金不够，会提前提醒你"),
            lz("• 💸 现金流 = 被动收入 − 支出。被动收入来自 🏪 产业和股票分红；剪毛、卖羊是主动收入，一停手就没了"),
            lz("• 🏝 财务自由 = 被动收入 ÷ 支出，到 100% 就跳出「放羊圈」：不干活日子也过得下去"),
            lz("• 升级后可以选择搬不搬新家；在「📒 账本」里随时可以搬家，或者搬回小房子省钱"),
            lz("现在：支出 {0}/时 · 现金够付 {1} 年", rateStr(expensePerHour), String(format: "%.1f", runwayYears)),
        ].joined(separator: "\n")
    }
}

// MARK: - 牧场：现金流面板 + 抉择卡片
extension PastureView {
    func drawFinancePanel(_ g: Game, t: CGFloat) {
        let W = bounds.width, H = bounds.height
        let cf = g.cashflowPerHour
        let cfText = splitIcon(lz("💸 {0}{1}/时", cf >= 0 ? "+" : "", Int(cf.rounded()))).1
        let clock = lz("{0}{1}岁 ⏱{2}分", "", g.age, Int(ceil(g.yearLeft / 60)))
        let hv = g.s.happy, ht = g.happyTarget
        let arrow = ht > hv + 1 ? "▲" : (ht < hv - 1 ? "▼" : "")
        let repText = "\(Int(g.s.rep.rounded())) \(g.repTitle)"

        // 面板宽度跟着内容走：第一行（现金流 + 年龄倒计时）、第三行（幸福 + 声望）都要放得下
        let row1 = 9 + 16 + hudWidth(cfText, gameMono(11.5, .heavy)) + 8 + 14 + hudWidth(clock, gameMono(9.5, .semibold)) + 9
        let row3 = 9 + 13 + min(40, hudWidth("\(Int(hv.rounded()))▲", gameMono(9.5, .bold))) + 10 + 13 + hudWidth(repText, gameMono(9.5, .bold)) + 9
        HUD.finW = min(HUD.finMaxW, max(HUD.finMinW, ceil(max(row1, row3))))

        let r = NSRect(x: W - 10 - HUD.finW, y: H - 10 - 46 - 6 - HUD.finH, width: HUD.finW, height: HUD.finH)
        financeRect = r
        panel(r, radius: 9)
        if g.s.coins < 0 || g.billWarned || (g.yearShortfall > 0 && g.yearLeft < 900) || g.sharkLoanTotal > 0 {
            rgb(1, 0.35, 0.3, 0.55 + 0.35 * sin(t * 5)).setStroke()
            let bp = NSBezierPath(roundedRect: r, xRadius: 9, yRadius: 9)
            bp.lineWidth = 2
            bp.stroke()
        }
        let left = r.minX + 9, right = r.maxX - 9
        let white = PastureUI.cream
        let sf = gameMono(9.5, .semibold), bf = gameMono(9.5, .bold)

        // 第一行：💸 现金流（左）· 🌱 年龄和年终倒计时（右）
        let y1 = r.maxY - 20
        drawEmoji("💸", at: NSPoint(x: left + 6, y: hudMid(y1, gameMono(11.5, .heavy))), size: 12, flip: false)
        let w1 = hudText(cfText, x: left + 16, y: y1, maxW: (right - left) * 0.52, size: 11.5,
                         color: cf >= 0 ? rgb(0.78, 0.90, 0.53) : rgb(1, 0.64, 0.55)) { gameMono($0, .heavy) }
        let cw = hudText(clock, x: right, y: y1 + 1, maxW: right - (left + 16 + w1 + 8) - 14, size: 9.5,
                         color: g.billWarned ? rgb(1, 0.72, 0.43) : white.withAlphaComponent(0.84), right: true) { gameMono($0, .semibold) }
        if cw > 0 { drawEmoji(g.stage.icon, at: NSPoint(x: right - cw - 7, y: hudMid(y1 + 1, sf)), size: 10, flip: false) }

        // 第二行：财务自由进度条 + 🏝/🚀 百分比
        let y2 = r.minY + 21
        let bar = NSRect(x: left, y: y2 + 3.5, width: (right - left) * (HUD.wide ? 0.4 : 0.45), height: 5)
        PastureUI.woodShadow.withAlphaComponent(0.70).setFill()
        NSBezierPath(roundedRect: bar, xRadius: 2.5, yRadius: 2.5).fill()
        let f = CGFloat(g.freedom)
        if f > 0 {
            let fr = NSRect(x: bar.minX, y: bar.minY, width: max(5, bar.width * f), height: bar.height)
            rgb(0.53, 0.80, 0.75).setFill()
            NSBezierPath(roundedRect: fr, xRadius: 2.5, yRadius: 2.5).fill()
        }
        let (fi, fname) = splitIcon(g.s.fastTrack ? lz("🚀 快车道 ") : lz("🏝 自由 "))
        let lx = bar.maxX + 7
        if !fi.isEmpty { drawEmoji(fi, at: NSPoint(x: lx + 5, y: hudMid(y2, bf)), size: 10, flip: false) }
        hudText(fname + " \(Int((g.freedom * 100).rounded()))%", x: lx + 13, y: y2, maxW: right - lx - 13, size: 9.5,
                color: rgb(0.68, 0.86, 0.81)) { gameMono($0, .bold) }

        // 第三行：❤️ 幸福 · ⭐ 声望和称号
        let y3 = r.minY + 5
        drawEmoji("❤️", at: NSPoint(x: left + 5, y: hudMid(y3, bf)), size: 10, flip: false)
        let hw = hudText("\(Int(hv.rounded()))\(arrow)", x: left + 13, y: y3, maxW: 40, size: 9.5,
                         color: hv < 30 ? rgb(1, 0.55, 0.45) : white) { gameMono($0, .bold) }
        let sx = left + 13 + hw + 10
        drawEmoji("⭐", at: NSPoint(x: sx + 5, y: hudMid(y3, bf)), size: 10, flip: false)
        hudText(repText, x: sx + 13, y: y3, maxW: right - sx - 13, size: 9.5,
                color: white) { gameMono($0, .bold) }
    }

    func drawChoice(_ g: Game, t: CGFloat) {
        choiceButtonRects = []
        choiceLaterRect = .zero
        choiceCardRect = .zero
        choicePillRect = .zero
        guard let c = g.choice else { return }
        let W = bounds.width, H = bounds.height

        // 收起状态（或狼来了）：顶部一个紫色小条
        if !g.choiceOpen || g.wolfActive {
            let label = lz("📜 待抉择：{0}", c.title) + (g.wolfActive ? lz("（先赶狼）") : lz("  点我查看"))
            let font = gameFont(11, .heavy)
            let text = fitLine(label, font, W - 42)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: PastureUI.cream]
            let sz = GameIcons.textSize(text, with: attrs)
            let w = sz.width + 22
            let r = NSRect(x: W / 2 - w / 2, y: H - 84, width: w, height: sz.height + 8)
            choicePillRect = r
            let p = NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8)
            rgb(0.32, 0.24, 0.38).setFill()
            p.fill()
            rgb(0.96, 0.83, 0.67, 0.44 + 0.18 * sin(t * 4)).setStroke()
            p.lineWidth = 1.2
            p.stroke()
            GameIcons.drawText(text, at: NSPoint(x: r.minX + 11, y: r.minY + 4), with: attrs)
            return
        }

        PastureUI.woodShadow.withAlphaComponent(0.40).setFill()
        bounds.fill(using: .sourceOver)
        let cw = min(540, W - 40)
        let inner = cw - 28
        let n = max(1, c.options.count)
        let btnH: CGFloat = 40
        let (ta, ts) = textBlock(c.title, font: handFont(15.5), color: PastureUI.ink,
                                 maxWidth: inner - 100, align: .left)
        let headH = max(24, ts.height)
        let chrome = 12 + headH + 10 + 10 + btnH + 12
        let maxBody = max(20, H - 12 - chrome)
        var fs: CGFloat = 12
        var (ba, bs) = textBlock(c.body, font: gameFont(fs), color: PastureUI.ink,
                                 maxWidth: inner, align: .left)
        while bs.height > maxBody && fs > 8.5 {
            fs -= 0.5
            (ba, bs) = textBlock(c.body, font: gameFont(fs), color: PastureUI.ink,
                                 maxWidth: inner, align: .left)
        }
        let bodyH = min(bs.height, maxBody)
        let ch = chrome + bodyH
        let card = NSRect(x: (W - cw) / 2, y: max(6, (H - ch) / 2), width: cw, height: ch)
        choiceCardRect = card
        parchment(card, radius: 14, purple: true)

        var y = card.maxY - 12 - headH
        let badge = NSRect(x: card.minX + 14, y: y + (headH - 25) / 2, width: 25, height: 25)
        iconButton(c.icon, in: badge, accent: rgb(0.77, 0.68, 0.78))
        ta.draw(in: NSRect(x: card.minX + 46, y: y + (headH - ts.height) / 2, width: inner - 100, height: ts.height))
        choiceLaterRect = NSRect(x: card.maxX - 62, y: card.maxY - 32, width: 52, height: 22)
        overlayTab(lz("稍后 ▾"), in: choiceLaterRect, hover: g.hoverPoint.map(choiceLaterRect.contains) ?? false, size: 10.5)
        overlayDivider(card, y: y - 4)
        y -= 10 + bodyH
        ba.draw(in: NSRect(x: card.minX + 14, y: y, width: inner, height: bodyH))

        let gap: CGFloat = 8
        let bw = (inner - gap * CGFloat(n - 1)) / CGFloat(n)
        let pals: [(top: NSColor, bottom: NSColor, edge: NSColor)] = [
            (rgb(0.40, 0.52, 0.27), rgb(0.28, 0.40, 0.20), rgb(0.17, 0.29, 0.12)),
            (rgb(0.31, 0.48, 0.46), rgb(0.23, 0.37, 0.35), rgb(0.13, 0.25, 0.24)),
            (rgb(0.62, 0.40, 0.24), rgb(0.53, 0.30, 0.18), rgb(0.38, 0.22, 0.13)),
        ]
        let ps = NSMutableParagraphStyle()
        ps.alignment = .center
        ps.lineBreakMode = .byTruncatingTail
        for (i, o) in c.options.enumerated() {
            let r = NSRect(x: card.minX + 14 + CGFloat(i) * (bw + gap), y: card.minY + 12, width: bw, height: btnH)
            choiceButtonRects.append(r)
            let hover = g.hoverPoint.map { r.contains($0) } ?? false
            let pal = pals[i % pals.count]
            let face = inkButton(r, top: pal.top, bottom: pal.bottom, edge: pal.edge, hover: hover, seed: i * 13 + 1, radius: 8)
            let t1: [NSAttributedString.Key: Any] = [.font: handFont(12.5),
                                                     .foregroundColor: PastureUI.cream, .paragraphStyle: ps]
            let t2: [NSAttributedString.Key: Any] = [.font: gameFont(9.5, .semibold),
                                                     .foregroundColor: PastureUI.cream.withAlphaComponent(0.88), .paragraphStyle: ps]
            let titleR = NSRect(x: face.minX + 4, y: face.minY + 16, width: face.width - 8, height: 18)
            gameAttributedText(o.title, attributes: t1).draw(in: titleR)
            gameAttributedText(o.detail, attributes: t2)
                .draw(in: NSRect(x: face.minX + 4, y: face.minY + 2, width: face.width - 8, height: 14))
        }
    }

    /// 返回 true 表示点击已被处理
    func handleOverlayClick(_ g: Game, _ p: NSPoint) -> Bool {
        if g.choice != nil {
            if g.choiceOpen && !g.wolfActive {
                if let i = choiceButtonRects.firstIndex(where: { $0.contains(p) }) {
                    g.choose(i)
                    return true
                }
                if choiceLaterRect.contains(p) {
                    g.choiceOpen = false
                    g.sfx("Tink", 0.2)
                    return true
                }
                if choiceCardRect.contains(p) { return true }
                g.choiceOpen = false   // 点卡片外面：先收起，点击照常生效
            } else if choicePillRect.contains(p) {
                if g.wolfActive {
                    g.say(lz("🐺 先把狼赶走再说！"))
                } else {
                    g.choiceOpen = true
                    g.sfx("Tink", 0.2)
                }
                return true
            }
        }
        if bizIconRects.contains(where: { $0.contains(p) }) {
            g.sfx("Tink", 0.2)
            g.onOpenBiz?()
            return true
        }
        if tickerRect.contains(p) {
            g.sfx("Tink", 0.2)
            g.onOpenMarket?()
            return true
        }
        if financeRect.contains(p) {
            g.sfx("Tink", 0.2)
            g.onOpenLedger?()
            return true
        }
        return false
    }
}

// MARK: - 财富庄园窗口：📒 账本页
extension WealthView {
    func drawTabs(_ g: Game, center c: NSPoint) {
        let names = [lz("🏡 庄园"), lz("📒 账本"), lz("📈 行情"), lz("🏪 产业"), lz("🏦 银行"), lz("🛡 风险"), lz("❤️ 人生"), lz("🌟 梦想"), lz("📖 日记"), lz("🤖 AI 经理")]
        tabRects = []
        let h: CGFloat = 26, gap: CGFloat = 6
        let w = min(94, (bounds.width - 40 - gap * CGFloat(names.count - 1)) / CGFloat(names.count))
        let width = w * CGFloat(names.count) + gap * CGFloat(names.count - 1)
        var x = c.x - width / 2
        let rail = NSRect(x: x - 5, y: c.y - h / 2 - 5, width: width + 10, height: h + 10)
        PastureUI.woodShadow.withAlphaComponent(0.58).setFill()
        NSBezierPath(roundedRect: rail, xRadius: 10, yRadius: 10).fill()
        let alerts = g.alertTabs()
        for (i, name) in names.enumerated() {
            let r = NSRect(x: x, y: c.y - h / 2, width: w, height: h)
            tabRects.append(r)
            overlayTab(name, in: r, selected: i == tab, onPaper: false, size: 11.5)
            if (i == 1 && (g.s.coins < 0 || g.billWarned)) || (i == 2 && Date() < g.priceFlashUntil)
                || (i == 4 && g.principalDueNow > 0) || (i == 5 && g.s.disasterWarned) || (i == 6 && g.s.happy < 30) || (i == 7 && g.s.fastTrack && g.s.dreamDone.isEmpty) || (i == 9 && g.aiControl) || alerts.contains(i) {
                let dot = NSBezierPath(ovalIn: NSRect(x: r.maxX - 8, y: r.maxY - 5, width: 6, height: 6))
                rgb(0.84, 0.36, 0.25).setFill()
                dot.fill()
                PastureUI.cream.setStroke()
                dot.lineWidth = 0.75
                dot.stroke()
            }
            x += w + gap
        }
    }

    /// 返回 true 表示点击已被处理
    func handleLedgerClick(_ g: Game, _ p: NSPoint) -> Bool {
        if let i = tabRects.firstIndex(where: { $0.contains(p) }) {
            tab = i
            g.sfx("Tink", 0.2)
            return true
        }
        if handleAIClick(g, p) { return true }
        // 🤖 上帝视角：AI 经理人在经营时，各页只能看（产业页可以翻页）
        if g.aiControl && tab >= 1 && tab <= 7 {
            if tab == 3, let h = bizHits.first(where: { $0.0.contains(p) }), h.1.hasPrefix("page:") {
                bizPage = Int(h.1.dropFirst(5)) ?? 0
                return true
            }
            if (bizHits + bankHits + riskHits + lifeHits + dreamHits).contains(where: { $0.0.contains(p) }) || houseRects.contains(where: { $0.contains(p) })
                || insiderRect.contains(p) {
                g.say(lz("🤖 上帝视角：AI 经理人在经营，你只能看"), 4)
                return true
            }
        }
        if handleBankClick(g, p) { return true }
        if handleRiskClick(g, p) { return true }
        if handleLifeClick(g, p) { return true }
        if handleDreamClick(g, p) { return true }
        if handleJournalClick(g, p) { return true }
        if tab == 3, let h = bizHits.first(where: { $0.0.contains(p) }) {
            if h.1.hasPrefix("page:") {
                bizPage = Int(h.1.dropFirst(5)) ?? 0
                g.sfx("Tink", 0.2)
                return true
            }
            if h.1.hasPrefix("sell:") && !(pendingSell == h.1 && Date().timeIntervalSince(pendingSellAt) < 3) {
                pendingSell = h.1
                pendingSellAt = Date()
                g.sfx("Tink", 0.2)
                return true
            }
            pendingSell = ""
            g.bizAction(h.1)
            return true
        }
        if tab == 2 && insiderRect.contains(p) {
            g.buyInsider()
            return true
        }
        if tab == 1, let i = houseRects.firstIndex(where: { $0.contains(p) }) {
            if i > g.levelIndex {
                g.sfx("Funk", 0.25)
            } else if i != g.homeIndex {
                g.moveHome(i)
            }
            return true
        }
        return false
    }

    func drawLedger(_ g: Game, _ r: NSRect, t: CGFloat) {
        let gap: CGFloat = 14
        let lw = (r.width - gap) * 0.44
        let flowH = r.height * 0.56
        let flow = NSRect(x: r.minX, y: r.maxY - flowH, width: lw, height: flowH)
        let free = NSRect(x: r.minX, y: r.minY, width: lw, height: r.height - flowH - 12)
        let rx = r.minX + lw + gap
        let rw = r.width - lw - gap
        let homeH: CGFloat = 132
        let homeR = NSRect(x: rx, y: r.maxY - homeH, width: rw, height: homeH)
        let book = NSRect(x: rx, y: r.minY, width: rw, height: r.height - homeH - 12)
        drawYearFlow(g, flow)
        drawFreedom(g, free, t: t)
        drawHomes(g, homeR)
        drawBook(g, book)
        drawToast(g)
    }

    func para(_ text: String, _ r: NSRect, _ size: CGFloat, _ color: NSColor, weight: NSFont.Weight = .medium) {
        let ps = NSMutableParagraphStyle()
        ps.lineSpacing = 2
        gameAttributedText(text, attributes: [
            .font: gameFont(size, weight), .foregroundColor: color, .paragraphStyle: ps,
        ]).draw(in: r)
    }

    /// 文字太长时截断成「…」
    func fitText(_ s: String, _ font: NSFont, _ maxW: CGFloat) -> String {
        fitLine(s, font, maxW)
    }

    func drawYearFlow(_ g: Game, _ r: NSRect) {
        card(r, lz("💸 {0} 岁这一年", g.age))
        let dim = NSColor(white: 1, alpha: 0.78)
        txt(lz("年终结算还有 {0} 分钟", Int(ceil(g.yearLeft / 60))), r.maxX - 14, r.maxY - 21, 11,
            g.billWarned ? rgb(1, 0.65, 0.3) : NSColor(white: 1, alpha: 0.65), weight: .semibold, right: true)
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.55, 0.45)

        // 明细：(名称, 金额文字, 金额, 每小时多少)。存档里的分类是中文，显示时翻译
        var inc: [(String, String, Int, String)] = []
        var shown = Set<String>()
        for c in Cat.incomeOrder {
            let raw = lzRaw(c)
            shown.insert(raw)
            let v = g.s.income[raw] ?? 0
            if v > 0 || c == Cat.wool || c == Cat.sell { inc.append((c, "+" + fmt(v), v, "")) }
        }
        for (k, v) in g.s.income.sorted(by: { $0.key < $1.key }) where !shown.contains(k) && v > 0 {
            inc.append((lzX(k), "+" + fmt(v), v, ""))
        }
        let spent = Int(g.billSoFar.rounded()) + g.paidSoFar
        var outs: [(String, String, Int, String)] = []
        var billed = Set<String>()
        for (k, rate) in g.expenseRates {
            let raw = lzRaw(k)
            billed.insert(raw)
            let v = Int((g.s.bill[raw] ?? 0).rounded())
            if rate > 0 || v > 0 { outs.append((k, "-" + fmt(v), v, rate > 0 ? lz("{0}/时", rateStr(rate)) : "")) }
        }
        for (k, v) in g.s.bill.sorted(by: { $0.key < $1.key }) where !billed.contains(k) && v >= 0.5 {
            outs.append((lzX(k), "-" + fmt(Int(v.rounded())), Int(v.rounded()), ""))
        }
        for k in g.s.paid.keys.sorted() {
            let v = g.s.paid[k] ?? 0
            if v > 0 { outs.append((lzX(k), "-" + fmt(v), v, "")) }
        }
        // 金额为 0 的支出不占地方
        outs = outs.filter { $0.2 != 0 }

        // 排版：每行至少 22 像素，放不下就分两栏、三栏
        let top = r.maxY - 48
        let netY = r.minY + 32
        let avail = top - (netY + 24)
        let want: CGFloat = 22
        func rowsFor(_ cols: Int) -> Int { 2 + (inc.count + cols - 1) / cols + (outs.count + cols - 1) / cols }
        var cols = 1
        while cols < 3 && avail / CGFloat(rowsFor(cols)) < want { cols += 1 }
        if avail / CGFloat(rowsFor(cols)) < 17 {
            inc = inc.filter { $0.2 != 0 }
        }
        let rowH = min(26, avail / CGFloat(rowsFor(cols)))
        let dsz: CGFloat = cols == 1 ? 11.5 : 11
        let colGap: CGFloat = 18
        let left = r.minX + 14, fullW = r.width - 28
        let cw = (fullW - colGap * CGFloat(cols - 1)) / CGFloat(cols)

        var y = top
        func header(_ name: String, _ amount: String, _ col: NSColor) {
            txt(name, left, y, 12.5, col, weight: .heavy)
            txt(amount, r.maxX - 14, y, 13, col, weight: .heavy, right: true, mono: true)
            gold.withAlphaComponent(0.18).setFill()
            NSRect(x: left, y: y - 3, width: fullW, height: 1).fill()
            y -= rowH
        }
        func details(_ items: [(String, String, Int, String)], _ col: NSColor) {
            for (k, it) in items.enumerated() {
                let c = k % cols
                let x = left + CGFloat(c) * (cw + colGap)
                let indent: CGFloat = cols == 1 ? 18 : 6
                let mf = gameMono(dsz, .semibold)
                let aw = (it.1 as NSString).size(withAttributes: [.font: mf]).width
                let room = cw - indent - aw - 10
                let lf = gameFont(dsz, .medium)
                let name = it.0.trimmingCharacters(in: .whitespaces)
                let label = fitText(name, lf, room)
                txt(label, x + indent, y, dsz, dim, weight: .medium)
                // 「每小时多少」用小一号的浅色字跟在名字后面；位置不够就不显示（鼠标不用停，年底账单里有）
                if !it.3.isEmpty && label == name {
                    let nw = GameIcons.textSize(label, with: [.font: lf]).width
                    let rf = gameMono(dsz - 1.5, .medium)
                    let rw = GameIcons.textSize(it.3, with: [.font: rf]).width
                    if nw + 6 + rw <= room {
                        txt(it.3, x + indent + nw + 6, y + 0.5, dsz - 1.5, NSColor(white: 1, alpha: 0.42), weight: .medium, mono: true)
                    }
                }
                txt(it.1, x + cw, y, dsz, col.withAlphaComponent(0.85), weight: .semibold, right: true, mono: true)
                if c == cols - 1 || k == items.count - 1 { y -= rowH }
            }
        }
        header(lz("收入（主动）"), "+" + fmt(g.incomeSoFar), green)
        details(inc, green)
        y -= rowH * 0.25
        header(lz("支出"), "-" + fmt(spent), red)
        details(outs, red)

        gold.withAlphaComponent(0.4).setFill()
        NSRect(x: left, y: netY + 22, width: fullW, height: 1).fill()
        let net = g.incomeSoFar - spent
        txt(lz("本年结余"), left, netY, 13.5, .white, weight: .heavy)
        txt((net >= 0 ? "+" : "") + fmt(net), r.maxX - 14, netY, 14.5, net >= 0 ? green : red, weight: .heavy, right: true, mono: true)
        let proj = Int(g.projectedBill.rounded())
        let warn = Double(g.s.coins) < g.projectedBill
        let note = warn ? lz("⚠️ 预计年终账单 {0}，现金只有 {1}：到时会 7 折贱卖羊", fmt(proj), fmt(g.s.coins))
                        : lz("✓ 预计年终账单 {0}，现金够付", fmt(proj))
        txt(fitText(note, gameFont(10.5, .semibold), fullW), left, r.minY + 10, 10.5,
            warn ? rgb(1, 0.6, 0.4) : NSColor(white: 1, alpha: 0.55), weight: .semibold)
    }

    func drawFreedom(_ g: Game, _ r: NSRect, t: CGFloat) {
        card(r, lz("🏝 财务自由进度"))
        let pct = Int((g.freedom * 100).rounded())
        txt("\(pct)%", r.minX + 14, r.maxY - 74, 38, rgb(0.5, 0.85, 1), weight: .heavy, mono: true)
        txt(lz("被动收入 +{0}/时", rateStr(g.passivePerHour)), r.minX + 130, r.maxY - 48, 12, rgb(0.55, 0.95, 0.45), weight: .bold)
        txt(lz("÷ 总支出 {0}/时", rateStr(g.expensePerHour)), r.minX + 130, r.maxY - 68, 12, rgb(1, 0.58, 0.48), weight: .bold)

        let bar = NSRect(x: r.minX + 14, y: r.maxY - 98, width: r.width - 28, height: 12)
        let bp = NSBezierPath(roundedRect: bar, xRadius: 6, yRadius: 6)
        NSColor(white: 0, alpha: 0.45).setFill()
        bp.fill()
        if g.freedom > 0 {
            let fr = NSRect(x: bar.minX, y: bar.minY, width: max(12, bar.width * CGFloat(g.freedom)), height: bar.height)
            NSGradient(colors: [rgb(0.45, 0.88, 1), rgb(0.2, 0.55, 0.95)])?
                .draw(in: NSBezierPath(roundedRect: fr, xRadius: 6, yRadius: 6), angle: 0)
        }
        gold.withAlphaComponent(0.5).setStroke()
        bp.lineWidth = 1
        bp.stroke()
        drawEmoji("🏝", at: NSPoint(x: bar.maxX - 2, y: bar.midY + 1), size: 16, flip: false)

        let run = g.runwayYears
        let runCol = run < 1 ? rgb(1, 0.5, 0.45) : (run < 3 ? rgb(1, 0.75, 0.35) : rgb(0.55, 0.95, 0.45))
        let runText = run >= 99 ? lz("🛟 应急金：没有支出") : lz("🛟 应急金：现金 {0} 够付 {1} 年开销", fmt(max(0, g.s.coins)), String(format: "%.1f", run))
        txt(runText, r.minX + 14, bar.minY - 24, 12, runCol, weight: .bold)
        let textR = NSRect(x: r.minX + 14, y: r.minY + 8, width: r.width - 28, height: max(10, bar.minY - 32 - (r.minY + 8)))
        para(lz("被动收入 ≥ 支出，就跳出了「放羊圈」：不剪毛、不卖羊，日子也过得下去。")
             + lz("剪毛、卖羊是主动收入，一停手就没了。去「🏪 产业」页买下产业，让钱替你干活。"),
             textR, 11, NSColor(white: 1, alpha: 0.62))
    }

    func drawHomes(_ g: Game, _ r: NSRect) {
        card(r, lz("🏠 住处 · 生活费 + 房租（🔑 = 自己的房子，不交房租）"))
        txt(lz("点已解锁的房子搬家"), r.maxX - 14, r.maxY - 21, 10.5, NSColor(white: 1, alpha: 0.55), weight: .semibold, right: true)
        houseRects = []
        let n = levels.count
        let sw = (r.width - 20) / CGFloat(n)
        for i in 0..<n {
            let L = levels[i]
            let cell = NSRect(x: r.minX + 10 + CGFloat(i) * sw + 2, y: r.minY + 8, width: sw - 4, height: r.height - 40)
            houseRects.append(cell)
            let unlocked = i <= g.levelIndex
            let cur = i == g.homeIndex
            let cp = NSBezierPath(roundedRect: cell, xRadius: 8, yRadius: 8)
            if cur {
                NSGradient(colors: [rgb(1, 0.88, 0.4, 0.9), rgb(0.9, 0.55, 0.12, 0.9)])?.draw(in: cp, angle: -90)
            } else {
                NSColor(white: 1, alpha: unlocked ? 0.08 : 0.03).setFill()
                cp.fill()
            }
            drawEmoji(unlocked ? L.house : "🔒", at: NSPoint(x: cell.midX, y: cell.maxY - 24), size: 24, flip: false,
                      alpha: unlocked ? 1 : 0.45)
            let col: NSColor = cur ? rgb(0.3, 0.15, 0.02) : (unlocked ? .white : NSColor(white: 1, alpha: 0.4))
            drawText(cur ? lz("住在这") : L.houseName, center: NSPoint(x: cell.midX, y: cell.minY + 27), size: 9.5, color: col, weight: .bold)
            drawText(lz("{0}/时", Int(g.homeCostIfLive(i).rounded())) + (g.ownsHome(i) && i > 0 ? "🔑" : ""), center: NSPoint(x: cell.midX, y: cell.minY + 11),
                     size: 10, color: col, weight: .heavy)
        }
    }

    func drawBook(_ g: Game, _ r: NSRect) {
        card(r, lz("📒 年度账本"))
        let inner = NSRect(x: r.minX + 14, y: r.minY + 10, width: r.width - 28, height: r.height - 44)
        let iw = inner.width
        let dim = NSColor(white: 1, alpha: 0.55)
        let hy = inner.maxY - 14
        txt(lz("年龄"), inner.minX, hy, 10.5, dim, weight: .semibold)
        txt(lz("收入"), inner.minX + iw * 0.36, hy, 10.5, dim, weight: .semibold, right: true)
        txt(lz("支出"), inner.minX + iw * 0.56, hy, 10.5, dim, weight: .semibold, right: true)
        txt(lz("结余"), inner.minX + iw * 0.76, hy, 10.5, dim, weight: .semibold, right: true)
        txt(lz("备注"), inner.minX + iw * 0.80, hy, 10.5, dim, weight: .semibold)
        gold.withAlphaComponent(0.3).setFill()
        NSRect(x: inner.minX, y: hy - 5, width: iw, height: 1).fill()

        let book = g.s.ledger
        if book.isEmpty {
            drawText(lz("第一次年终结算后，这里会记下每一年的收支"), center: NSPoint(x: inner.midX, y: inner.midY - 10), size: 11.5,
                     color: dim, weight: .semibold)
            return
        }
        let rowH: CGFloat = 20
        let maxRows = max(0, Int((inner.height - 46) / rowH))
        let rows = Array(book.reversed().prefix(maxRows))
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.55, 0.45)
        for (k, e) in rows.enumerated() {
            let y = hy - 26 - CGFloat(k) * rowH
            if k % 2 == 0 {
                NSColor(white: 1, alpha: 0.04).setFill()
                NSRect(x: inner.minX - 4, y: y - 3, width: iw + 8, height: rowH).fill()
            }
            let net = e.income - e.expense
            txt(lz("{0} 岁", e.age), inner.minX, y, 11.5, .white, weight: .semibold)
            txt("+" + fmt(e.income), inner.minX + iw * 0.36, y, 11.5, green.withAlphaComponent(0.85), weight: .semibold, right: true, mono: true)
            txt("-" + fmt(e.expense), inner.minX + iw * 0.56, y, 11.5, red.withAlphaComponent(0.85), weight: .semibold, right: true, mono: true)
            txt((net >= 0 ? "+" : "") + fmt(net), inner.minX + iw * 0.76, y, 11.5, net >= 0 ? green : red, weight: .heavy, right: true, mono: true)
            var notes: [String] = []
            if e.forcedSold > 0 { notes.append(lz("🔨 贱卖 {0} 只", e.forcedSold)) }
            if e.debt > 0 { notes.append(lz("⚠️ 欠 {0}", fmt(e.debt))) }
            if notes.isEmpty { notes.append(net >= 0 ? "✓" : lz("吃老本")) }
            txt(notes.joined(separator: " "), inner.minX + iw * 0.80, y, 10.5, notes[0] == "✓" ? green : rgb(1, 0.7, 0.4), weight: .semibold)
        }
        let good = book.filter { $0.income >= $0.expense }.count
        txt(lz("一共 {0} 年 · 盈余 {1} 年 · 亏损 {2} 年 · 累计贱卖 {3} 只羊", book.count, good, book.count - good, g.s.forcedSoldTotal),
            inner.minX, r.minY + 10, 10.5, dim, weight: .semibold)
    }
}
