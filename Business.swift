// 放羊 · 第 3 轮：产业经营
// 12 种产业 + 牧业股份 · 被动收入每 30 秒入账 · 升级 / 卖出 · 年终贱卖 · 财务自由里程碑
// 收入会随景气、经济周期、产业大事件起伏（见 Economy.swift）
import Cocoa

// MARK: - 产业定义
enum BizKind { case wool, cheese, land, inn, truck, brand, milktea, bbq, horse, live, wind, resort }

struct BizDef {
    let id: String
    let kind: BizKind
    let icon: String
    let name: String
    let needLv: Int        // 解锁等级（下标，0 = Lv1）
    let price: Int
    let upkeep: Double     // 1 级维护费（💰/时）
    let desc: String
}

enum Biz {
    static let all: [BizDef] = [
        BizDef(id: "wool", kind: .wool, icon: "🧶", name: lz("羊毛作坊"), needLv: 0, price: 180, upkeep: 3,
               desc: lz("把羊毛纺成毛线再卖，剪毛收入直接变多")),
        BizDef(id: "cheese", kind: .cheese, icon: "🧀", name: lz("奶酪坊"), needLv: 1, price: 600, upkeep: 6,
               desc: lz("大羊产奶做奶酪，羊越多赚越多；不到 4 只大羊就停工")),
        BizDef(id: "land", kind: .land, icon: "🌾", name: lz("草场承包"), needLv: 2, price: 1200, upkeep: 15,
               desc: lz("再承包一片草场：能多养羊，冬天少吃草料")),
        BizDef(id: "inn", kind: .inn, icon: "🏕️", name: lz("牧家乐民宿"), needLv: 2, price: 1500, upkeep: 20,
               desc: lz("城里人来草原度假：夏天客满翻倍，冬天冷冷清清")),
        BizDef(id: "truck", kind: .truck, icon: "🚚", name: lz("运输车队"), needLv: 3, price: 3000, upkeep: 35,
               desc: lz("自己拉羊去远方集市卖高价，空闲时接货运")),
        BizDef(id: "brand", kind: .brand, icon: "🏷️", name: lz("羊绒品牌"), needLv: 4, price: 8000, upkeep: 80,
               desc: lz("打出自己的牌子：收益跟着羊价走，要 10 只大羊供货")),
        BizDef(id: "milktea", kind: .milktea, icon: "🍵", name: lz("奶茶铺"), needLv: 1, price: 800, upkeep: 8,
               desc: lz("镇上开一家奶茶铺：赚得不多，但天天有人来，最稳")),
        BizDef(id: "bbq", kind: .bbq, icon: "🍖", name: lz("烤全羊馆"), needLv: 2, price: 2000, upkeep: 25,
               desc: lz("羊价越低进货越便宜、越赚钱：正好和养羊对冲")),
        BizDef(id: "horse", kind: .horse, icon: "🐎", name: lz("赛马场"), needLv: 3, price: 4000, upkeep: 45,
               desc: lz("养马、办比赛：夏天那达慕最热闹，还可能赢奖金")),
        BizDef(id: "live", kind: .live, icon: "📱", name: lz("直播带货"), needLv: 3, price: 2500, upkeep: 30,
               desc: lz("对着镜头卖羊肉、卖羊绒：火起来日进斗金，凉了门可罗雀")),
        BizDef(id: "wind", kind: .wind, icon: "🌬️", name: lz("风电场"), needLv: 5, price: 18000, upkeep: 60,
               desc: lz("在草原上立风车卖电：回本慢，但几乎不受行情影响")),
        BizDef(id: "resort", kind: .resort, icon: "🏨", name: lz("草原度假村"), needLv: 6, price: 30000, upkeep: 250,
               desc: lz("最赚钱也最看天吃饭：经济好时客满，衰退时空荡荡")),
    ]
    /// 产业页分两页
    static let pages: [[String]] = [["wool", "cheese", "milktea", "land", "inn", "bbq", "truck", "live"],
                                    ["horse", "brand", "wind", "resort"]]
    static let maxLevel = 3
    static let mult: [Double] = [0, 1, 1.6, 2.3]          // 收益倍数
    static let upkeepMult: [Double] = [0, 1, 1.5, 2.2]
    static let upgradeCost: [Double] = [1, 0.8, 1.5]      // 买入 / 升 2 级 / 升 3 级（× 原价）
    static let woolMult: [Double] = [1, 1.4, 1.7, 2.0]
    static let landCap = [0, 8, 14, 20]
    static let hayFactor: [Double] = [1, 0.6, 0.4, 0.2]
    static let truckBonus: [Double] = [1, 1.15, 1.25, 1.35]
    static let innSeason: [Double] = [1, 2, 1, 0.3]       // 春 夏 秋 冬
    static let cheesePerSheep = 3.0
    static let innBase = 70.0
    static let truckFreight = 50.0
    static let brandBase = 400.0
    static let milkteaBase = 30.0
    static let bbqBase = 95.0
    static let horseBase = 120.0
    static let horseSeason: [Double] = [1, 2.2, 1, 0.4]
    static let liveBase = 135.0
    static let windBase = 300.0
    static let resortBase = 1280.0
    static let resortSeason: [Double] = [1, 1.8, 1, 0.4]
    static let resale = 0.6                               // 主动卖出：回收投入的 60%
    static let fireSale = 0.5                             // 年终被逼卖：5 折
    static let payEvery: Double = 30                      // 每 30 秒入账一次

    static let shareNeedLv = 2
    static let shareBase = 400.0
    static let shareDividend = 16.0                       // 每股每小时分红（× 羊价）
    static let shareFee = 0.02

    static func def(_ id: String) -> BizDef? { all.first { $0.id == id } }
    static func stars(_ lv: Int) -> String {
        String(repeating: "★", count: lv) + String(repeating: "☆", count: max(0, maxLevel - lv))
    }
}

