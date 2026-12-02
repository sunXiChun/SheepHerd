// 放羊 · 第 7 轮：人生三值
// ❤️ 幸福 · ⭐ 声望 · 房子和车要花钱买：自住自开是负债，出租才是资产 · 度假 · 累倒 · 人生抉择卡
import Cocoa

enum Life {
    static let housePrice: [Int] = [0, 400, 1000, 2500, 6000, 12000, 25000, 50000]
    static let carPrice: [Int] = [80, 300, 800, 2000, 5000, 12000, 30000, 60000]
    static let rentRate = 0.02          // 租房住：每小时交房价的 2%
    static let houseYield = 0.045       // 房子出租：每小时收房价的 4.5%
    static let houseUpkeep = 0.01
    static let houseValue = 0.8         // 估值和卖价：房价 8 成
    static let houseFire = 0.6          // 被逼贱卖：6 成
    static let carUpkeep = 0.03
    static let carYield = 0.035
    static let carValue = 0.5           // 一落地只值一半
    static let carFire = 0.4
    static let homeHappy: [Double] = [0, 3, 6, 10, 14, 18, 22, 26]
    static let carHappy: [Double] = [2, 3, 4, 6, 8, 10, 12, 14]
    static let overwork = 25.0
    static let payEvery: Double = 30

    /// 抉择卡选项对幸福 / 声望的影响：(标题开头, 是否整句匹配, ❤️, ⭐)
    static let optionEffects: [(String, Bool, Double, Double)] = [
        ("🔎 找失主", false, 2, 8),
        ("❤️ 捐", false, 3, 10),
        ("🪙 捐", false, 1, 4),
        ("🚪 不捐", false, 0, -3),
        ("🤝 借给他", false, 1, 6),
        ("🪙 借一半", false, 0, 3),
        ("🙅 婉拒", false, -1, -2),
        ("🧾 照章交税", false, 0, 3),
        ("🏫 上好学校", false, 6, 3),
        ("🏠 上镇上", false, 4, 0),
        ("🔑 租一辆", false, 3, 0),
        ("🐕 领养", false, 6, 0),
        ("🐎 押", false, 2, 0),
        ("🔥 押一半", false, 3, -1),
        ("🤝 入股", false, 0, 2),
        ("😱 跟着抛售", false, -4, 0),
        ("💰 用存款付", true, -6, 0),
        ("🏦 找信用社借", true, -6, 0),
        ("💀 找老马借", true, -8, 0),
        ("🙅 不干", true, 1, 2),
    ]
}

extension Game {
    // MARK: 房和车
    func ownsHome(_ i: Int) -> Bool { i == 0 || s.homesOwned.contains(i) }
    func ownsCar(_ i: Int) -> Bool { s.carsOwned.contains(i) }
    func rentFor(_ i: Int) -> Double {
        guard s.lifeIntro, i > 0, i < Life.housePrice.count, !ownsHome(i) else { return 0 }
        return Double(Life.housePrice[i]) * Life.rentRate
    }
    func homeCostIfLive(_ i: Int) -> Double {
        let k = min(max(0, i), Finance.livingCost.count - 1)
        return Finance.livingCost[k] * priceLevel + rentFor(k)
    }
    var homeRentCost: Double { rentFor(homeIndex) }
    func houseIncome(_ i: Int) -> Double { Double(Life.housePrice[i]) * Life.houseYield }
    func carIncome(_ i: Int) -> Double { Double(Life.carPrice[i]) * Life.carYield }
    var homeRentIncome: Double { s.homesOwned.filter { $0 > 0 && $0 != homeIndex }.reduce(0) { $0 + houseIncome($1) } }
    var carRentIncome: Double { s.carsOwned.filter { $0 != s.carUse }.reduce(0) { $0 + carIncome($1) } }
    var propertyIncome: Double { homeRentIncome + carRentIncome }
    var propertyUpkeep: Double {
        s.homesOwned.filter { $0 > 0 }.reduce(0) { $0 + Double(Life.housePrice[$1]) * Life.houseUpkeep }
            + s.carsOwned.reduce(0) { $0 + Double(Life.carPrice[$1]) * Life.carUpkeep }
    }
    var propertyValue: Int {
        s.homesOwned.filter { $0 > 0 }.reduce(0) { $0 + Int(Double(Life.housePrice[$1]) * Life.houseValue) }
            + s.carsOwned.reduce(0) { $0 + Int(Double(Life.carPrice[$1]) * Life.carValue) }
    }

    // MARK: 幸福与声望
    var happyGrowth: Double { s.happy < 30 ? 0.85 : (s.happy > 75 ? 1.1 : 1) }
    var repInnMult: Double { 0.7 + 0.6 * s.rep / 100 }
    var repRateAdj: Double { s.rep >= 70 ? -0.01 : (s.rep < 20 ? 0.01 : 0) }
    var vacationCost: Int { 40 * lvK }
    var canVacation: Bool { s.lastVacation != s.year }
    var repTitle: String {
        let v = s.rep
        return v >= 80 ? lz("德高望重") : (v >= 60 ? lz("受人尊敬") : (v >= 35 ? lz("普通牧民") : (v >= 15 ? lz("名声一般") : lz("名声扫地"))))
    }

