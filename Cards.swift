// 放羊 · 第 5 轮：机会卡与命运卡
// 20 张抉择卡（小买卖 · 大机会 · 意外开销 · 诱惑 · 人情 · 天灾）· 很多后果延迟揭晓 · 感悟跟着结果走
import Cocoa

/// 延迟揭晓的后果（存档里只存数据，揭晓时按 kind 结算）
struct Pending: Codable {
    var kind: String
    var due: Double      // 人生时间（秒）
    var a: Int
    var b: Int
}

enum Cards {
    static let firstDelay: Double = 300
    static let gapMin: Double = 1800       // 每 30–45 分钟一张
    static let gapMax: Double = 2700
    static let recentCap = 12              // 最近抽过的 12 张不重复
    static let weights: [(String, Int)] = [
        ("sick", 3), ("shears", 2), ("hay", 2), ("stray", 2),
        ("land", 2), ("partner", 2), ("laowang", 2), ("cashmere", 2), ("ram", 1),
        ("roof", 3), ("family", 2), ("school", 1), ("tax", 2),
        ("car", 2), ("race", 2), ("coin", 2),
        ("friend", 2), ("charity", 2),
        ("fraud", 2), ("pup", 2),
        ("birthday", 2), ("reunion", 2), ("elder", 1),
        ("health", 2), ("study", 1),
        ("neighborsell", 2), ("scamcall", 2), ("lottery", 2), ("well", 1), ("tourist", 2),
        ("coop", 1), ("inherit", 1), ("bigorder", 2), ("contest", 1), ("guarantee", 2),
        ("livestream", 1), ("festival", 2), ("collector", 2), ("rescue", 2), ("apprentice", 1),
    ]
}

extension Game {
    // MARK: 时间与工具
    var lifeNow: Double { Double(s.year) * Finance.yearLength + s.yearElapsed }
    var cardMinutesLeft: Int { Int(ceil(max(0, s.nextCardAt - lifeNow) / 60)) }
    var lvK: Int { levelIndex + 1 }
    var roomLeft: Int { max(0, capacity - s.sheep.count) }

    func round10(_ v: Int) -> Int { max(10, v / 10 * 10) }

    func payOut(_ n: Int, _ cat: String) {
        guard n > 0 else { return }
        s.coins -= n
        recordPaid(n, cat)
        let (tx, ty) = coinTarget
        float("-\(fmt(n))💰", tx, ty - 30, .systemRed, 13)
    }

    func payIn(_ n: Int) {
        guard n > 0 else { return }
        s.coins += n
        s.totalEarned += n
        recordIncome(n, Cat.luck)
        let (tx, ty) = coinTarget
        float("+\(fmt(n))💰", tx, ty - 30, gold, 14)
        coinsFly(from: W / 2, H / 2, n: min(10, 3 + n / 50))
    }

    func later(_ kind: String, _ secs: Double, _ a: Int = 0, _ b: Int = 0) {
        s.pendings.append(Pending(kind: kind, due: lifeNow + secs, a: a, b: b))
    }

    @discardableResult
    func addAdults(_ n: Int) -> Int {
        var k = 0
        while k < n && s.sheep.count < capacity {
            addSheep(age: Rule.adultAge)
            k += 1
        }
        return k
    }

    @discardableResult
    func addLambs(_ n: Int) -> Int {
        var k = 0
        while k < n && s.sheep.count < capacity {
            addLambAtGate(k)
            k += 1
        }
        return k
    }

    @discardableResult
    func loseSheep(_ n: Int, _ icon: String) -> Int {
        var k = 0
        while k < n, !s.sheep.isEmpty {
            let sh = s.sheep.remove(at: Int.random(in: 0..<s.sheep.count))
            motion[sh.id] = nil
            s.sheepLost += 1
            noteGone(Away.goneReason(icon))
            s.totalLost += marketValue(sh)
            claimSheep(marketValue(sh))
            let (x, y) = pos(sh)
            float("\(icon) -1🐑", x, y + 20, .systemRed, 13)
            puff(x, y, n: 6, color: NSColor(white: 0.85, alpha: 0.9), size: 5)
            k += 1
        }
        return k
    }

    func opt(_ title: String, _ detail: String, _ result: String, _ insight: String = "",
             _ f: @escaping () -> Void = {}) -> ChoiceOption {
        ChoiceOption(title: title, detail: detail, result: result, insight: insight, apply: f)
    }

    func mk(_ cat: String, _ icon: String, _ title: String, _ body: String, _ opts: [ChoiceOption]) -> Choice {
        Choice(icon: icon, title: "\(cat) · \(title)", body: body, options: opts)
    }

    /// 揭晓当初的决定：感悟跟着结果走
    func reveal(_ text: String, _ tip: String, good: Bool) {
        lifeOnReveal(text, good: good)
        let isNew = learn(tip)
        diary(text.replacingOccurrences(of: "\n", with: " "))
        banner("⏳ " + text + (tip.isEmpty ? "" : "\n💡 \(tip)") + (isNew ? lz("（新感悟）") : ""), 6)
        sfx(good ? "Hero" : "Sosumi", 0.35)
        onNotify?(lz("⏳ 当初的决定揭晓了"), text.components(separatedBy: "\n").first ?? text)
    }