// MARK: - 经营逻辑
extension Game {
    func bizLevel(_ id: String) -> Int { min(Biz.maxLevel, max(0, s.biz[id] ?? 0)) }
    func bizUnlocked(_ d: BizDef) -> Bool { levelIndex >= d.needLv }
    var woolBizMult: Double { Biz.woolMult[bizLevel("wool")] }
    var landBonus: Int { Biz.landCap[bizLevel("land")] }
    var hayFactor: Double { Biz.hayFactor[bizLevel("land")] }
    var truckBonus: Double { Biz.truckBonus[bizLevel("truck")] }
    var ownedBizCount: Int { Biz.all.filter { bizLevel($0.id) > 0 }.count }
    var ownedIconIds: [String] { Biz.all.filter { bizLevel($0.id) > 0 }.map { $0.id } + (s.shares > 0 ? ["stock"] : []) }

    var maxShares: Int { 5 * (levelIndex + 1) }
    var sharePriceInt: Int { Int(s.sharePrice.rounded()) }
    var shareBuyCost: Int { Int((s.sharePrice * (1 + Biz.shareFee)).rounded()) }
    var shareSellCash: Int { Int((s.sharePrice * (1 - Biz.shareFee)).rounded()) }
    var shareValue: Int { Int((Double(s.shares) * s.sharePrice).rounded()) }
    var shareDividendPerHour: Double { Double(s.shares) * Biz.shareDividend * effPrice }
    /// 产业按投入成本记账，股票按市价
    var bizValue: Int { Biz.all.reduce(0) { $0 + (s.bizSpent[$1.id] ?? 0) } + shareValue }

    /// 每小时收益；avg = 按全年平均（民宿的淡旺季摊平）
    func bizIncome(_ d: BizDef, level lvIn: Int? = nil, avg: Bool = false) -> Double {
        let lv = lvIn ?? bizLevel(d.id)
        guard lv > 0 else { return 0 }
        let m = Biz.mult[lv] * bizFactor(d.id)
        func season(_ t: [Double]) -> Double { avg ? t.reduce(0, +) / 4 : t[currentSeason.rawValue] }
        switch d.kind {
        case .cheese:
            let a = adults.count
            return a >= 4 ? Biz.cheesePerSheep * Double(min(a, 20)) * m : 0
        case .inn:
            return Biz.innBase * season(Biz.innSeason) * m * repInnMult
        case .truck:
            return Biz.truckFreight * m
        case .brand:
            return Biz.brandBase * effPrice * m * (adults.count >= 10 ? 1 : 0.3)
        case .milktea:
            return Biz.milkteaBase * m
        case .bbq:
            return Biz.bbqBase * pow(1 / max(0.5, effPrice), 0.8) * m * repInnMult
        case .horse:
            return Biz.horseBase * season(Biz.horseSeason) * m
        case .live:
            return Biz.liveBase * m
        case .wind:
            return Biz.windBase * m
        case .resort:
            return Biz.resortBase * season(Biz.resortSeason) * m * repInnMult
        case .wool, .land:
            return 0
        }
    }

    func bizUpkeep(_ d: BizDef, level lvIn: Int? = nil) -> Double { d.upkeep * Biz.upkeepMult[lvIn ?? bizLevel(d.id)] }
    var bizUpkeepPerHour: Double { Biz.all.reduce(0) { $0 + bizUpkeep($1) } }
    func bizIncomePerHour(avg: Bool) -> Double { Biz.all.reduce(0) { $0 + bizIncome($1, avg: avg) } * studyMult + shareDividendPerHour }

    func bizNextCost(_ d: BizDef) -> Int? {
        let lv = bizLevel(d.id)
        guard lv < Biz.maxLevel else { return nil }
        return Int((Double(d.price) * Biz.upgradeCost[lv] * (s.saleUntil > lifeNow ? 0.6 : 1)).rounded())
    }

    func bizResale(_ d: BizDef) -> Int { Int(Double(s.bizSpent[d.id] ?? 0) * Biz.resale) }

    func bizEffect(_ d: BizDef, level lvIn: Int) -> String {
        let lv = max(1, min(Biz.maxLevel, lvIn))
        let m = Biz.mult[lv]
        switch d.kind {
        case .wool: return lz("羊毛售价 ×{0}", rateStr(Biz.woolMult[lv]))
        case .cheese: return lz("每只大羊 +{0}/时（≥4 只开工）", rateStr(Biz.cheesePerSheep * m))
        case .land: return lz("羊群上限 +{0} · 冬天草料 −{1}%", Biz.landCap[lv], Int(((1 - Biz.hayFactor[lv]) * 100).rounded()))
        case .inn: return lz("+{0}/时 · 夏 ×2 · 冬 ×0.3", Int(Biz.innBase * m))
        case .truck: return lz("卖羊 +{0}% · 货运 +{1}/时", Int(((Biz.truckBonus[lv] - 1) * 100).rounded()), Int(Biz.truckFreight * m))
        case .brand: return lz("+{0}/时 × 羊价（≥10 只大羊）", Int(Biz.brandBase * m))
        case .milktea: return lz("+{0}/时 · 很稳", Int(Biz.milkteaBase * m))
        case .bbq: return lz("+{0}/时 ÷ 羊价（羊越便宜越赚）", Int(Biz.bbqBase * m))
        case .horse: return lz("+{0}/时 · 夏 ×2.2 · 冬 ×0.4 · 那达慕有奖金", Int(Biz.horseBase * m))
        case .live: return lz("+{0}/时 · 忽高忽低（0.15–3 倍）", Int(Biz.liveBase * m))
        case .wind: return lz("+{0}/时 · 几乎不受行情影响", Int(Biz.windBase * m))
        case .resort: return lz("+{0}/时 · 夏 ×1.8 · 冬 ×0.4 · 跟着经济大起大落", Int(Biz.resortBase * m))
        }
    }