    /// 幸福的目标值：幸福会慢慢靠近它
    var lifeFactors: [(String, Double)] {
        var f: [(String, Double)] = [(lz("🙂 基础"), 45)]
        let hb = Life.homeHappy[min(homeIndex, Life.homeHappy.count - 1)]
        if hb > 0 { f.append((lz("{0} 住{1}", home.house, home.houseName), hb)) }
        if homeIndex > 0 && ownsHome(homeIndex) { f.append((lz("🔑 住自己的房子"), 4)) }
        if s.carUse >= 0 && s.carUse < levels.count {
            f.append((lz("{0} 开{1}", levels[s.carUse].car, levels[s.carUse].carName), Life.carHappy[s.carUse]))
        } else if s.cars > 0 {
            f.append((lz("🚗 有车开"), 4))
        }
        if s.perks.contains("dog") { f.append((lz("🐕 牧羊犬陪着"), 4)) }
        if s.perks.contains("school") { f.append((lz("🎒 孩子在上学"), 3)) }
        if freedom >= 1 {
            f.append((lz("🏝 财务自由"), 10))
        } else if freedom >= 0.5 {
            f.append((lz("🏝 自由过半"), 4))
        }
        if debtRatio > 0.5 {
            f.append((lz("🏦 负债太重"), -12))
        } else if debtRatio > 0.3 {
            f.append((lz("🏦 负债不轻"), -5))
        }
        if s.workLoad > Life.overwork { f.append((lz("💼 太拼了，没空陪家人"), -8)) }
        if expensePerHour > 0 && runwayYears < 1 { f.append((lz("🛟 没有应急金"), -6)) }
        if hungry { f.append((lz("😣 羊在挨饿"), -5)) }
        if s.perks.contains("elder") { f.append((lz("🎖 村里事多"), -4)) }
        if married { f.append((lz("💑 有家人陪伴"), 6)) }
        if s.focus == 3 { f.append((lz("❤️ 这十年多陪家人"), 5)) }
        if s.dreamDone.count > 0 { f.append((lz("🌟 梦想实现了"), 8)) }
        if s.retired { f.append((lz("🌅 退休了，不用操心"), 6)) }
        if isAway { f.append((s.awayWhy == "home" ? lz("🕯 在老家陪阿爸") : lz("🏥 在住院"), -12)) }
        if s.perks.contains("regret") { f.append((lz("💔 没见上阿爸最后一面"), -6)) }
        if s.perks.contains("peace") { f.append((lz("🕯 陪阿爸走完了最后一程"), 3)) }
        if s.perks.contains("frail") { f.append((lz("🩹 落下了病根"), -3)) }
        return f
    }

    var happyTarget: Double { min(100, max(0, lifeFactors.reduce(0) { $0 + $1.1 })) }

    func adjHappy(_ d: Double, show: Bool = true) {
        s.happy = min(100, max(0, s.happy + d))
        if show && abs(d) >= 1 {
            float("❤️\(d > 0 ? "+" : "")\(Int(d.rounded()))", W - 118, H - 126, d > 0 ? .systemPink : .systemRed, 12)
        }
    }

    func adjRep(_ d: Double, show: Bool = true) {
        s.rep = min(100, max(0, s.rep + d))
        if show && abs(d) >= 1 {
            float("⭐\(d > 0 ? "+" : "")\(Int(d.rounded()))", W - 62, H - 126, d > 0 ? .systemYellow : .systemOrange, 12)
        }
    }

    func lifeDelta(_ h: Double, _ r: Double) -> String {
        var parts: [String] = []
        if h != 0 { parts.append("❤️\(h > 0 ? "+" : "")\(Int(h))") }
        if r != 0 { parts.append("⭐\(r > 0 ? "+" : "")\(Int(r))") }
        return parts.isEmpty ? "" : "  " + parts.joined(separator: " ")
    }

    /// 选了抉择卡的某个选项后
    func applyOptionLife(_ title: String) -> String {
        guard s.lifeIntro,
              case let raw = lzRaw(title),
              let e = Life.optionEffects.first(where: { $0.1 ? raw == $0.0 : raw.hasPrefix($0.0) }) else { return "" }
        adjHappy(e.2)
        adjRep(e.3)
        return lifeDelta(e.2, e.3)
    }

    /// 当初的决定揭晓时
    func lifeOnReveal(_ text: String, good: Bool) {
        guard s.lifeIntro else { return }
        adjHappy(good ? 2 : -4)
    }

    // MARK: 每帧
    func tickLife(_ dt: Double) {
        if s.riskIntro && !s.lifeIntro && introReady(6) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.lifeIntro = true
            queueChoice(lifeIntroCard(), after: 3)
        }
        s.happy = min(100, max(0, s.happy + (happyTarget - s.happy) * min(1, dt / 1800)))
        s.workLoad = max(0, s.workLoad - s.workLoad * min(1, dt / 1800))