    // MARK: 每帧
    func tickCards(_ dt: Double) {
        if s.bankIntro && !s.cardsIntro && introReady(4) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.cardsIntro = true
            s.nextCardAt = lifeNow + Cards.firstDelay
            queueChoice(cardsIntroCard(), after: 3)
            return
        }
        guard s.cardsIntro else { return }
        // 一次揭晓一件，不和别的横幅抢
        if Date().timeIntervalSince(bannerBorn) > bannerLife + 1,
           let i = s.pendings.firstIndex(where: { $0.due <= lifeNow }) {
            let p = s.pendings.remove(at: i)
            resolve(p)
            save()
        }
        if lifeNow >= s.nextCardAt && choice == nil && choiceQueue.isEmpty && !wolfActive && tutorialStep == nil {
            drawCard()
        }
    }

    func drawCard(force: Bool = false) {
        var deck: [(String, Int, Choice)] = []
        for (id, w) in Cards.weights where force || !s.recentCards.contains(id) {
            if let c = buildCard(id) { deck.append((id, w, c)) }
        }
        guard !deck.isEmpty else {
            s.nextCardAt = lifeNow + 300
            if force { say(lz("现在没有合适的卡可抽")) }
            return
        }
        let total = deck.reduce(0) { $0 + $1.1 }
        var r = Int.random(in: 0..<max(1, total))
        var pick = deck[0]
        for d in deck {
            if r < d.1 { pick = d; break }
            r -= d.1
        }
        s.recentCards.append(pick.0)
        if s.recentCards.count > Cards.recentCap { s.recentCards.removeFirst(s.recentCards.count - Cards.recentCap) }
        s.cardCount += 1
        let gap = Double.random(in: Cards.gapMin...Cards.gapMax) * (s.cardSlow ? 1.5 : 1)
        s.nextCardAt = lifeNow + gap
        queueChoice(pick.2)
    }

    // MARK: 卡牌
    func buildCard(_ id: String) -> Choice? {
        let k = lvK
        switch id {
        // ───────── 小买卖 ─────────
        case "sick":
            let n = min(3, roomLeft)
            let cost = max(10, Int(Double(lambPrice) * 0.4)) * n + 20
            guard n >= 1, s.coins >= cost else { return nil }
            return mk(lz("🎴 小买卖"), "🤒", lz("邻居的病羊"),
                      lz("邻居家 {0} 只羊生了病，他急着出手，连药带羊只要 {1}💰（一只健康小羊要 {2}💰）。\n兽医说能治好六成。治好了就是成年大羊，治不好钱就打了水漂。", n, fmt(cost), lambPrice),
                      [opt(lzk("💉 买下来治"), lz("-{0}💰 · 半小时后见分晓", fmt(cost)), lz("💉 你牵回了 {0} 只病羊。半小时后见分晓", n), "") { [weak self] in
                          self?.payOut(cost, lz("🎴 买卖"))
                          self?.later("sick", 1800, n)
                      },
                       opt(lzk("🙅 不买"), lz("不懂的生意不碰"), lz("🙅 你谢绝了邻居"), lz("不懂的生意，看看就好。"))])
        case "shears":
            let cost = 150
            guard !s.perks.contains("shears"), s.coins >= cost else { return nil }
            return mk(lz("🎴 小买卖"), "✂️", lz("二手电动剪毛机"),
                      lz("集市上有人转卖一台二手电动剪毛机，要价 {0}💰。好用的话，以后每身羊毛多卖 25%。\n卖家说「九成新」，但你看不出是不是修过。", cost),
                      [opt(lzk("💰 买下"), lz("-{0}💰 · 试用后才知道", cost), lz("✂️ 剪毛机到手，用一阵子才知道好坏"), "") { [weak self] in
                          self?.payOut(cost, lz("🎴 买卖"))
                          self?.later("shears", 1500)
                      },
                       opt(lzk("🙅 不买"), lz("手剪也挺好"), lz("🙅 你继续用手剪"), lz("工具再好，也要先看清楚。"))])
        case "hay":
            guard currentSeason != .winter, !s.sheep.isEmpty, s.coins >= 30 else { return nil }
            return mk(lz("🎴 小买卖"), "🌾", lz("草料团购"),
                      lz("邻居们组团买草料：60 份只要 30💰，平时这个钱只能买 40 份。\n冬天每只羊都要吃草料，现在你有 {0} 份。", Int(s.hay)),
                      [opt(lzk("🌾 跟着团购"), lz("-30💰 · +60 份草料"), lz("🌾 囤了 60 份草料"), lz("该囤的东西，便宜时就囤。")) { [weak self] in
                          guard let self = self else { return }
                          self.payOut(30, Cat.hay)
                          self.s.hay += 60
                      },
                       opt(lzk("🙅 不买"), lz("冬天再说"), lz("🙅 你没有跟团"), lz("等到用的时候，往往最贵。"))])
        case "stray":
            guard roomLeft >= 1 else { return nil }
            return mk(lz("🎴 小买卖"), "🐑", lz("走失的羊"),
                      lz("一只膘肥体壮的大羊跑进了你的羊群，身上没有记号，没人看见。\n留下它，你白得一只大羊；还回去，要花半天打听是谁家的。"),
                      [opt(lzk("🤫 留下"), lz("+1 只大羊 · 失主可能找来"), lz("🤫 你把它混进了羊群"), "") { [weak self] in
                          guard let self = self else { return }
                          let id = self.addSheep(age: Rule.adultAge + 600)
                          self.later("stray", 1200, id)
                      },
                       opt(lzk("🔎 找失主还回去"), lz("失主会道谢"), lz("🔎 你挨家挨户问，还了羊，失主塞给你 25💰 谢礼"), lz("诚信是看不见的资产。")) { [weak self] in
                          self?.payIn(25)
                      }])

        // ───────── 大机会 ─────────
        case "land":
            guard levelIndex >= 1, let d = Biz.def("land"), let next = bizNextCost(d) else { return nil }
            let cost = round10(Int(Double(next) * 0.7))
            let need = max(0, cost - s.coins)
            guard s.coins >= cost || bankAvailable >= need else { return nil }
            var o: [ChoiceOption] = []
            if s.coins >= cost {
                o.append(opt(lzk("💰 现金买下"), lz("-{0}💰 · 草场 +1 级", fmt(cost)), lz("🌾 草场到手了！羊群上限更大，冬天草料更省"),
                             lz("机会来的时候，现金就是选择权。")) { [weak self] in self?.buyLandDeal(cost) })
            } else {
                o.append(opt(lzk("🏦 借 {0} 买下", fmt(need)), lz("年息 {0}% · 草场 +1 级", Market.pct(bankRate)), lz("🌾 借钱买下了草场"),
                             lz("用别人的钱抓住机会，也要准备好还。")) { [weak self] in
                    guard let self = self else { return }
                    _ = self.borrow(0, need, quiet: true)
                    self.buyLandDeal(cost)
                })
            }
            o.append(opt(lzk("🙅 不买"), lz("等更好的"), lz("🙅 草场被别人买走了"), lz("机会不会等你准备好。")))
            return mk(lz("🎴 大机会"), "🌾", lz("老牧民转让草场"),
                      lz("老牧民巴图要去城里带孙子，草场打七折转给你：{0}💰（平时要 {1}💰）。\n但他只等今天，你手上现金 {2}💰。", fmt(cost), fmt(next), fmt(s.coins)), o)
        case "partner":
            guard levelIndex >= 1, s.coins >= 150 else { return nil }
            let full = round10(max(100, s.coins * 3 / 10))
            let small = round10(full / 4)
            return mk(lz("🎴 大机会"), "🍲", lz("老同学合伙开火锅店"),
                      lz("老同学阿木要在城里开羊肉火锅店，想拉你入股 {0}💰：「用你的羊，开我的店，一年后分红。」\n火锅店有的火得一塌糊涂，有的半年就关门。", fmt(full)),
                      [opt(lzk("🤝 入股 {0}", fmt(full)), lz("一年后见分晓"), lz("🤝 你入了股，一年后看分红"), "") { [weak self] in
                          self?.payOut(full, lz("🍲 合伙"))
                          self?.later("partner", Finance.yearLength, full, 0)
                      },
                       opt(lzk("🪙 少投 {0}", fmt(small)), lz("意思一下"), lz("🪙 你投了一点意思意思"), "") { [weak self] in
                          self?.payOut(small, lz("🍲 合伙"))
                          self?.later("partner", Finance.yearLength, small, 1)
                      },
                       opt(lzk("🙅 不投"), lz("专心放羊"), lz("🙅 你婉拒了阿木"), lz("专注，也是一种投资。"))])
        case "laowang":
            let full = 100 * k
            let small = full / 5
            guard s.coins >= small else { return nil }
            var o: [ChoiceOption] = []
            if s.coins >= full {
                o.append(opt(lzk("💸 全投 {0}", fmt(full)), lz("一周翻倍？"), lz("💸 你把钱交给了老王。半年后见分晓"), "") { [weak self] in
                    self?.payOut(full, lz("🤝 老王项目"))
                    self?.later("laowang", Finance.yearLength / 2, full, 0)
                })
            }
            o.append(opt(lzk("🙅 拒绝"), lz("看不懂的不碰"), lz("🙅 你拒绝了老王。半年后见分晓"), "") { [weak self] in
                self?.later("laowang", Finance.yearLength / 2, 0, 1)
            })
            o.append(opt(lzk("🧪 投 {0} 试试", fmt(small)), lz("输了也不心疼"), lz("🧪 你投了一点试水。半年后见分晓"), "") { [weak self] in
                self?.payOut(small, lz("🤝 老王项目"))
                self?.later("laowang", Finance.yearLength / 2, small, 2)
            })
            return mk(lz("🎴 大机会"), "🤵", lz("隔壁老王的「稳赚项目」"),
                      lz("老王拍着胸脯说：投 {0}💰，半年翻倍，「我亲舅舅的厂子，稳赚不赔」。\n村里已经有好几个人投了，有人说他上次赚了，有人说他上次跑了。", fmt(full)), o)
        case "cashmere":
            let list = adults
            guard list.count >= 3 else { return nil }
            let total = Int(Double(list.reduce(0) { $0 + priceAt($1, s.priceIndex) }) * 1.3)
            return mk(lz("🎴 大机会"), "🧥", lz("羊绒大客户赊账收购"),
                      lz("城里的羊绒厂愿意一次买走你全部 {0} 只大羊，按市价的 1.3 倍算：{1}💰。\n但他们说资金周转紧，半年后再付款。", list.count, fmt(total)),
                      [opt(lzk("🤝 卖给他们"), lz("+{0}💰（半年后）", fmt(total)), lz("🤝 大羊都被拉走了，半年后收钱"), "") { [weak self] in
                          self?.sellOnCredit(total)
                      },
                       opt(lzk("🙅 不卖"), lz("一手交钱一手交羊"), lz("🙅 你说：现钱交易"), lz("现金为王，账期是风险。"))])
        case "ram":
            let cost = 300
            guard adults.count >= 2, !s.perks.contains("ram"), s.coins >= cost else { return nil }
            return mk(lz("🎴 大机会"), "🐏", lz("良种公羊"),
                      lz("种羊场有一只良种公羊，要价 {0}💰。有了它，羊群生双胞胎的机会多 25%，一直有效。\n它自己不长毛也不卖钱，只是让羊群越生越多。", cost),
                      [opt(lzk("🐏 买下"), lz("-{0}💰 · 双胞胎 +25%", cost), lz("🐏 良种公羊进了羊圈"), lz("好种子，是最慢也最稳的复利。")) { [weak self] in
                          guard let self = self else { return }
                          self.payOut(cost, lz("🎴 买卖"))
                          self.s.perks.append("ram")
                          self.diary(lz("买了良种公羊：双胞胎机会 +25%"))
                      },
                       opt(lzk("🙅 不买"), lz("现在用不上"), lz("🙅 你没有买"), lz("不是每样好东西都要现在买。"))])

        // ───────── 意外开销 ─────────
        case "roof":
            guard s.sheep.count >= 3 else { return nil }
            let cost = 60 * k
            let cheap = round10(cost * 3 / 10)
            return mk(lz("🎴 意外开销"), "🏚️", lz("羊圈漏雨"),
                      lz("一场大雨，羊圈塌了一角。好好修要 {0}💰；拿塑料布凑合补一下只要 {1}💰，但下次大风可能整个塌掉。", fmt(cost), fmt(cheap)),
                      [opt(lzk("🔨 好好修"), "-\(fmt(cost))💰", lz("🔨 羊圈修得结结实实"), lz("该花的钱，省不得。")) { [weak self] in
                          self?.payOut(cost, lz("🏚️ 修羊圈"))
                      },
                       opt(lzk("🩹 凑合补"), lz("-{0}💰 · 有风险", fmt(cheap)), lz("🩹 先凑合着，看老天给不给面子"), "") { [weak self] in
                          self?.payOut(cheap, lz("🏚️ 修羊圈"))
                          self?.later("roof", 2400, cost)
                      }])
        case "family":
            let cost = round10(max(80, min(2000, wealth / 10)))
            let had = s.coins
            var o: [ChoiceOption] = []
            o.append(opt(lzk("💰 用存款付"), had >= cost ? "-\(fmt(cost))💰" : lz("现金不够，年终抵扣"), lz("🏥 医药费付清了，家人慢慢好起来"),
                         had >= cost ? lz("应急金是给生活系的安全带。") : lz("没有存款的人，一场病就能打回原形。")) { [weak self] in
                self?.payOut(cost, lz("🏥 医药费"))
            })
            if bankAvailable >= cost {
                o.append(opt(lzk("🏦 找信用社借"), lz("年息 {0}%", Market.pct(bankRate)), lz("🏦 借钱付了医药费"), lz("借钱救急，记得补上应急金。")) { [weak self] in
                    guard let self = self else { return }
                    _ = self.borrow(0, cost, quiet: true)
                    self.payOut(cost, lz("🏥 医药费"))
                })
            } else if sharkAvailable >= cost {
                o.append(opt(lzk("💀 找老马借"), lz("年息 30%"), lz("💀 老马的钱到了，医药费付清了"), lz("急用钱时借的钱，最贵。")) { [weak self] in
                    guard let self = self else { return }
                    _ = self.borrow(1, cost, quiet: true)
                    self.payOut(cost, lz("🏥 医药费"))
                })
            }
            return mk(lz("🎴 意外开销"), "🏥", lz("家人生病了"),
                      lz("家里老人突然住院，医药费 {0}💰，这笔钱躲不掉。\n你手上现金 {1}💰。", fmt(cost), fmt(had)), o)
        case "school":
            guard age >= 26, !s.perks.contains("school") else { return nil }
            let c = 80 * k
            return mk(lz("🎴 意外开销"), "🎒", lz("孩子要上学了"),
                      lz("孩子到了上学的年纪。城里的好学校一年 {0}💰，镇上的普通学校 {1}💰。\n这笔钱要付好多年，回报要很多年以后才看得到。", fmt(c * 2), fmt(c)),
                      [opt(lzk("🏫 上好学校"), "-\(fmt(c * 2))💰", lz("🏫 孩子去了城里的学校。很多年后才知道值不值"), "") { [weak self] in
                          guard let self = self else { return }
                          self.payOut(c * 2, lz("🎒 学费"))
                          self.s.perks.append("school")
                          self.later("school", 6 * Finance.yearLength, c * 2, 1)
                      },
                       opt(lzk("🏠 上镇上的学校"), "-\(fmt(c))💰", lz("🏠 孩子在镇上念书，放学还能帮你放羊"), "") { [weak self] in
                          guard let self = self else { return }
                          self.payOut(c, lz("🎒 学费"))
                          self.s.perks.append("school")
                          self.later("school", 6 * Finance.yearLength, c, 0)
                      }])
        case "tax":
            guard bizValue > 0 else { return nil }
            let tax = round10(max(20, bizValue * 4 / 100))
            return mk(lz("🎴 意外开销"), "🧾", lz("税务员上门"),
                      lz("税务员来查账：你的产业今年要交 {0}💰 税。\n邻居说他拖了两年都没人管，也有人被查到罚了三倍。", fmt(tax)),
                      [opt(lzk("🧾 照章交税"), "-\(fmt(tax))💰", lz("🧾 税交清了，税务员给你盖了个章"), lz("该交的钱，交了睡得着。")) { [weak self] in
                          self?.payOut(tax, lz("🧾 税"))
                      },
                       opt(lzk("🙈 先拖着"), lz("可能没事，也可能罚 3 倍"), lz("🙈 你说下次一定"), "") { [weak self] in
                          self?.later("tax", 2400, tax)
                      }])

        // ───────── 诱惑 ─────────
        case "car":
            let tier = min(levelIndex + 1, levels.count - 1)
            guard !s.carsOwned.contains(tier) else { return nil }
            let cost = round10(Int(Double(Life.carPrice[tier]) * 1.2))
            guard s.coins >= cost / 2 else { return nil }
            let upkeep = Double(Life.carPrice[tier]) * Life.carUpkeep
            let rent = round10(cost / 12)
            var o: [ChoiceOption] = []
            if s.coins >= cost {
                o.append(opt(lzk("🚗 买！"), lz("-{0}💰 · 每时 -{1}", fmt(cost), rateStr(upkeep)), lz("🚗 新车开回了草原，邻居都来看"),
                             lz("资产把钱放进你口袋，负债把钱从口袋拿走。")) { [weak self] in
                    guard let self = self else { return }
                    self.payOut(cost, lz("🚗 座驾"))
                    self.addCar(tier)
                    self.diary(lz("买了一辆新车（{0}💰），每小时养车 {1}💰", fmt(cost), rateStr(upkeep)))
                })
            }
            o.append(opt(lzk("🔑 租一辆开开"), "-\(fmt(rent))💰", lz("🔑 你开着租来的车兜了一圈风"), lz("体验一下就够了，不必拥有。")) { [weak self] in
                self?.payOut(rent, lz("🚗 座驾"))
            })
            o.append(opt(lzk("🙅 不买"), lz("让资产先给你买车"), lz("🙅 你送走了销售"), lz("先让资产给你买车。")))
            return mk(lz("🎴 诱惑"), "🚗", lz("汽车销售上门"),
                      lz("4S 店的销售开着样车来了：「{0}，配你现在的身份正好，{1}💰。」\n买了要加油、保险、保养，每小时 {2}💰，而且一落地就不值这么多了。", levels[min(levelIndex + 1, levels.count - 1)].carName, fmt(cost), rateStr(upkeep)), o)
        case "race":
            let bet = 50 * k
            guard s.coins >= bet else { return nil }
            var o = [opt(lzk("🐎 押 {0}", fmt(bet)), lz("赢了 3.5 倍"), lz("🐎 下注了！十分钟后开跑"), "") { [weak self] in
                self?.payOut(bet, lz("🐎 赌注"))
                self?.later("race", 600, bet)
            }]
            let half = round10(s.coins / 2)
            if half >= bet * 2 {
                o.append(opt(lzk("🔥 押一半现金 {0}", fmt(half)), lz("赢了 3.5 倍"), lz("🔥 你押上了一半家当。十分钟后开跑"), "") { [weak self] in
                    self?.payOut(half, lz("🐎 赌注"))
                    self?.later("race", 600, half)
                })
            }
            o.append(opt(lzk("🙅 不押"), lz("看看热闹"), lz("🙅 你只是去看了热闹"), lz("不赌，就是最大的赢。")))
            return mk(lz("🎴 诱惑"), "🐎", lz("那达慕赛马下注"),
                      lz("那达慕大会上，有人在赛马场边开盘：押中了赔 3.5 倍。\n「我上次押中了一匹黑马！」旁边的人说。差不多四匹马里才有一匹能赢。"), o)
        case "coin":
            guard levelIndex >= 1 else { return nil }
            let big = 150 * k, small = 30 * k
            guard s.coins >= small else { return nil }
            var o: [ChoiceOption] = []
            if s.coins >= big {
                o.append(opt(lzk("🚀 买 {0}", fmt(big)), lz("一年后见分晓"), lz("🚀 你买了一大笔草原币"), "") { [weak self] in
                    self?.payOut(big, lz("🪙 草原币"))
                    self?.later("coin", Finance.yearLength, big, 1)
                })
            }
            o.append(opt(lzk("🪙 买 {0} 玩玩", fmt(small)), lz("一年后见分晓"), lz("🪙 你买了一点草原币玩玩"), "") { [weak self] in
                self?.payOut(small, lz("🪙 草原币"))
                self?.later("coin", Finance.yearLength, small, 0)
            })
            o.append(opt(lzk("🙅 不碰"), lz("看不懂"), lz("🙅 你说看不懂"), lz("看不懂的东西，涨得再快也别碰。")))
            return mk(lz("🎴 诱惑"), "🪙", lz("「草原币」"),
                      lz("外甥神秘兮兮地说：「舅，草原币一个月涨了 5 倍，现在上车还来得及！」\n你不知道草原币是干什么用的，他也说不清楚。"), o)

        // ───────── 人情 ─────────
        case "friend":
            let amt = round10(min(80 * k, max(0, s.coins)))
            guard amt >= 40 else { return nil }
            let half = round10(amt / 2)
            return mk(lz("🎴 人情"), "🙏", lz("老朋友借钱"),
                      lz("发小巴特尔说他家孩子要交学费，想借 {0}💰，「一年后连本带利还你」。\n他人不坏，就是上次借的钱拖了很久才还。", fmt(amt)),
                      [opt(lzk("🤝 借给他"), lz("-{0}💰 · 一年后", fmt(amt)), lz("🤝 你把钱借给了巴特尔"), "") { [weak self] in
                          self?.payOut(amt, lz("🤝 借给朋友"))
                          self?.later("friend", Finance.yearLength, amt)
                      },
                       opt(lzk("🪙 借一半"), lz("-{0}💰 · 一年后", fmt(half)), lz("🪙 你借了一半：「我也不宽裕」"), "") { [weak self] in
                          self?.payOut(half, lz("🤝 借给朋友"))
                          self?.later("friend", Finance.yearLength, half)
                      },
                       opt(lzk("🙅 婉拒"), lz("自己也要过日子"), lz("🙅 你婉拒了，他有点失望"), lz("帮人要量力，拒绝也要真诚。"))])
        case "charity":
            let amt = 30 * k
            guard s.coins >= amt else { return nil }
            let small = round10(amt / 3)
            return mk(lz("🎴 人情"), "🏫", lz("草原学校募捐"),
                      lz("草原小学的屋顶漏了，老师挨家挨户募捐。邻居们有的捐了不少，有的关上了门。"),
                      [opt(lzk("❤️ 捐 {0}", fmt(amt)), "-\(fmt(amt))💰", lz("❤️ 你捐了钱，老师在名单上写下你的名字"), "") { [weak self] in
                          self?.payOut(amt, lz("❤️ 捐款"))
                          self?.later("charity", 2700, amt)
                      },
                       opt(lzk("🪙 捐 {0}", fmt(small)), "-\(fmt(small))💰", lz("🪙 你捐了一点心意"), "") { [weak self] in
                          self?.payOut(small, lz("❤️ 捐款"))
                          self?.later("charity", 2700, small)
                      },
                       opt(lzk("🚪 不捐"), lz("先顾好自己"), lz("🚪 你说这阵子手头紧"), lz("先顾好自己，也没有错。"))])

        // ───────── 天灾 ─────────
        case "plague":
            guard s.sheep.count >= 4 else { return nil }
            let cost = max(20, 5 * s.sheep.count)
            return mk(lz("🎴 天灾"), "🦠", lz("邻县羊瘟传闻"),
                      lz("听说邻县闹羊瘟了。兽医站说给全群打疫苗要 {0}💰（每只 5💰）。\n也有人说就是谣言，打了白花钱。", fmt(cost)),
                      [opt(lzk("💉 全群打疫苗"), "-\(fmt(cost))💰", lz("💉 疫苗打完了，羊群咩咩叫了一下午"), "") { [weak self] in
                          self?.payOut(cost, lz("💉 疫苗"))
                          self?.later("plague", 1200, 0, 1)
                      },
                       opt(lzk("🙈 不打"), lz("多半是谣言"), lz("🙈 你决定再看看"), "") { [weak self] in
                          self?.later("plague", 1200, 0, 0)
                      }])
        case "blizzard":
            guard s.sheep.count >= 3 else { return nil }
            let cost = 50 * k
            return mk(lz("🎴 天灾"), "🌨️", lz("白灾预警"),
                      lz("气象站发布白灾预警：一场暴风雪可能要来。加固羊圈、备好挡风墙要 {0}💰。\n不加固的话，暴风雪真来了，可能冻死一批羊。", fmt(cost)),
                      [opt(lzk("🧱 加固羊圈"), "-\(fmt(cost))💰", lz("🧱 羊圈加固好了"), "") { [weak self] in
                          self?.payOut(cost, lz("🧱 加固羊圈"))
                          self?.later("blizzard", 1800, 0, 1)
                      },
                       opt(lzk("🙈 不管"), lz("预报不一定准"), lz("🙈 你赌它不会来"), "") { [weak self] in
                          self?.later("blizzard", 1800, 0, 0)
                      }])
        default:
            return buildRiskCard(id)
        }
    }

    // MARK: 卡牌的即时效果
    func buyLandDeal(_ cost: Int) {
        let lv = bizLevel("land")
        guard lv < Biz.maxLevel else { return }
        s.coins -= cost
        s.biz["land"] = lv + 1
        s.bizSpent["land", default: 0] += cost
        diary(lz("七折买下巴图的草场（{0}💰），草场承包 {1} 级", fmt(cost), lv + 1))
        confetti()
    }

    func sellOnCredit(_ total: Int) {
        let list = adults
        for sh in list {
            s.sheep.removeAll { $0.id == sh.id }
            noteGone(lz("🤝 赊账卖掉"))
            motion[sh.id] = nil
            let (x, y) = pos(sh)
            leavers.append(Leaver(x: x, y: y, vx: (x < W / 2 ? -1 : 1) * 140, vy: 0, size: sheepSize(sh), emoji: "🐑",
                                  hop: true, life: 4))
        }
        s.sold += list.count
        later("cashmere", Finance.yearLength / 2, total)
        diary(lz("把 {0} 只大羊赊给羊绒厂，约定半年后付 {1}💰", list.count, fmt(total)))
    }

    // MARK: 揭晓
    func resolve(_ p: Pending) {
        let r = Double.random(in: 0...1)
        switch p.kind {
        case "sick":
            let ok = (0..<p.a).filter { _ in Double.random(in: 0...1) < 0.6 }.count
            let added = addAdults(ok)
            if added == p.a {
                reveal(lz("买来的 {0} 只病羊全治好了，都长成了大羊", p.a), lz("便宜货的风险，你算过了就是机会。"), good: true)
            } else if added == 0 {
                reveal(lz("买来的病羊一只也没救回来"), lz("便宜没好货，这次你交了学费。"), good: false)
            } else {
                reveal(lz("买来的 {0} 只病羊救回了 {1} 只", p.a, added), lz("有赚有赔，这就是生意。"), good: true)
            }
        case "shears":
            if r < 0.65 {
                s.perks.append("shears")
                reveal(lz("二手剪毛机挺好用：以后每身羊毛多卖 25%"), lz("工具是放大器，用对了就是复利。"), good: true)
            } else {
                reveal(lz("二手剪毛机用了几次就冒烟了，150💰 打了水漂"), lz("便宜的旧货，修理费是隐藏价格。"), good: false)
            }
        case "stray":
            if r < 0.5 {
                let had = s.sheep.contains { $0.id == p.a }
                if had {
                    s.sheep.removeAll { $0.id == p.a }
                    noteGone(lz("🐑 被失主牵走"))
                    motion[p.a] = nil
                }
                payOut(40, lz("🐑 赔偿"))
                adjRep(-8)
                reveal(lz("失主顺着脚印找上门来：") + (had ? lz("牵走了羊，") : lz("羊已经不在了，")) + lz("还要你赔 40💰"), lz("占的便宜，迟早要还。"), good: false)
            } else {
                reveal(lz("那只走失的羊一直没人来找"), lz("这次没人找来，但你心里知道。"), good: true)
            }
        case "partner":
            let small = p.b == 1
            if r < 0.45 {
                let back = p.a * 5 / 2
                payIn(back)
                reveal(lz("阿木的火锅店火了！你分到 {0}💰", fmt(back)), small ? lz("胆子小，赚得也少。") : lz("好合伙人，比好项目难找。"), good: true)
            } else if r < 0.8 {
                payIn(p.a)
                reveal(lz("火锅店不温不火，阿木把本钱 {0}💰 还给了你", fmt(p.a)), lz("没亏就是赚了经验。"), good: true)
            } else {
                s.totalLost += p.a
                reveal(lz("火锅店半年就关门了，你的 {0}💰 没了", fmt(p.a)), small ? lz("输得起的钱，才叫投资。") : lz("投资之前，先想好最坏的结果。"), good: false)
            }
        case "laowang":
            let ran = r < 0.6
            switch p.b {
            case 1:
                reveal(ran ? lz("老王跑路了，投钱的邻居一个都没拿回来") : lz("老王的项目真的翻倍了，投钱的邻居都在笑"),
                       ran ? lz("看不懂的钱，不赚也是一种赚。") : lz("错过一次机会，好过掉进一次陷阱。"), good: ran)
            default:
                let small = p.b == 2
                if ran {
                    s.totalLost += p.a
                    reveal(lz("老王跑路了，你的 {0}💰 打了水漂", fmt(p.a)), small ? lz("输得起的钱，才叫投资。") : lz("承诺稳赚的，往往稳赔。"), good: false)
                } else {
                    payIn(p.a * 2)
                    reveal(lz("老王的项目真的翻倍了，你拿回 {0}💰", fmt(p.a * 2)), small ? lz("小赚一笔，别因此放大胆子。") : lz("这次赢了，是运气还是本事？"), good: true)
                }
            }
        case "cashmere":
            if r < 0.85 {
                payIn(p.a)
                reveal(lz("羊绒厂按时打来了 {0}💰", fmt(p.a)), lz("看准了人，赊账也能做。"), good: true)
            } else {
                let half = p.a / 2
                payIn(half)
                s.totalLost += p.a - half
                reveal(lz("羊绒厂资金链断了，只付了一半：{0}💰", fmt(half)), lz("回款之前，都不算赚到。"), good: false)
            }
        case "roof":
            if r < 0.5 {
                let n = loseSheep(2, "🏚️")
                payOut(p.a, lz("🏚️ 修羊圈"))
                reveal(lz("一场大风，凑合补的羊圈整个塌了：压死 {0} 只羊，还得花 {1}💰 重修", n, fmt(p.a)), lz("小洞不补，大洞吃苦。"), good: false)
            } else {
                reveal(lz("凑合补的羊圈撑过了雨季"), lz("这次侥幸撑过去了，侥幸不是策略。"), good: true)
            }
        case "school":
            if p.b == 1 {
                payIn(p.a * 3)
                reveal(lz("孩子从城里的大学毕业了，第一份工资寄回 {0}💰", fmt(p.a * 3)), lz("教育是最长的投资。"), good: true)
            } else {
                payIn(p.a)
                reveal(lz("孩子在镇上长大，学会了放羊和修车，寄回 {0}💰", fmt(p.a)), lz("爱不在于花了多少钱。"), good: true)
            }
        case "tax":
            if r < 0.4 {
                payOut(p.a * 3, lz("🧾 罚款"))
                adjRep(-8)
                reveal(lz("税务稽查来了：补税加罚款，一共 {0}💰", fmt(p.a * 3)), lz("逃掉的税，会带着利息回来。"), good: false)
            } else {
                reveal(lz("拖着的税一直没人来催"), lz("侥幸不是策略。"), good: true)
            }
        case "race":
            if r < 0.25 {
                let win = p.a * 7 / 2
                payIn(win)
                reveal(lz("你押的马冲过了终点！赢回 {0}💰", fmt(win)), lz("赢一次就收手，才是赢。"), good: true)
            } else {
                s.totalLost += p.a
                reveal(lz("你押的马跑了第三，{0}💰 没了", fmt(p.a)), lz("十赌九输，那一次赢也是诱饵。"), good: false)
            }
        case "coin":
            if r < 0.3 {
                payIn(p.a * 3)
                reveal(lz("草原币又涨了三倍，你及时卖掉，拿回 {0}💰", fmt(p.a * 3)), lz("泡沫里赚到的钱，要记得及时离场。"), good: true)
            } else {
                s.totalLost += p.a
                reveal(lz("草原币一夜归零，外甥的电话也打不通了"), p.b == 1 ? lz("看不懂的东西，涨得再快也别碰。") : lz("输得起的钱，才叫投资。"), good: false)
            }
        case "friend":
            if r < 0.55 {
                let back = p.a * 6 / 5
                payIn(back)
                adjRep(2)
                reveal(lz("巴特尔按时还了钱，还多给了 {0}💰 利息", fmt(back - p.a)), lz("朋友之间，信用是最好的礼物。"), good: true)
            } else {
                s.totalLost += p.a
                reveal(lz("一年过去了，巴特尔见到你就绕道走，{0}💰 没还", fmt(p.a)), lz("借出去的钱，就当送出去的。"), good: false)
            }
        case "charity":
            if r < 0.6 {
                let n = addLambs(2)
                if n > 0 {
                    adjRep(5)
                    reveal(lz("学校修好了。乡亲们记得你，送来 {0} 只小羊", n), lz("善意会绕一圈回来。"), good: true)
                } else {
                    reveal(lz("学校修好了，孩子们在新教室里念书"), lz("给出去的，不一定回来，但会让你成为你想成为的人。"), good: true)
                }
            } else {
                reveal(lz("学校修好了，孩子们在新教室里念书"), lz("给出去的，不一定回来，但会让你成为你想成为的人。"), good: true)
            }
        case "plague":
            let outbreak = r < 0.5
            if p.b == 1 {
                reveal(outbreak ? lz("羊瘟真的来了，打过疫苗的羊群安然无恙") : lz("羊瘟是谣言，疫苗钱买了个安心"),
                       lz("保险的价值，在事故发生前看不出来。"), good: true)
            } else if outbreak {
                let n = loseSheep(max(1, s.sheep.count * 3 / 10), "🦠")
                reveal(lz("羊瘟真的来了，没打疫苗的羊群死了 {0} 只", n), lz("省下的小钱，赔进了大钱。"), good: false)
            } else {
                reveal(lz("羊瘟只是谣言，你省下了疫苗钱"), lz("这次运气好，下次呢？"), good: true)
            }
        case "blizzard":
            let storm = r < 0.65
            if p.b == 1 {
                reveal(storm ? lz("暴风雪来了，加固过的羊圈稳稳的") : lz("暴风雪绕过了草原，羊圈白加固了"),
                       storm ? lz("未雨绸缪，比亡羊补牢便宜。") : lz("没来也好，有备无患。"), good: true)
            } else if storm {
                let n = loseSheep(max(1, s.sheep.count / 5), "🌨️")
                reveal(lz("暴风雪来了，冻死了 {0} 只羊", n), lz("天有不测风云，羊圈要早修。"), good: false)
            } else {
                reveal(lz("暴风雪绕过了草原，你赌赢了"), lz("这次躲过去了。"), good: true)
            }
        default:
            resolveRisk(p)
        }
    }

    // MARK: 介绍卡
    func cardsIntroCard() -> Choice {
        Choice(icon: "🎴", title: lzk("新玩法：机会卡与命运卡"),
               body: lz("人生不只是放羊。从现在起，大约每 30–45 分钟会来一张抉择卡：邻居的病羊、老王的稳赚项目、家人生病、汽车销售、赛马、羊瘟传闻……\n")
                   + lz("很多选择的结果不会马上揭晓，可能半小时、半年、甚至好几年后才见分晓。卡片可以点「稍后」先收起，等你有空再选。"),
               options: [
                ChoiceOption(title: lzk("🎴 来吧"), detail: lz("每 30–45 分钟一张"), result: lz("🎴 命运的卡牌开始发了"),
                             insight: lz("人生是一连串的选择。"), apply: { [weak self] in self?.s.cardSlow = false }),
                ChoiceOption(title: lzk("🐢 慢一点"), detail: lz("每 45–70 分钟一张"), result: lz("🐢 卡牌会来得慢一些"),
                             insight: lz("人生是一连串的选择。"), apply: { [weak self] in self?.s.cardSlow = true }),
               ])
    }

    var cardsRulesText: String {
        [
            lz("大约每 {0} 分钟（游戏开着的时间）来一张抉择卡，一共 40 张，最近抽过的 12 张不重复：", s.cardSlow ? "45–70" : "30–45"),
            lz("• 🎴 小买卖：病羊、二手剪毛机、草料团购、走失的羊"),
            lz("• 🎴 大机会：草场转让、合伙开店、老王的项目、羊绒赊账、良种公羊"),
            lz("• 🎴 意外开销：羊圈漏雨、家人生病、孩子上学、税务员上门（有的必须付）"),
            lz("• 🎴 诱惑：汽车销售（买了每小时要养车）、赛马下注、草原币"),
            lz("• 🎴 人情：朋友借钱、学校募捐、牧羊犬下崽 · 🎴 诱惑里还有：邻居教你骗保"),
            lz("• 🎴 人生：孩子的生日、同学聚会、嘎查长、身体出问题、夜校、春节回家、收徒弟"),
            lz("• 🎴 还有：邻居甩卖羊群、陌生电话、彩票、深井、游客、合作社、遗产、饭店订单、评比、担保、直播、催债、暴风雪夜"),
            lz("• 很多选择的结果延迟揭晓：10 分钟到好几年不等。揭晓时会弹出结果和一句感悟，同一张卡，赌赢和赌输的感悟不一样"),
            lz("• 卡片可以「稍后」收起，收起时顶部有 📜 小条；狼来时卡片自动收起。等你选完，下一张才会来"),
            lz("现在：下一张约 {0} 分钟后 · 待揭晓 {1} 件 · 一共抽过 {2} 张", cardMinutesLeft, s.pendings.count, s.cardCount),
        ].joined(separator: "\n")
    }
}