    func bizIconPos(_ k: Int) -> (Double, Double) { (22 + Double(k) * 27, W < 780 ? 53 : 31) }

    // MARK: 每帧
    func tickBiz(_ dt: Double) {
        if s.shareHistory.isEmpty { s.shareHistory = [s.sharePrice] }
        if s.priceIntro && !s.bizIntro && introReady(2) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.bizIntro = true
            queueChoice(bizIntroCard(), after: 3)
        }
        for d in Biz.all {
            let r = bizIncome(d) * studyMult
            if r > 0 { bizAcc[d.id, default: 0] += r * dt / 3600 }
        }
        if s.shares > 0 { bizAcc["stock", default: 0] += shareDividendPerHour * dt / 3600 }
        tickBizEvents(dt)
        bizPayTimer += dt
        if bizPayTimer >= Biz.payEvery {
            bizPayTimer = 0
            payBiz()
            checkFreedom()
        }
    }

    func payBiz() {
        let ids = ownedIconIds
        for (id, acc) in bizAcc where acc >= 1 {
            let n = Int(acc)
            bizAcc[id] = acc - Double(n)
            s.coins += n
            s.totalEarned += n
            recordIncome(n, Cat.biz)
            if let k = ids.firstIndex(of: id) {
                let (x, y) = bizIconPos(k)
                float("+\(n)", x, y + 16, gold, 11, life: 1.4)
            }
        }
    }

    func checkFreedom() {
        guard passivePerHour > 0 else { return }
        let pct = Int((freedom * 100).rounded(.down))
        guard let m = [100, 50, 25].first(where: { pct >= $0 }), m > s.freedomMark else { return }
        s.freedomMark = m
        if m == 100 {
            let tip = lz("被动收入超过开销的那天，你才真正自由。")
            let isNew = learn(tip)
            banner(lz("🏝 跳出放羊圈！\n被动收入 {0}/时 ≥ 支出 {1}/时\n不剪毛、不卖羊，日子也过得下去", rateStr(passivePerHour), rateStr(expensePerHour))
                   + "\n💡 \(tip)" + (isNew ? lz("（新感悟）") : ""), 7)
            confetti()
            sfx("Hero", 0.5)
            onNotify?(lz("🏝 财务自由了！"), lz("被动收入 {0}/时，超过了开销 {1}/时", Int(passivePerHour), Int(expensePerHour)))
            diary(lz("🏝 财务自由：被动收入超过了开销"))
        } else {
            banner(lz("🏝 财务自由进度 {0}%\n被动收入已经能付 {1}% 的开销", m, m), 4)
            sfx("Purr", 0.35)
            diary(lz("财务自由进度到了 {0}%", m))
        }
        save()
    }

    // MARK: 买卖
    func bizAction(_ a: String) {
        let parts = a.split(separator: ":").map(String.init)
        guard let verb = parts.first else { return }
        let id = parts.count > 1 ? parts[1] : ""
        switch verb {
        case "buy": buyBiz(id)
        case "sell": sellBiz(id)
        case "share+": buyShare()
        case "share-": sellShare()
        default: break
        }
        save()
    }

    func buyBiz(_ id: String) {
        guard let d = Biz.def(id) else { return }
        guard bizUnlocked(d) else {
            say(lz("🔒 Lv{0}「{1}」才能经营{2}", d.needLv + 1, levels[d.needLv].name, d.name))
            sfx("Funk", 0.25)
            return
        }
        guard let cost = bizNextCost(d) else { say(lz("{0}已经满级了", d.name)); return }
        guard s.coins >= cost else {
            say(lz("金币不够：{0}要 {1}💰，你有 {2}💰", d.name, fmt(cost), fmt(s.coins)))
            sfx("Funk", 0.25)
            return
        }
        if d.kind == .brand && bizLevel(id) == 0 && s.rep < 40 {
            say(lz("⭐ 羊绒品牌要声望 40 才有人信你，你现在 {0}", Int(s.rep.rounded())))
            sfx("Funk", 0.25)
            return
        }
        let lv = bizLevel(id)
        let firstEver = ownedBizCount == 0 && s.shares == 0
        s.coins -= cost
        s.bizSpent[id, default: 0] += cost
        s.biz[id] = lv + 1
        diary((lv == 0 ? lz("买下") : lz("升级")) + lz("{0}（{1}💰）：{2}", d.name, fmt(cost), bizEffect(d, level: lv + 1)))
        var msg = "\(d.icon) " + (lv == 0 ? lz("买下了{0}！", d.name) : lz("{0}升到 {1} 级！", d.name, lv + 1)) + "\n\(bizEffect(d, level: lv + 1))"
        var tip = firstEver ? lz("资产，就是睡觉时也替你赚钱的东西。") : ""
        if Double(s.coins) < projectedBill {
            tip = lz("买资产前，先留够过冬的钱。")
            msg += lz("\n⚠️ 现金不够付今年的账单了（预计 {0}💰）", fmt(Int(projectedBill.rounded())))
        }
        if !tip.isEmpty {
            let isNew = learn(tip)
            msg += "\n💡 \(tip)" + (isNew ? lz("（新感悟）") : "")
        }
        banner(msg, 5)
        if lv == 0 { confetti() }
        sfx("Hero", 0.4)
    }

    func sellBiz(_ id: String) {
        guard let d = Biz.def(id), bizLevel(id) > 0 else { return }
        let spent = s.bizSpent[id] ?? 0
        let cash = bizResale(d)
        s.biz[id] = 0
        s.bizSpent[id] = 0
        bizAcc[id] = 0
        s.coins += cash
        s.totalLost += max(0, spent - cash)
        diary(lz("卖掉{0}：投入 {1}💰，回收 {2}💰", d.name, fmt(spent), fmt(cash)))
        let tip = lz("卖掉资产换来现金，也卖掉了以后的现金流。")
        let isNew = learn(tip)
        banner(lz("{0} 卖掉了{1}，回收 {2}💰（投入的 60%）\n💡 {3}", d.icon, d.name, fmt(cash), tip) + (isNew ? lz("（新感悟）") : ""), 5)
        sfx("Glass", 0.35)
    }

    func buyShare() {
        guard levelIndex >= Biz.shareNeedLv else {
            say(lz("🔒 Lv{0}「{1}」才能买股票", Biz.shareNeedLv + 1, levels[Biz.shareNeedLv].name))
            sfx("Funk", 0.25)
            return
        }
        guard s.shares < maxShares else { say(lz("Lv{0} 最多持有 {1} 股", levelIndex + 1, maxShares)); sfx("Funk", 0.25); return }
        let cost = shareBuyCost
        guard s.coins >= cost else { say(lz("金币不够买股票：{0}💰 一股", fmt(cost))); sfx("Funk", 0.25); return }
        s.coins -= cost
        s.shares += 1
        s.shareCost += cost
        if s.shares == 1 { diary(lz("第一次买股票：{0}💰 一股", fmt(cost))) }
        say(lz("📈 买入 1 股 {0}💰（含 2% 手续费）· 持有 {1} 股", fmt(cost), s.shares), 5)
        var tip = ""
        if s.sharePrice > Biz.shareBase * 1.3 {
            tip = lz("人人都在买的时候，价格已经不便宜了。")
        } else if s.sharePrice < Biz.shareBase * 0.75 {
            tip = lz("分红是慢的，但买得便宜，回报就高。")
        }
        if !tip.isEmpty, learn(tip) { banner(lz("💡 {0}（新感悟）", tip), 3.5) }
        sfx("Pop", 0.3)
    }

    func sellShare() {
        guard s.shares > 0 else { return }
        let avg = s.shareCost / s.shares
        let cash = shareSellCash
        s.shares -= 1
        s.shareCost -= avg
        s.coins += cash
        let pl = cash - avg
        if pl < 0 { s.totalLost += -pl }
        say(lz("📈 卖出 1 股 +{0}💰（{1} {2}）", fmt(cash), pl >= 0 ? lz("赚") : lz("亏"), fmt(abs(pl))), 5)
        let tip = pl < 0 ? lz("割肉的疼，是买在高处时埋下的。") : lz("落袋为安，也是一种本事。")
        if learn(tip) { banner(lz("💡 {0}（新感悟）", tip), 3.5) }
        sfx("Glass", 0.3)
    }

    /// 每期行情变动时，股价跟着羊价放大波动
    func stepShares(_ shock: Int) {
        var mood = s.shareMood * (1 + Double.random(in: -0.07...0.07))
        if shock != 0 { mood *= shock > 0 ? 1.15 : 0.85 }
        mood += 0.05 * (1 - mood)
        s.shareMood = min(1.5, max(0.65, mood))
        s.sharePrice = max(80, Biz.shareBase * pow(s.priceIndex, 1.5) * s.shareMood)
        s.shareHistory.append(s.sharePrice)
        if s.shareHistory.count > Market.historyCap { s.shareHistory.removeFirst(s.shareHistory.count - Market.historyCap) }
        stepEconomy(shock)
    }

    /// 年终现金不够时：卖完羊，再卖股票（9 折），最后按投入 5 折卖产业
    func fireSaleAssets() -> [String] {
        var sold: [String] = []
        var n = 0
        while s.coins < 0 && s.shares > 0 {
            let avg = s.shareCost / s.shares
            let cash = Int((s.sharePrice * 0.9).rounded())
            s.shares -= 1
            s.shareCost -= avg
            s.coins += cash
            s.totalLost += max(0, avg - cash)
            n += 1
        }
        if n > 0 { sold.append(lz("📈 {0} 股", n)) }
        while s.coins < 0,
              let d = Biz.all.filter({ bizLevel($0.id) > 0 }).min(by: { (s.bizSpent[$0.id] ?? 0) < (s.bizSpent[$1.id] ?? 0) }) {
            let spent = s.bizSpent[d.id] ?? 0
            let cash = Int(Double(spent) * Biz.fireSale)
            s.biz[d.id] = 0
            s.bizSpent[d.id] = 0
            bizAcc[d.id] = 0
            s.coins += cash
            s.totalLost += max(0, spent - cash)
            sold.append(d.icon + d.name)
        }
        sold += fireSaleProperty()
        return sold
    }

    func bizIntroCard() -> Choice {
        Choice(icon: "🏪", title: lzk("新玩法：经营产业"),
               body: lz("剪毛、卖羊是主动收入，一停手就没了。产业是会自己赚钱的资产：奶酪坊、民宿、车队、羊绒品牌、牧业股份……")
                   + lz("每 30 秒自动入账，收益摊到全年就是被动收入。被动收入 ≥ 支出，你就财务自由了。\n")
                   + lz("另外，四季从现在起跟着人生年份走：每年春夏秋冬各 15 分钟，冬天就在年终结算前，记得提前囤草料。"),
               options: [
                ChoiceOption(title: lzk("🏪 去看看产业"), detail: lz("第一个产业：羊毛作坊 {0}💰", Biz.all[0].price), result: lz("🏪 产业页打开了"),
                             insight: lz("资产，就是睡觉时也替你赚钱的东西。"), apply: { [weak self] in self?.onOpenBiz?() }),
                ChoiceOption(title: lzk("💰 先攒钱"), detail: lz("第一桶金最难"), result: lz("💰 先攒下第一桶金"),
                             insight: lz("先攒下第一桶金，再谈投资。"), apply: {}),
               ])
    }

    var bizRulesText: String {
        var lines = [lz("产业会自己赚钱：不用点，每 30 秒自动入账。被动收入 ≥ 总支出，就财务自由了。")]
        for d in Biz.all {
            lines.append(lz("• {0} {1}（Lv{2} · {3}💰 · 维护 {4}/时）：{5}", d.icon, d.name, d.needLv + 1, fmt(d.price), rateStr(d.upkeep), bizEffect(d, level: 1)))
        }
        lines.append(lz("• 📈 牧业股份（Lv{0}）：股价跟着羊价放大波动，每股每小时分红 {1} × 羊价，买卖各收 2% 手续费", Biz.shareNeedLv + 1, Int(Biz.shareDividend)))
        lines.append(lz("• 每个产业能升到 3 级（升 2 级花原价 80%，升 3 级花 150%）：收益 ×1.6 / ×2.3，维护费也涨"))
        lines.append(lz("• 主动卖出只回收投入的 60%；年终现金不够时：先贱卖羊，再卖股票（9 折），最后按投入 5 折卖产业"))
        lines.append(lz("• 四季跟着人生年份：每年春夏秋冬各 15 分钟。民宿夏天 ×2、冬天 ×0.3"))
        lines.append(lz("• 📊 每个产业都有「景气」：每 10 分钟随行情变一次。草原经济会在繁荣 / 平稳 / 衰退之间轮转，每段 1.5–4 年，转向前大约 20 分钟会有预测"))
        lines.append(lz("• 风险 ●○○○○ 越多，收入起伏越大：风电场、奶茶铺最稳；直播带货、草原度假村大起大落"))
        lines.append(lz("• 产业会遇到大事：爆单、差评、停业整顿……收入翻倍或腰斩一阵子；声望越高，好事越多"))
        lines.append(lz("• 快车道：被动收入跌到支出的 90% 以下有 5 分钟缓冲，回到 95% 就保住了"))
        lines.append(lz("• 梦想页有「衰退压力测试」：看看经济不好时还能不能自由，再决定要不要花掉那笔钱"))
        return lines.joined(separator: "\n")
    }
}