        let inc = propertyIncome
        if inc > 0 { propAcc += inc * dt / 3600 }
        propPayTimer += dt
        if propPayTimer >= Life.payEvery {
            propPayTimer = 0
            if propAcc >= 1 {
                let n = Int(propAcc)
                propAcc -= Double(n)
                s.coins += n
                s.totalEarned += n
                recordIncome(n, Cat.rent)
                float("🏠 +\(n)", 72, H - 80, gold, 11, life: 1.4)
            }
        }
        if s.lifeIntro && s.happy < 15 && s.burnoutYear != s.year && choice == nil && choiceQueue.isEmpty
            && !wolfActive && tutorialStep == nil {
            s.burnoutYear = s.year
            queueChoice(burnoutCard(), after: 1)
        }
    }

    // MARK: 操作
    func lifeAction(_ a: String) {
        let parts = a.split(separator: ":").map(String.init)
        guard let verb = parts.first else { return }
        let i = parts.count > 1 ? (Int(parts[1]) ?? -1) : -1
        switch verb {
        case "hbuy": buyHome(i)
        case "hmove": moveHome(i)
        case "hsell": sellHome(i)
        case "cbuy": buyCar(i)
        case "cuse": useCar(i)
        case "crent": rentCar(i)
        case "csell": sellCar(i)
        case "vacation": takeVacation()
        default: break
        }
        save()
    }

    func buyHome(_ i: Int, quiet: Bool = false) {
        guard i > 0, i < levels.count, !ownsHome(i) else { return }
        let L = levels[i]
        guard i <= levelIndex else { say(lz("🔒 Lv{0}「{1}」才能买{2}", i + 1, L.name, L.houseName)); sfx("Funk", 0.25); return }
        let price = Life.housePrice[i]
        guard s.coins >= price else { say(lz("金币不够：{0}要 {1}💰", L.houseName, fmt(price))); sfx("Funk", 0.25); return }
        s.coins -= price
        s.homesOwned.append(i)
        adjRep(Double(max(1, i / 2)), show: !quiet)
        diary(lz("买下{0}（{1}💰）", L.houseName, fmt(price)))
        guard !quiet else { return }
        let live = i == homeIndex
        let tip = live ? lz("房子是用来住的，也是一笔被锁住的钱。") : lz("同一套房子，出租是资产，自住是负债。")
        let isNew = learn(tip)
        let upkeep = rateStr(Double(price) * Life.houseUpkeep)
        let detail = live ? lz("你住在这里，从此不交房租（省 {0}/时），维护 -{1}/时", rateStr(Double(price) * Life.rentRate), upkeep)
            : lz("租出去了：每小时收租 +{0}，维护 -{1}", rateStr(houseIncome(i)), upkeep)
        banner(lz("{0} 买下了{1}！\n{2}\n房子按房价 8 成估值，卖掉也只拿回 8 成\n💡 {3}", L.house, L.houseName, detail, tip) + (isNew ? lz("（新感悟）") : ""), 6)
        confetti()
        sfx("Hero", 0.4)
    }

    func sellHome(_ i: Int) {
        guard i > 0, s.homesOwned.contains(i) else { return }
        let L = levels[i]
        let cash = Int(Double(Life.housePrice[i]) * Life.houseValue)
        s.homesOwned.removeAll { $0 == i }
        s.coins += cash
        diary(lz("卖掉{0}，拿回 {1}💰", L.houseName, fmt(cash)))
        let live = i == homeIndex
        let tip = live ? lz("卖掉自住的房子，从此每个月都要交房租。") : lz("卖掉资产换来现金，也卖掉了以后的现金流。")
        let isNew = learn(tip)
        banner(lz("{0} 卖掉了{1}，拿回 {2}💰（房价的 8 成）", L.house, L.houseName, fmt(cash))
               + (live ? lz("\n你还住在这里，但从今天起要交房租 {0}/时", rateStr(rentFor(i))) : "")
               + "\n💡 \(tip)" + (isNew ? lz("（新感悟）") : ""), 5)
        sfx("Glass", 0.35)
    }

    func addCar(_ i: Int) {
        guard i >= 0, i < levels.count, !s.carsOwned.contains(i) else { return }
        s.carsOwned.append(i)
        if s.carUse < 0 { s.carUse = i }
        adjRep(Double(1 + i / 2))
        adjHappy(5)
    }

    func buyCar(_ i: Int) {
        guard i >= 0, i < levels.count, !ownsCar(i) else { return }
        let L = levels[i]
        guard i <= levelIndex else { say(lz("🔒 Lv{0}「{1}」才能买{2}", i + 1, L.name, L.carName)); sfx("Funk", 0.25); return }
        let price = Life.carPrice[i]
        guard s.coins >= price else { say(lz("金币不够：{0}要 {1}💰", L.carName, fmt(price))); sfx("Funk", 0.25); return }
        s.coins -= price
        addCar(i)
        diary(lz("买了{0}（{1}💰）", L.carName, fmt(price)))
        let used = s.carUse == i
        let tip = used ? lz("车一开出门，就在贬值。") : lz("车拿去跑运输，才勉强算资产。")
        let isNew = learn(tip)
        let upkeep = rateStr(Double(price) * Life.carUpkeep)
        let detail = used ? lz("自己开：幸福 +{0}，维护 -{1}/时", Int(Life.carHappy[i]), upkeep)
            : lz("你已经有车开了，这辆拿去出租：+{0}/时，维护 -{1}/时", rateStr(carIncome(i)), upkeep)
        banner(lz("{0} 买下了{1}！\n{2}\n车一落地只值一半价钱\n💡 {3}", L.car, L.carName, detail, tip) + (isNew ? lz("（新感悟）") : ""), 6)
        sfx("Hero", 0.4)
    }

    func useCar(_ i: Int) {
        guard ownsCar(i) else { return }
        let old = s.carUse
        s.carUse = i
        say(lz("{0} 以后开{1}", levels[i].car, levels[i].carName) + (old >= 0 && old != i ? lz("，{0}拿去出租", levels[old].carName) : ""), 5)
        sfx("Pop", 0.3)
    }

    func rentCar(_ i: Int) {
        guard s.carUse == i else { return }
        s.carUse = -1
        let tip = lz("车拿去跑运输，才勉强算资产。")
        let isNew = learn(tip)
        banner(lz("{0} {1}拿去出租了：+{2}/时\n维护 -{3}/时，赚得不多", levels[i].car, levels[i].carName, rateStr(carIncome(i)), rateStr(Double(Life.carPrice[i]) * Life.carUpkeep))
               + "\n💡 \(tip)" + (isNew ? lz("（新感悟）") : ""), 5)
        sfx("Pop", 0.3)
    }

    func sellCar(_ i: Int) {
        guard ownsCar(i) else { return }
        let cash = Int(Double(Life.carPrice[i]) * Life.carValue)
        s.carsOwned.removeAll { $0 == i }
        if s.carUse == i { s.carUse = -1 }
        s.coins += cash
        diary(lz("卖掉{0}，拿回 {1}💰", levels[i].carName, fmt(cash)))
        say(lz("{0} 卖掉了{1}，拿回 {2}💰（买价的一半）", levels[i].car, levels[i].carName, fmt(cash)), 6)
        sfx("Glass", 0.35)
    }

    func takeVacation() {
        let cost = vacationCost
        guard canVacation else { say(lz("今年已经度过假了，明年再去吧")); return }
        guard s.coins >= cost else { say(lz("金币不够度假（{0}💰）", fmt(cost))); sfx("Funk", 0.25); return }
        payOut(cost, lz("🏖 度假"))
        s.lastVacation = s.year
        s.workLoad = 0
        adjHappy(20)
        diary(lz("带家人去度假"))
        let tip = lz("钱可以再赚，有些日子不会重来。")
        let isNew = learn(tip)
        banner(lz("🏖 带家人去度假了\n❤️ 幸福 +20，累积的疲劳也清空了\n💡 {0}", tip) + (isNew ? lz("（新感悟）") : ""), 5)
        sfx("Hero", 0.35)
    }

    /// 年终现金不够时：卖完羊、股票、产业，再卖车（4 成）和房（6 成）
    func fireSaleProperty() -> [String] {
        var sold: [String] = []
        while s.coins < 0, let c = s.carsOwned.min(by: { Life.carPrice[$0] < Life.carPrice[$1] }) {
            s.carsOwned.removeAll { $0 == c }
            if s.carUse == c { s.carUse = -1 }
            s.coins += Int(Double(Life.carPrice[c]) * Life.carFire)
            s.totalLost += Int(Double(Life.carPrice[c]) * (Life.carValue - Life.carFire))
            sold.append(levels[c].car + levels[c].carName)
        }
        let order = s.homesOwned.filter { $0 > 0 }.sorted { a, b in
            let ka = a == homeIndex ? 1 : 0, kb = b == homeIndex ? 1 : 0
            return ka != kb ? ka < kb : Life.housePrice[a] < Life.housePrice[b]
        }
        for h in order where s.coins < 0 {
            s.homesOwned.removeAll { $0 == h }
            s.coins += Int(Double(Life.housePrice[h]) * Life.houseFire)
            s.totalLost += Int(Double(Life.housePrice[h]) * (Life.houseValue - Life.houseFire))
            sold.append(levels[h].house + levels[h].houseName)
        }
        return sold
    }

    func resetProperty() {
        s.homesOwned = [0]
        s.carsOwned = []
        s.carUse = -1
        s.cars = 0
        s.carUpkeep = 0
        propAcc = 0
    }

    // MARK: 人生抉择卡
    func buildLifeCard(_ id: String) -> Choice? {
        guard s.lifeIntro else { return nil }
        let k = lvK
        switch id {
        case "birthday":
            guard age >= 24 else { return nil }
            let bonus = 40 * k
            return mk(lz("🎴 人生"), "🎂", lz("孩子的生日"),
                      lz("今天是孩子的生日，你答应了早点回家吹蜡烛。\n偏偏收购商打来电话：今晚加急要一批货，加班能多赚 {0}💰。", fmt(bonus)),
                      [opt(lzk("🎂 回家过生日"), "❤️ +12", lz("🎂 孩子许了个愿，说长大要和你一起放羊"), lz("钱可以再赚，有些日子不会重来。")) { [weak self] in
                          self?.adjHappy(12)
                          self?.diary(lz("推掉加班，回家给孩子过生日"))
                      },
                       opt(lzk("💼 留下加班"), "+\(fmt(bonus))💰 · ❤️ -10", lz("💼 你连夜赶完了货"), "") { [weak self] in
                          guard let self = self else { return }
                          self.payIn(bonus)
                          self.adjHappy(-10)
                          self.s.workLoad += 10
                          self.later("birthday", 1200)
                      }])
        case "reunion":
            guard age >= 22, levelIndex >= 1 else { return nil }
            let rent = 30 * k
            var o: [ChoiceOption] = []
            if s.carUse >= 3 && s.carUse < levels.count {
                let c = levels[s.carUse]
                o.append(opt(lzk("{0} 开自己的车去", c.car), "⭐ +5 · ❤️ +4", lz("{0} 你开着{1}到了，老同学都围了过来", c.car, c.carName),
                             lz("面子是别人给的，日子是自己过的。")) { [weak self] in
                    self?.adjRep(5)
                    self?.adjHappy(4)
                })
            } else if s.coins >= rent {
                o.append(opt(lzk("🔑 租辆好车撑场面"), "-\(fmt(rent))💰 · ⭐ +3", lz("🔑 你开着租来的车去了聚会"), "") { [weak self] in
                    guard let self = self else { return }
                    self.payOut(rent, lz("🎉 聚会"))
                    self.adjRep(3)
                    self.adjHappy(2)
                    self.later("reunion", 900)
                })
            }
            o.append(opt(lzk("🚌 坐班车去"), "❤️ +3", lz("🚌 你坐班车去了，聊到半夜"), lz("真朋友不看你开什么车。")) { [weak self] in
                self?.adjHappy(3)
            })
            o.append(opt(lzk("🙅 不去"), "❤️ -3", lz("🙅 你说忙，没去"), "") { [weak self] in self?.adjHappy(-3) })
            return mk(lz("🎴 人生"), "🎉", lz("同学聚会"),
                      lz("好多年没见的老同学张罗聚会，听说有人开着豪车来，有人发了大财。\n你在草原放羊这些年，过得怎么样？"), o)
        case "elder":
            guard s.rep >= 60, !s.perks.contains("elder") else { return nil }
            return mk(lz("🎴 人生"), "🎖", lz("乡亲们推举你当嘎查长"),
                      lz("你守信用、肯帮人，乡亲们推举你当嘎查长（村长）。\n当了以后声望更高，找信用社借钱更便宜；但村里大事小事都要你操心，陪家人的时间少了。"),
                      [opt(lzk("🎖 答应"), lz("⭐ +12 · ❤️ 长期 -4"), lz("🎖 你当上了嘎查长"), lz("责任越大，自由越少。")) { [weak self] in
                          guard let self = self else { return }
                          self.s.perks.append("elder")
                          self.adjRep(12)
                          self.diary(lz("当上了嘎查长"))
                      },
                       opt(lzk("🙏 推辞"), "⭐ -2 · ❤️ +2", lz("🙏 你推荐了更合适的人"), lz("知道自己要什么，才敢说不。")) { [weak self] in
                          self?.adjRep(-2)
                          self?.adjHappy(2)
                      }])
        default:
            return buildStageCard(id)
        }
    }

    func burnoutCard() -> Choice {
        let cost = 60 * lvK
        return Choice(icon: "😵", title: lzk("你累倒了"),
                      body: lz("幸福只剩 {0}：好久没陪家人、没好好休息，今天早上你在羊圈里晕倒了。\n这样下去羊也养不好（幸福低于 30，羊长得慢 15%）。", Int(s.happy.rounded())),
                      options: [
                        opt(lzk("🏥 好好休养"), "-\(fmt(cost))💰 · ❤️ +30", lz("🏥 你睡了三天三夜，醒来觉得天都蓝了"), lz("身体是 1，其他都是后面的 0。")) { [weak self] in
                            guard let self = self else { return }
                            self.payOut(cost, lz("🏥 医药费"))
                            self.adjHappy(30)
                            self.s.workLoad = 0
                        },
                        opt(lzk("💪 硬撑"), lz("接着干"), lz("💪 你吃了片药，接着干"), "") { [weak self] in self?.later("burnout", 1200) },
                      ])
    }

    func resolveLife(_ p: Pending) {
        let r = Double.random(in: 0...1)
        switch p.kind {
        case "birthday":
            reveal(lz("孩子在门口等你等到睡着了，蛋糕上的蜡烛一根都没点"), lz("钱可以再赚，有些日子不会重来。"), good: false)
        case "reunion":
            if r < 0.4 {
                adjRep(-5)
                reveal(lz("聚会上有人认出那辆车是租的，大家笑了一晚上"), lz("撑出来的面子，一戳就破。"), good: false)
            } else {
                reveal(lz("聚会很热闹，没人在意你开的什么车"), lz("面子是别人给的，日子是自己过的。"), good: true)
            }
        case "burnout":
            if r < 0.6 {
                let cost = 150 * lvK
                payOut(cost, lz("🏥 医药费"))
                adjHappy(-5)
                reveal(lz("硬撑了半个月，还是住进了医院，花了 {0}💰", fmt(cost)), lz("硬撑的代价，最后都会算总账。"), good: false)
            } else {
                reveal(lz("你撑过去了，但你知道这样不能长久"), lz("撑过去，不代表没事。"), good: true)
            }
        default:
            resolveStage(p)
        }
    }

    func lifeIntroCard() -> Choice {
        var body = lz("日子不只是钱。从现在起有三项人生值：💰 财富、❤️ 幸福、⭐ 声望。\n")
            + lz("❤️ 幸福看住得好不好、有没有车、累不累、背不背债；太低羊会长得慢，甚至累倒。⭐ 声望看你守不守信、帮不帮人，影响民宿生意和贷款利率。\n")
            + lz("🏠 房子和 🚗 车要花钱买了：自己住、自己开是负债（花钱换幸福），拿去出租才是资产（每小时收租）。")
        var opts: [ChoiceOption] = []
        if homeIndex > 0 {
            let L = home
            let price = Life.housePrice[homeIndex]
            body += lz("\n你现在住的{0}是租的：从今天起每小时交房租 {1}💰。", L.houseName, rateStr(rentFor(homeIndex)))
            if s.coins >= price {
                opts.append(opt(lzk("🔑 买下{0}", L.houseName), lz("-{0}💰 · 不再交房租", fmt(price)), lz("🔑 {0}成了你自己的家", L.houseName),
                                lz("房子是用来住的，也是一笔被锁住的钱。")) { [weak self] in
                    guard let self = self else { return }
                    self.buyHome(self.homeIndex, quiet: true)
                })
            }
            opts.append(opt(lzk("🛖 搬回草棚"), lz("省下房租和生活费"), lz("🛖 你搬回了草棚"), lz("降低开销，是最快的加薪。")) { [weak self] in
                self?.setHome(0)
            })
        }
        opts.append(opt(lzk("❤️ 去人生页看看"), lz("幸福 · 声望 · 房车"), lz("❤️ 人生页打开了"), lz("人生不只是一张资产负债表。")) { [weak self] in
            self?.onOpenLife?()
        })
        return Choice(icon: "❤️", title: lzk("新玩法：幸福、声望与房车"), body: body, options: opts)
    }

    var lifeRulesText: String {
        [
            lz("三项人生值：💰 财富（净资产）· ❤️ 幸福（0–100）· ⭐ 声望（0–100）。现在 ❤️ {0} · ⭐ {1}", Int(s.happy.rounded()), Int(s.rep.rounded())),
            lz("• ❤️ 幸福会慢慢靠近目标值：住得好、开好车、住自己的房子、有牧羊犬、财务自由加分；负债太重、太拼（一直剪毛卖羊）、没有应急金、羊挨饿减分"),
            lz("• 幸福 >75 羊长得快 10%；<30 长得慢 15%；<15 会累倒。每年可以 🏖 度假一次：-{0}💰，❤️ +20", fmt(vacationCost)),
            lz("• ⭐ 声望来自抉择：还失主的羊、捐款、借钱给朋友、照章交税、按时交货会涨；骗保被抓、违约、破产、逃税被查会大掉"),
            lz("• 声望的作用：民宿收入 ×0.7–1.3；≥70 贷款利率 -1%，<20 +1%；羊绒品牌要声望 40 才能买；60 以上可能被推举当嘎查长"),
            lz("• 🏠 房子要买（草棚除外）。住没买的房子要交房租（房价 2%/时）；买下的房子自住不交房租，没住的自动出租（房价 4.5%/时）；每套维护 1%/时；估值和卖价是房价 8 成"),
            lz("• 🚗 车也要买：一辆自己开（幸福加分），其余自动出租（车价 3.5%/时）；每辆维护 3%/时；一落地只值一半。车几乎不赚钱，房子出租才是资产"),
            lz("• 年终现金不够时，房车也会被贱卖：车按 4 成、房按 6 成"),
        ].joined(separator: "\n")
    }
}