// MARK: - 牧场：栅栏边的产业小图标
extension PastureView {
    func drawBizIcons(_ g: Game, t: CGFloat) {
        let ids = g.ownedIconIds
        bizIconRects = []
        bizIconIds = ids
        for (k, id) in ids.enumerated() {
            let (x, y) = g.bizIconPos(k)
            let icon = id == "stock" ? "📈" : (Biz.def(id)?.icon ?? "🏪")
            let lv = id == "stock" ? 0 : g.bizLevel(id)
            let hit = NSRect(x: x - 13, y: y - 16, width: 26, height: 30)
            let hover = g.hoverPoint.map(hit.contains) ?? false
            let face = NSRect(x: x - 10.5, y: y - 9.5, width: 21, height: 21)
            iconButton(icon, in: face, accent: id == "stock" ? rgb(0.64, 0.77, 0.70) : PastureUI.cream, hover: hover)
            for d in 0..<lv {
                let offset = (CGFloat(d) - CGFloat(lv - 1) / 2) * 5
                let dot = NSBezierPath(ovalIn: NSRect(x: x + offset - 2, y: y - 14.5, width: 4, height: 4))
                PastureUI.honey.setFill()
                dot.fill()
                PastureUI.woodShadow.setStroke()
                dot.lineWidth = 0.6
                dot.stroke()
            }
            bizIconRects.append(hit)
        }
    }

    func bizIconTip(_ g: Game, _ k: Int) -> String {
        guard bizIconIds.indices.contains(k) else { return "" }
        let id = bizIconIds[k]
        if id == "stock" {
            return lz("📈 牧业股份 {0} 股 · 分红 +{1}/时 · 点开产业页", g.s.shares, rateStr(g.shareDividendPerHour))
        }
        guard let d = Biz.def(id) else { return "" }
        let inc = g.bizIncome(d)
        return lz("{0} {1} {2} 级 · ", d.icon, d.name, g.bizLevel(id)) + (inc > 0 ? lz("+{0}/时", rateStr(inc)) : g.bizEffect(d, level: g.bizLevel(id)))
            + lz(" · 维护 -{0}/时 · 点开产业页", rateStr(g.bizUpkeep(d)))
    }
}

// MARK: - 财富庄园窗口：🏪 产业页
extension WealthView {
    func drawBiz(_ g: Game, _ r: NSRect, t: CGFloat) {
        bizHits = []
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.55, 0.45), blue = rgb(0.5, 0.85, 1)
        let sumH: CGFloat = 58
        let sum = NSRect(x: r.minX, y: r.maxY - sumH, width: r.width, height: sumH)
        let sp = NSBezierPath(roundedRect: sum, xRadius: 12, yRadius: 12)
        NSColor(white: 1, alpha: 0.06).setFill()
        sp.fill()
        gold.withAlphaComponent(0.35).setStroke()
        sp.lineWidth = 1
        sp.stroke()
        let ep = g.s.econPhase
        let items: [(String, String, NSColor)] = [
            (lz("被动收入（当前景气）"), "+" + rateStr(g.passivePerHour) + lz("/时"), green),
            (lz("总支出"), "-" + rateStr(g.expensePerHour) + lz("/时"), red),
            (lz("🏝 财务自由"), "\(Int((g.freedom * 100).rounded()))%", blue),
            (lz("📉 衰退时"), "\(Int((g.stressFreedom * 100).rounded()))%", g.stressFreedom >= 1 ? green : rgb(1, 0.72, 0.35)),
            (lz("📊 草原经济"), Econ.phaseIcon(ep) + " \(Int((g.s.econ * 100).rounded()))%", ep > 0 ? green : (ep < 0 ? red : blue)),
            (lz("产业 + 股票估值"), fmt(g.bizValue) + "💰", gold),
        ]
        // 右边：两页切换
        let tabW: CGFloat = 150
        let cw = (sum.width - tabW - 10) / CGFloat(items.count)
        for (i, it) in items.enumerated() {
            let cx = sum.minX + cw * (CGFloat(i) + 0.5)
            let (v, vf, _) = hudFit(it.1, cw - 8, size: 16) { gameFont($0, .heavy) }
            drawText(v, center: NSPoint(x: cx, y: sum.midY + 8), size: vf.pointSize / langFontScale, color: it.2)
            let (l, lf, _) = hudFit(it.0, cw - 6, size: 10.5) { gameFont($0, .semibold) }
            drawText(l, center: NSPoint(x: cx, y: sum.midY - 14), size: lf.pointSize / langFontScale, color: NSColor(white: 1, alpha: 0.6), weight: .semibold)
        }
        for (k, ids) in Biz.pages.enumerated() {
            let owned = ids.filter { g.bizLevel($0) > 0 }.count + (k == 1 && g.s.shares > 0 ? 1 : 0)
            let total = ids.count + (k == 1 ? 1 : 0)
            let tr = NSRect(x: sum.maxX - tabW - 6, y: sum.maxY - 6 - CGFloat(k + 1) * 23 - CGFloat(k) * 2, width: tabW, height: 22)
            let label = (k == 0 ? lz("🌱 起步产业") : lz("🏗 大产业 · 投资")) + " \(owned)/\(total)"
            bizButton(tr, label, enabled: true, style: bizPage == k ? 0 : 1)
            bizHits.append((tr, "page:\(k)"))
        }