// MARK: - 财富庄园窗口：❤️ 人生页
extension WealthView {
    func handleLifeClick(_ g: Game, _ p: NSPoint) -> Bool {
        guard tab == 6, let h = lifeHits.first(where: { $0.0.contains(p) }) else { return false }
        if (h.1.hasPrefix("hsell:") || h.1.hasPrefix("csell:")) && !(pendingSell == h.1 && Date().timeIntervalSince(pendingSellAt) < 3) {
            pendingSell = h.1
            pendingSellAt = Date()
            g.sfx("Tink", 0.2)
            return true
        }
        pendingSell = ""
        g.lifeAction(h.1)
        return true
    }

    func drawLife(_ g: Game, _ r: NSRect, t: CGFloat) {
        lifeHits = []
        let gap: CGFloat = 14
        let lw = (r.width - gap) * 0.34
        let happyH = r.height * 0.58
        let hR = NSRect(x: r.minX, y: r.maxY - happyH, width: lw, height: happyH)
        let rR = NSRect(x: r.minX, y: r.minY, width: lw, height: r.height - happyH - 12)
        let rx = r.minX + lw + gap, rw = r.width - lw - gap
        let ph = (r.height - 12) / 2
        drawHappy(g, hR)
        drawRepCard(g, rR)
        drawHouses(g, NSRect(x: rx, y: r.maxY - ph, width: rw, height: ph))
        drawGarage(g, NSRect(x: rx, y: r.minY, width: rw, height: ph))
        drawToast(g)
    }