        let gap: CGFloat = 10
        let gridTop = sum.minY - 12
        let cols = 4, rows = 2
        let cwid = (r.width - gap * CGFloat(cols - 1)) / CGFloat(cols)
        let chei = (gridTop - r.minY - gap * CGFloat(rows - 1)) / CGFloat(rows)
        func cell(_ k: Int, span: Int = 1) -> NSRect {
            let col = k % cols, row = k / cols
            return NSRect(x: r.minX + CGFloat(col) * (cwid + gap), y: gridTop - CGFloat(row + 1) * chei - CGFloat(row) * gap,
                          width: cwid * CGFloat(span) + gap * CGFloat(span - 1), height: chei)
        }
        let page = min(max(0, bizPage), Biz.pages.count - 1)
        let ids = Biz.pages[page]
        for (k, id) in ids.enumerated() {
            if let d = Biz.def(id) { drawBizCard(g, d, cell(k)) }
        }
        if page == 1 {
            drawStockCard(g, cell(ids.count))
            drawEconCard(g, cell(ids.count + 1, span: cols - 1))
        }
        drawToast(g)
    }

    func bizButton(_ r: NSRect, _ title: String, enabled: Bool, style: Int) {
        let seed = Int(r.minX) * 7 + Int(r.minY) * 3
        let font = gameFont(11, .heavy)
        if !enabled {
            overlayTab(title, in: r, enabled: false, onPaper: false)
            return
        }
        let pal: (NSColor, NSColor, NSColor)
        switch style {
        case 1: pal = (PastureUI.cream, PastureUI.paperShadow, PastureUI.mutedInk)
        case 2: pal = (rgb(0.75, 0.34, 0.26), rgb(0.58, 0.23, 0.18), rgb(0.37, 0.16, 0.11))
        default: pal = (rgb(0.41, 0.53, 0.29), rgb(0.31, 0.42, 0.22), rgb(0.19, 0.30, 0.13))
        }
        let face = inkButton(r, top: pal.0, bottom: pal.1, edge: pal.2, seed: seed, radius: 8)
        let c = NSPoint(x: face.midX, y: face.midY)
        let title = fitLine(title, font, face.width - 8)
        inkText(title, center: c, font: font, color: style == 1 ? PastureUI.ink : PastureUI.cream, outline: nil)
    }

    private func cardFrame(_ r: NSRect, owned: Bool, unlocked: Bool) {
        woodPanel(r, radius: 12, dark: true, stitch: owned, nails: false)
        let p = wobblyPath(r, radius: 12, amp: 0.8, seed: Int(r.width.rounded()) * 31 + Int(r.height.rounded()))
        if owned {
            inkStroke(p, gold, 1.6)
        } else if !unlocked {
            NSColor(white: 0, alpha: 0.3).setFill()
            p.fill()
        }
    }

    func drawBizCard(_ g: Game, _ d: BizDef, _ r: NSRect) {
        currentCardRight = r.maxX - 12
        let lv = g.bizLevel(d.id)
        let unlocked = g.bizUnlocked(d)
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.55, 0.45)
        let dim = NSColor(white: 1, alpha: 0.6), warn = rgb(1, 0.72, 0.35)
        cardFrame(r, owned: lv > 0, unlocked: unlocked)
        let x = r.minX + 12
        let top = r.maxY - 36
        drawEmoji(unlocked ? d.icon : "🔒", at: NSPoint(x: x + 14, y: top + 12), size: 24, flip: false, alpha: unlocked ? 1 : 0.6)
        txt(d.name, x + 34, top + 4, 13.5, unlocked ? .white : NSColor(white: 1, alpha: 0.5), weight: .heavy)
        txt(Biz.stars(lv), r.maxX - 12, top + 5, 12, gold, weight: .bold, right: true)
        para(d.desc, NSRect(x: x, y: top - 40, width: r.width - 24, height: 38), 10.5, NSColor(white: 1, alpha: 0.6))
        var y = top - 58
        let fullW = r.width - 24
        let floorY = r.minY + 10 + 28 + 6          // 底部按钮上沿再留一点
        let riskW = riskTagWidth(g, d) + 10
        /// 一行字：放得下照常画；放不下先按「 · 」折成两行（下面还有地方时），再不行就缩小、截断。
        /// reserve = 右边要让出来的宽度（景气标签画在维护那一行的右边）；after = 后面还要画几行
        func line(_ s: String, _ c: NSColor, _ size: CGFloat = 11.5, _ w: NSFont.Weight = .bold,
                  reserve: CGFloat = 0, after: Int = 1) {
            let maxW = fullW - reserve
            let f = gameFont(size, w)
            if GameIcons.textSize(s, with: [.font: f]).width > maxW, s.contains(" · "),
               y - 18 * CGFloat(after + 1) >= floorY {
                // 按「 · 」分段，尽量往第一行塞
                let parts = s.components(separatedBy: " · ")
                var first = parts[0], k = 1
                while k < parts.count,
                      GameIcons.textSize(first + " · " + parts[k], with: [.font: f]).width <= maxW {
                    first += " · " + parts[k]
                    k += 1
                }
                if k < parts.count {
                    hudText(first, x: x, y: y, maxW: maxW, size: size, color: c, minScale: 0.85) { gameFont($0, w) }
                    y -= 16
                    hudText(parts[k...].joined(separator: " · "), x: x, y: y, maxW: maxW, size: size, color: c,
                            minScale: 0.8) { gameFont($0, w) }
                    y -= 18
                    return
                }
            }
            hudText(s, x: x, y: y, maxW: maxW, size: size, color: c, minScale: 0.8) { gameFont($0, w) }
            y -= 18
        }
        if !unlocked {
            line(lz("🔒 Lv{0}「{1}」解锁", d.needLv + 1, levels[d.needLv].name), dim)
            line(lz("价格 {0}💰", fmt(d.price)), NSColor(white: 1, alpha: 0.45), 11, .semibold)
            line(g.bizEffect(d, level: 1), NSColor(white: 1, alpha: 0.45), 10.5, .semibold, after: 0)
        } else if lv == 0 {
            line(g.bizEffect(d, level: 1), gold, after: 2)
            riskTag(g, d, y)
            line(lz("维护 -{0}/时", rateStr(g.bizUpkeep(d, level: 1))), red, 11, .semibold, reserve: riskW)
            let net = g.bizIncome(d, level: 1, avg: true) - g.bizUpkeep(d, level: 1)
            if d.kind == .wool || d.kind == .land {
                line(lz("不直接产钱：放大你的主动收入"), dim, 10.5, .semibold)
            } else if net > 0 {
                line(lz("约 {0} 小时回本（全年平均）", Int(ceil(Double(d.price) / net))), green, 10.5, .semibold)
            } else {
                line(lz("⚠️ 现在条件不够，买了也赚不到钱"), warn, 10.5, .semibold)
            }
        } else {
            let inc = g.bizIncome(d)
            if d.kind != .wool && d.kind != .land {
                line(lz("收益 +{0}/时", rateStr(inc)), green, after: 2)
            } else {
                line(g.bizEffect(d, level: lv), gold, after: 2)
            }
            riskTag(g, d, y)
            line(lz("维护 -{0}/时", rateStr(g.bizUpkeep(d))), red, 11, .semibold, reserve: riskW)
            let season = g.currentSeason
            let ev = g.s.bizEvText[d.id] ?? ""
            if (g.s.bizEvLeft[d.id] ?? 0) > 0 && !ev.isEmpty {
                let em = g.s.bizEvMult[d.id] ?? 1
                line((em >= 1 ? "🎉 " : "⚡ ") + lzShow(ev) + lz(" · 还剩 {0} 分钟", Int(ceil((g.s.bizEvLeft[d.id] ?? 0) / 60))), em >= 1 ? green : warn, 10.5, .semibold)
            } else if d.kind == .cheese && g.adults.count < 4 {
                line(lz("⚠️ 大羊不到 4 只，停工了"), warn, 10.5, .semibold)
            } else if d.kind == .brand && g.adults.count < 10 {
                line(lz("⚠️ 大羊不到 10 只，只有 3 成产量"), warn, 10.5, .semibold)
            } else if d.kind == .inn || d.kind == .horse || d.kind == .resort {
                let tb = d.kind == .inn ? Biz.innSeason : (d.kind == .horse ? Biz.horseSeason : Biz.resortSeason)
                line(lz("现在{0}天 ×{1}", season.name, rateStr(tb[season.rawValue])), season == .summer ? green : dim, 10.5, .semibold)
            } else if lv < Biz.maxLevel {
                line(lz("下一级：{0}", g.bizEffect(d, level: lv + 1)), dim, 10.5, .semibold, after: 0)
            }
        }

        let bh: CGFloat = 28, by = r.minY + 10
        var mainW = r.width - 24
        if lv > 0 {
            let sellR = NSRect(x: r.maxX - 12 - 72, y: by, width: 72, height: bh)
            let key = "sell:\(d.id)"
            let confirming = pendingSell == key && Date().timeIntervalSince(pendingSellAt) < 3
            bizButton(sellR, confirming ? lz("确认卖出？") : lz("卖 {0}", fmt(g.bizResale(d))), enabled: true, style: confirming ? 2 : 1)
            bizHits.append((sellR, key))
            mainW -= 80
        }
        let mainR = NSRect(x: x, y: by, width: mainW, height: bh)
        if let cost = g.bizNextCost(d) {
            let can = unlocked && g.s.coins >= cost
            bizButton(mainR, (lv == 0 ? lz("买入 ") : lz("升级 ")) + "\(fmt(cost))💰", enabled: can, style: 0)
            if can { bizHits.append((mainR, "buy:\(d.id)")) }
        } else {
            bizButton(mainR, lz("★ 已满级"), enabled: false, style: 0)
        }
    }

    /// 卡片上：风险点 + 现在的景气（画在当前行的右边）
    private func riskTagText(_ g: Game, _ d: BizDef) -> String? {
        guard let rk = Econ.risk[d.id] else { return nil }
        let m = g.bizMoodShown(d.id)
        let arrow = m >= 1.05 ? "▲" : (m <= 0.95 ? "▼" : "")
        return Econ.dots(rk.risk) + lz(" 景气 {0}%", Int((m * 100).rounded())) + arrow
    }

    /// 景气标签占多宽（维护那一行要给它让位置）
    func riskTagWidth(_ g: Game, _ d: BizDef) -> CGFloat {
        guard let s = riskTagText(g, d) else { return 0 }
        return min(120, ceil(GameIcons.textSize(s, with: [.font: gameFont(9.5, .bold)]).width))
    }

    func riskTag(_ g: Game, _ d: BizDef, _ y: CGFloat) {
        guard let s = riskTagText(g, d) else { return }
        let m = g.bizMoodShown(d.id)
        let col = m >= 1.05 ? rgb(0.55, 0.95, 0.45) : (m <= 0.95 ? rgb(1, 0.6, 0.45) : NSColor(white: 1, alpha: 0.7))
        hudText(s, x: currentCardRight, y: y, maxW: 120, size: 9.5, color: col, right: true) { gameFont($0, .bold) }
    }

    func drawStockCard(_ g: Game, _ r: NSRect) {
        let unlocked = g.levelIndex >= Biz.shareNeedLv
        let owned = g.s.shares > 0
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.55, 0.45), dim = NSColor(white: 1, alpha: 0.6)
        cardFrame(r, owned: owned, unlocked: unlocked)
        let x = r.minX + 12
        let top = r.maxY - 36
        drawEmoji(unlocked ? "📈" : "🔒", at: NSPoint(x: x + 14, y: top + 12), size: 24, flip: false, alpha: unlocked ? 1 : 0.6)
        txt(lz("牧业公司股份"), x + 34, top + 4, 13.5, unlocked ? .white : NSColor(white: 1, alpha: 0.5), weight: .heavy)
        txt(lz("{0}/{1} 股", g.s.shares, g.maxShares), r.maxX - 12, top + 5, 11, gold, weight: .bold, right: true)

        let h = Array(g.s.shareHistory.suffix(24))
        let prev = h.count >= 2 ? h[h.count - 2] : g.s.sharePrice
        let col = g.s.sharePrice >= prev ? green : red
        txt(lz("{0}💰/股", fmt(g.sharePriceInt)), x, top - 26, 17, col, weight: .heavy, mono: true)
        txt(Market.signedPct(prev > 0 ? g.s.sharePrice / prev - 1 : 0), r.maxX - 12, top - 22, 11.5, col, weight: .bold, right: true)

        let cr = NSRect(x: x, y: top - 70, width: r.width - 24, height: 36)
        if h.count >= 2 {
            let lo = h.min() ?? 0, hi = max((h.max() ?? 1), lo + 1)
            func pt(_ i: Int) -> NSPoint {
                NSPoint(x: cr.minX + cr.width * CGFloat(i) / CGFloat(h.count - 1), y: cr.minY + cr.height * CGFloat((h[i] - lo) / (hi - lo)))
            }
            let path = NSBezierPath()
            path.move(to: pt(0))
            for i in 1..<h.count { path.line(to: pt(i)) }
            col.setStroke()
            path.lineWidth = 1.6
            path.lineJoinStyle = .round
            path.stroke()
        } else {
            txt(lz("股价每 10 分钟随行情变一次"), cr.minX, cr.midY - 6, 10.5, dim, weight: .semibold)
        }
        var y = cr.minY - 18
        if !unlocked {
            txt(lz("🔒 Lv{0}「{1}」解锁", Biz.shareNeedLv + 1, levels[Biz.shareNeedLv].name), x, y, 11, dim, weight: .bold)
        } else {
            txt(lz("分红 +{0}/股·时", rateStr(Biz.shareDividend * g.s.priceIndex)), x, y, 11, green, weight: .bold)
            y -= 17
            if owned {
                let pl = g.shareValue - g.s.shareCost
                txt(lz("市值 {0} · ", fmt(g.shareValue)) + (pl >= 0 ? lz("浮盈 +") : lz("浮亏 ")) + fmt(pl), x, y, 11, pl >= 0 ? green : red, weight: .bold)
            } else {
                txt(lz("股价跟着羊价放大波动"), x, y, 10.5, dim, weight: .semibold)
            }
        }
        let bh: CGFloat = 28, by = r.minY + 10
        let bw = (r.width - 24 - 8) / 2
        let buyR = NSRect(x: x, y: by, width: bw, height: bh)
        let sellR = NSRect(x: x + bw + 8, y: by, width: bw, height: bh)
        let canBuy = unlocked && g.s.shares < g.maxShares && g.s.coins >= g.shareBuyCost
        bizButton(buyR, lz("买 1 股 {0}", fmt(g.shareBuyCost)), enabled: canBuy, style: 0)
        if canBuy { bizHits.append((buyR, "share+")) }
        bizButton(sellR, lz("卖 1 股 {0}", fmt(g.shareSellCash)), enabled: owned, style: 1)
        if owned { bizHits.append((sellR, "share-")) }
    }

    /// 窗口里也能看到操作反馈（牧场的横幅 / 气泡）
    func drawToast(_ g: Game) {
        let now = Date()
        var text = ""
        var al: CGFloat = 1
        let age = now.timeIntervalSince(g.bannerBorn)
        if age < g.bannerLife && !g.bannerText.isEmpty {
            text = g.bannerText
            al = CGFloat(age > g.bannerLife - 0.5 ? max(0, (g.bannerLife - age) / 0.5) : 1)
        } else if now < g.bubbleUntil && !g.bubble.isEmpty {
            text = g.bubble
        }
        guard !text.isEmpty else { return }
        let ps = NSMutableParagraphStyle()
        ps.alignment = .center
        ps.lineSpacing = 2
        let a = gameAttributedText(text, attributes: [
            .font: gameFont(13, .heavy),
            .foregroundColor: PastureUI.ink.withAlphaComponent(al),
            .paragraphStyle: ps,
        ])
        let br = a.boundingRect(with: NSSize(width: 520, height: 400), options: [.usesLineFragmentOrigin, .usesFontLeading])
        let w = ceil(br.width) + 40, h = ceil(br.height) + 22
        let box = NSRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2 - 40, width: w, height: h)
        parchment(box, radius: 10, alpha: 0.98 * al)
        a.draw(in: NSRect(x: box.minX + 20, y: box.minY + 11, width: w - 40, height: h - 22))
    }
}