    func lifeMeter(_ r: NSRect, _ v: Double, _ c1: NSColor, _ c2: NSColor, target: Double? = nil) {
        let rad = r.height / 2
        NSColor(white: 0, alpha: 0.45).setFill()
        NSBezierPath(roundedRect: r, xRadius: rad, yRadius: rad).fill()
        let f = CGFloat(min(100, max(0, v)) / 100)
        if f > 0 {
            let fr = NSRect(x: r.minX, y: r.minY, width: max(r.height, r.width * f), height: r.height)
            NSGradient(colors: [c1, c2])?.draw(in: NSBezierPath(roundedRect: fr, xRadius: rad, yRadius: rad), angle: 0)
        }
        if let tg = target {
            let x = r.minX + r.width * CGFloat(min(100, max(0, tg)) / 100)
            NSColor.white.setFill()
            NSRect(x: x - 1, y: r.minY - 3, width: 2, height: r.height + 6).fill()
        }
        inkBarOutline(r, dark: true)
    }

    func drawHappy(_ g: Game, _ r: NSRect) {
        card(r, lz("❤️ 幸福"))
        let x = r.minX + 14
        let h = g.s.happy, tg = g.happyTarget
        let col = h < 30 ? rgb(1, 0.5, 0.45) : (h > 75 ? rgb(1, 0.55, 0.75) : rgb(1, 0.78, 0.82))
        txt("\(Int(h.rounded()))", x, r.maxY - 80, 32, col, weight: .heavy, mono: true)
        let trend = tg > h + 1 ? lz("▲ 在变好") : (tg < h - 1 ? lz("▼ 在变差") : lz("稳定"))
        txt(lz("慢慢靠近 {0} · {1}", Int(tg.rounded()), trend), x + 66, r.maxY - 58, 11, NSColor(white: 1, alpha: 0.7), weight: .semibold)
        let effect = h < 15 ? lz("😵 快累倒了") : (h < 30 ? lz("😞 没心思放羊：羊长得慢 15%") : (h > 75 ? lz("😊 心情好：羊长得快 10%") : lz("🙂 日子还行")))
        txt(effect, x + 66, r.maxY - 76, 11, col, weight: .bold)
        lifeMeter(NSRect(x: x, y: r.maxY - 100, width: r.width - 28, height: 10), h, rgb(1, 0.55, 0.65), rgb(1, 0.3, 0.45), target: tg)
        var y = r.maxY - 124
        for (label, v) in g.lifeFactors {
            if y < r.minY + 48 { break }
            txt(label, x, y, 10.5, NSColor(white: 1, alpha: 0.75), weight: .semibold)
            txt((v >= 0 ? "+" : "") + "\(Int(v))", r.maxX - 14, y, 10.5, v >= 0 ? rgb(0.55, 0.95, 0.45) : rgb(1, 0.55, 0.45),
                weight: .bold, right: true, mono: true)
            y -= 16
        }
        let br = NSRect(x: x, y: r.minY + 10, width: r.width - 28, height: 28)
        let can = g.canVacation && g.s.coins >= g.vacationCost
        bizButton(br, g.canVacation ? lz("🏖 带家人度假 {0}💰 · ❤️ +20", fmt(g.vacationCost)) : lz("🏖 今年已经度过假了"), enabled: can, style: 0)
        if can { lifeHits.append((br, "vacation")) }
    }

    func drawRepCard(_ g: Game, _ r: NSRect) {
        card(r, lz("⭐ 声望"))
        let x = r.minX + 14
        let v = g.s.rep
        txt("\(Int(v.rounded()))", x, r.maxY - 76, 28, gold, weight: .heavy, mono: true)
        txt(g.repTitle, x + 58, r.maxY - 64, 12, .white, weight: .heavy)
        lifeMeter(NSRect(x: x, y: r.maxY - 94, width: r.width - 28, height: 8), v, rgb(1, 0.9, 0.45), rgb(0.95, 0.6, 0.15))
        let adj = g.repRateAdj
        let lines: [(String, Bool)] = [
            (lz("🏕 民宿客人 ×{0}", String(format: "%.2f", g.repInnMult)), g.repInnMult >= 1),
            (lz("🏦 贷款利率 ") + (adj < 0 ? "-1%" : (adj > 0 ? "+1%" : lz("不变"))), adj <= 0),
            (lz("🏷 羊绒品牌要声望 40 ") + (v >= 40 ? "✓" : "✗"), v >= 40),
            (lz("🎖 60 以上可能被推举当嘎查长"), v >= 60),
        ]
        var y = r.maxY - 116
        for l in lines {
            if y < r.minY + 24 { break }
            txt(l.0, x, y, 10.5, l.1 ? rgb(0.55, 0.95, 0.45) : NSColor(white: 1, alpha: 0.6), weight: .semibold)
            y -= 16
        }
        txt(lz("守信、行善、交税涨声望；骗保、违约、破产会大掉"), x, r.minY + 8, 10, NSColor(white: 1, alpha: 0.5), weight: .semibold)
    }

    func propGrid(_ r: NSRect, n: Int) -> [NSRect] {
        let cols = 4, rows = (n + cols - 1) / cols
        let gap: CGFloat = 8
        let top = r.maxY - 32, bottom = r.minY + 8
        let cw = (r.width - 20 - gap * CGFloat(cols - 1)) / CGFloat(cols)
        let ch = (top - bottom - gap * CGFloat(rows - 1)) / CGFloat(rows)
        return (0..<n).map { k in
            NSRect(x: r.minX + 10 + CGFloat(k % cols) * (cw + gap), y: top - CGFloat(k / cols + 1) * ch - CGFloat(k / cols) * gap,
                   width: cw, height: ch)
        }
    }

    func propCell(_ r: NSRect, icon: String, name: String, locked: Bool, highlight: Bool,
                  lines: [(String, NSColor)], buttons: [(String, String?)]) {
        let p = NSBezierPath(roundedRect: r, xRadius: 9, yRadius: 9)
        if highlight {
            NSGradient(colors: [rgb(0.42, 0.3, 0.1, 0.92), rgb(0.24, 0.16, 0.05, 0.92)])?.draw(in: p, angle: -90)
        } else {
            NSColor(white: 1, alpha: locked ? 0.03 : 0.06).setFill()
            p.fill()
        }
        (highlight ? gold : gold.withAlphaComponent(0.25)).setStroke()
        p.lineWidth = highlight ? 1.5 : 1
        p.stroke()
        drawEmoji(locked ? "🔒" : icon, at: NSPoint(x: r.minX + 16, y: r.maxY - 15), size: 18, flip: false, alpha: locked ? 0.6 : 1)
        txt(name, r.minX + 30, r.maxY - 21, 11.5, locked ? NSColor(white: 1, alpha: 0.45) : .white, weight: .heavy)
        var y = r.maxY - 38
        for l in lines {
            if y < r.minY + 28 { break }
            txt(l.0, r.minX + 8, y, 9.5, l.1, weight: .semibold)
            y -= 13
        }
        guard !buttons.isEmpty else { return }
        let gap: CGFloat = 5
        let bw = (r.width - 12 - gap * CGFloat(buttons.count - 1)) / CGFloat(buttons.count)
        for (k, b) in buttons.enumerated() {
            let br = NSRect(x: r.minX + 6 + CGFloat(k) * (bw + gap), y: r.minY + 5, width: bw, height: 20)
            let confirming = b.1.map { pendingSell == $0 && Date().timeIntervalSince(pendingSellAt) < 3 } ?? false
            bizButton(br, confirming ? lz("确认？") : b.0, enabled: b.1 != nil, style: confirming ? 2 : (k == 0 ? 0 : 1))
            if let a = b.1 { lifeHits.append((br, a)) }
        }
    }

    func drawHouses(_ g: Game, _ r: NSRect) {
        card(r, lz("🏠 房产 · 自住省房租，出租收房租"))
        txt(lz("收租 +{0}/时 · 房租 -{1}/时", rateStr(g.homeRentIncome), rateStr(g.homeRentCost)), r.maxX - 14, r.maxY - 21, 10.5,
            NSColor(white: 1, alpha: 0.7), weight: .bold, right: true)
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.58, 0.48), dim = NSColor(white: 1, alpha: 0.5)
        let cells = propGrid(r, n: levels.count)
        for i in 0..<levels.count {
            let L = levels[i]
            let unlocked = i <= g.levelIndex
            let owned = g.ownsHome(i)
            let home = i == g.homeIndex
            let price = Life.housePrice[i]
            let value = Int(Double(price) * Life.houseValue)
            var lines: [(String, NSColor)] = []
            var btns: [(String, String?)] = []
            if !unlocked {
                lines.append((lz("Lv{0} 解锁", i + 1), dim))
                lines.append((lz("房价 {0}", fmt(price)), dim))
            } else if i == 0 {
                lines.append((home ? lz("🏠 住在这 · 不交房租") : lz("自己的草棚"), home ? green : dim))
                lines.append((lz("生活费 {0}/时", Int(Finance.livingCost[0])), dim))
                if !home { btns.append((lz("搬回来"), "hmove:0")) }
            } else if owned {
                lines.append(home ? (lz("🏠 自住 · 省房租 {0}", rateStr(Double(price) * Life.rentRate)), green)
                                  : (lz("💰 出租 +{0}/时", rateStr(g.houseIncome(i))), green))
                lines.append((lz("维护 -{0} · 值 {1}", rateStr(Double(price) * Life.houseUpkeep), fmt(value)), red))
                if !home { btns.append((lz("搬进去"), "hmove:\(i)")) }
                btns.append((lz("卖 {0}", fmt(value)), "hsell:\(i)"))
            } else {
                lines.append(home ? (lz("🔑 租住 · 房租 {0}/时", rateStr(g.rentFor(i))), rgb(1, 0.75, 0.4)) : (lz("房价 {0}", fmt(price)), gold))
                lines.append((lz("买下出租 +{0}/时", rateStr(g.houseIncome(i))), dim))
                btns.append((lz("买 {0}", fmt(price)), g.s.coins >= price ? "hbuy:\(i)" : nil))
                if !home { btns.append((lz("租住"), "hmove:\(i)")) }
            }
            propCell(cells[i], icon: L.house, name: L.houseName, locked: !unlocked, highlight: home, lines: lines, buttons: btns)
        }
    }

    func drawGarage(_ g: Game, _ r: NSRect) {
        card(r, lz("🚗 车库 · 自己开换幸福，出租勉强回本"))
        txt(lz("出租 +{0}/时 · 房车维护 -{1}/时", rateStr(g.carRentIncome), rateStr(g.propertyUpkeep)), r.maxX - 14, r.maxY - 21, 10.5,
            NSColor(white: 1, alpha: 0.7), weight: .bold, right: true)
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.58, 0.48), dim = NSColor(white: 1, alpha: 0.5)
        let cells = propGrid(r, n: levels.count)
        for i in 0..<levels.count {
            let L = levels[i]
            let unlocked = i <= g.levelIndex
            let owned = g.ownsCar(i)
            let use = g.s.carUse == i
            let price = Life.carPrice[i]
            let value = Int(Double(price) * Life.carValue)
            var lines: [(String, NSColor)] = []
            var btns: [(String, String?)] = []
            if owned {
                lines.append(use ? (lz("🚗 自己开 · ❤️ +{0}", Int(Life.carHappy[i])), green) : (lz("💰 出租 +{0}/时", rateStr(g.carIncome(i))), green))
                lines.append((lz("维护 -{0} · 值 {1}", rateStr(Double(price) * Life.carUpkeep), fmt(value)), red))
                if use {
                    btns.append((lz("出租"), "crent:\(i)"))
                } else {
                    btns.append((lz("自己开"), "cuse:\(i)"))
                }
                btns.append((lz("卖 {0}", fmt(value)), "csell:\(i)"))
            } else if !unlocked {
                lines.append((lz("Lv{0} 解锁", i + 1), dim))
                lines.append((lz("车价 {0}", fmt(price)), dim))
            } else {
                lines.append((lz("车价 {0}", fmt(price)), gold))
                lines.append((lz("落地值 {0} · 维护 {1}", fmt(value), rateStr(Double(price) * Life.carUpkeep)), dim))
                btns.append((lz("买 {0}", fmt(price)), g.s.coins >= price ? "cbuy:\(i)" : nil))
            }
            propCell(cells[i], icon: L.car, name: L.carName, locked: !unlocked && !owned, highlight: use, lines: lines, buttons: btns)
        }
    }
}
