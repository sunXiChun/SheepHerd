// 放羊 · 第 2 轮：市场行情
// 羊价指数 · 草原日报 · 内部消息 · 黑天鹅（暴涨暴跌 + 延迟揭晓的抉择）· 收购商锁价合同
import Cocoa

// MARK: - 数值与文案
enum Market {
    static let period: Double = 600          // 每 10 分钟变一次价
    static let minIndex = 0.6
    static let maxIndex = 1.6
    static let newsAcc = 0.7                 // 日报准确率
    static let insiderAcc = 0.9              // 内部消息准确率
    static let shockChance = 0.07            // 每期黑天鹅概率
    static let shockSize = 0.35
    static let contractChance = 0.2
    static let contractPeriods = 3
    static let penalty = 30                  // 合同交不出货，每只赔 30
    static let reviewPeriods = 3             // 暴涨暴跌时的抉择，3 期后揭晓
    static let historyCap = 72               // 保留 12 小时的行情

    static let bullNews = [
        lz("城里涮羊肉馆扎堆开业，羊肉供不应求"),
        lz("羊绒大衣成了今年的爆款，收购商四处找货"),
        lz("外地客商进草原抢收活羊"),
        lz("节日临近，羊肉订单翻倍"),
        lz("牧区补贴政策出台，人人看好养羊"),
    ]
    static let bearNews = [
        lz("进口冻羊肉大批到岸，价格承压"),
        lz("邻县羊群扩栏，集市上羊太多了"),
        lz("羊毛出口订单减少，仓库堆满了货"),
        lz("天气转暖，羊肉进入消费淡季"),
        lz("收购商压价：今年的羊太多了"),
    ]
    static let flatNews = [
        lz("集市平静，买卖双方都在观望"),
        lz("草原风调雨顺，价格波澜不惊"),
        lz("收购商说：这阵子不好说"),
    ]
    static let crashNews = [
        lz("📉 突发：邻县传出羊瘟谣言，大家都在抛售"),
        lz("📉 突发：大型肉联厂停产检修，收购价腰斩"),
        lz("📉 突发：一夜之间进口羊肉关税下调"),
    ]
    static let boomNews = [
        lz("📈 突发：城里火锅连锁抢购活羊"),
        lz("📈 突发：羊绒价格大涨，羊价跟着飞"),
        lz("📈 突发：外地羊群遭灾，客商都来这边收羊"),
    ]

    static let reviewWhat = ["", lz("暴跌时恐慌卖出"), lz("暴跌时拿住不卖"), lz("暴跌时抄底买入"),
                             lz("暴涨时高位卖出"), lz("暴涨时追高买入"), lz("暴涨时按兵不动")]

    static func dir(_ d: Double) -> Int { d > 0.025 ? 1 : (d < -0.025 ? -1 : 0) }
    static func other(_ c: Int) -> Int { [-1, 0, 1].filter { $0 != c }.randomElement() ?? 0 }
    static func call(_ c: Int) -> String { c > 0 ? lz("看涨") : (c < 0 ? lz("看跌") : lz("持平")) }
    static func callIcon(_ c: Int) -> String { c > 0 ? "📈" : (c < 0 ? "📉" : "➖") }
    static func callColor(_ c: Int) -> NSColor {
        c > 0 ? rgb(0.55, 0.95, 0.45) : (c < 0 ? rgb(1, 0.55, 0.45) : NSColor(white: 1, alpha: 0.85))
    }
    static func pct(_ v: Double) -> Int { Int((v * 100).rounded()) }
    static func signedPct(_ v: Double) -> String {
        let p = Int((v * 100).rounded())
        return (p >= 0 ? "+" : "") + "\(p)%"
    }
}

// MARK: - 行情逻辑
extension Game {
    /// 卖羊、卖羊毛用的指数：签了合同就按锁定价
    var sellIndex: Double { s.lockLeft > 0 ? s.lockIndex : s.priceIndex }
    var regimeName: String { s.priceTrend > 0 ? lz("牛市") : (s.priceTrend < 0 ? lz("熊市") : lz("震荡")) }
    var insiderCost: Int { 20 * (levelIndex + 1) }
    var hasInsider: Bool { s.insiderCall != 9 }
    var priceMinutesLeft: Int { Int(ceil(max(0, Market.period - s.priceTick) / 60)) }
    /// 最可信的预测：买了内部消息就用内部消息
    var bestCall: (Int, Bool) { hasInsider ? (s.insiderCall, true) : (s.newsCall, false) }

    func priceAt(_ sh: Sheep, _ idx: Double) -> Int {
        guard sh.isAdult else { return 0 }
        return Int((Double(value(sh)) * (marketOpen ? Rule.marketBonus : 1) * seasonRule.sellBonus * idx * truckBonus * (s.perks.contains("coop") ? 1.08 : 1)).rounded())
    }

    /// 按市价算的身价（财富值用它）
    func marketValue(_ sh: Sheep) -> Int { Int((Double(value(sh)) * s.priceIndex).rounded()) }
    func woolPriceAt(_ idx: Double) -> Int { max(1, Int((Double(Rule.woolPrice) * (1 + (idx - 1) * 0.5) * woolBizMult * (s.perks.contains("shears") ? 1.25 : 1) * stageWoolMult * (s.perks.contains("live") ? 1.15 : 1) * (s.perks.contains("frail") ? 0.85 : 1)).rounded())) }
    var woolPrice: Int { woolPriceAt(sellIndex) }
    var marketWoolPrice: Int { woolPriceAt(s.priceIndex) }
    var herdValue: Int { s.sheep.reduce(0) { $0 + marketValue($1) } }

    var marketTip: String {
        let (c, ins) = bestCall
        var t = lz("🐑 羊价 {0}%（{1}）· 买卖羊都按它算 · ⏱ {2} 分钟后变动", Market.pct(s.priceIndex), regimeName, priceMinutesLeft)
            + lz(" · {0}：下期{1}", ins ? lz("🕵 内部消息") : lz("📰 日报"), Market.call(c))
        if s.lockLeft > 0 { t += lz(" · ✍️ 合同锁价 {0}%", Market.pct(s.lockIndex)) }
        return t + lz(" · 点开看行情")
    }

    // MARK: 每帧
    func tickMarket(_ dt: Double) {
        if s.priceHistory.isEmpty { setupMarket() }
        if s.financeIntro && !s.priceIntro && introReady(1) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.priceIntro = true
            queueChoice(priceIntroCard(), after: 3)
        }
        s.priceTick += dt
        if s.priceTick >= Market.period {
            s.priceTick = 0
            advanceMarket()
        }
    }

    func setupMarket() {
        s.priceIndex = 1
        s.priceHistory = [1]
        s.priceTrend = 0
        s.trendLeft = 0
        rollNext()
        publishNews(shock: 0)
    }

    /// 提前算好下一期的价格（日报和内部消息就是在猜它）
    func rollNext() {
        if s.trendLeft <= 0 {
            let r = Double.random(in: 0...1)
            s.priceTrend = r < 0.4 ? 1 : (r < 0.8 ? -1 : 0)
            s.trendLeft = Int.random(in: 3...6)
        }
        s.trendLeft -= 1
        let idx = s.priceIndex
        let drift = Double(s.priceTrend) * Double.random(in: 0.04...0.11)
        let noise = Double.random(in: -0.05...0.05)
        let revert = 0.1 * (1 - idx)          // 离 100% 越远，越容易被拉回来
        s.priceNext = min(Market.maxIndex, max(Market.minIndex, idx * (1 + drift + noise) + revert))
    }

    func publishNews(shock: Int) {
        let pool: [String]
        if shock < 0 {
            pool = Market.crashNews
        } else if shock > 0 {
            pool = Market.boomNews
        } else if s.priceTrend > 0 {
            pool = Market.bullNews
        } else if s.priceTrend < 0 {
            pool = Market.bearNews
        } else {
            pool = Market.flatNews
        }
        s.news = pool.randomElement() ?? ""
        let actual = Market.dir(s.priceNext / max(0.01, s.priceIndex) - 1)
        s.newsCall = Double.random(in: 0...1) < Market.newsAcc ? actual : Market.other(actual)
        s.insiderCall = 9
        s.insiderMag = 0
    }

    func advanceMarket() {
        let old = s.priceIndex
        var idx = s.priceNext
        var shock = 0
        if s.priceHistory.count > 3 && Double.random(in: 0...1) < Market.shockChance {
            shock = Bool.random() ? -1 : 1
            idx *= shock < 0 ? (1 - Market.shockSize) : (1 + Market.shockSize)
        }
        idx = min(Market.maxIndex, max(Market.minIndex, idx))

        // 给上一期的预测打分（黑天鹅也算在里面：谁都猜不到）
        let actual = Market.dir(idx / max(0.01, old) - 1)
        s.newsTotal += 1
        if s.newsCall == actual { s.newsRight += 1 }
        if hasInsider {
            s.insiderTotal += 1
            if s.insiderCall == actual { s.insiderRight += 1 }
        }

        s.priceIndex = idx
        s.priceHistory.append(idx)
        if s.priceHistory.count > Market.historyCap { s.priceHistory.removeFirst(s.priceHistory.count - Market.historyCap) }
        stepShares(shock)

        if s.lockLeft > 0 {
            if s.lockLeft == 1 { finishContract() }   // 最后一期：按锁定价交货
            s.lockLeft -= 1
        }
        if s.reviewLeft > 0 {
            s.reviewLeft -= 1
            if s.reviewLeft == 0 { revealReview() }
        }
        if shock != 0 {
            // 黑天鹅之后：六成会反弹 / 回落，四成继续
            s.priceTrend = Double.random(in: 0...1) < 0.6 ? -shock : shock
            s.trendLeft = 3
        }
        rollNext()
        publishNews(shock: shock)

        if shock != 0 {
            handleShock(shock, old: old)
        } else {
            let moved = abs(idx - old) >= 0.005 ? lz("  ·  羊价 {0}% → {1}%", Market.pct(old), Market.pct(idx)) : ""
            say("📰 \(s.news)" + moved, 7)
            if s.lockLeft == 0 && s.reviewLeft == 0 && !adults.isEmpty && s.priceIntro && choice == nil
                && choiceQueue.isEmpty && Double.random(in: 0...1) < Market.contractChance {
                queueChoice(contractCard(), after: 8)
            }
        }
        save()
    }

    // MARK: 内部消息
    func buyInsider() {
        guard !hasInsider else { say(lz("这一期的内部消息已经买过了")); return }
        let cost = insiderCost
        guard s.coins >= cost else { say(lz("金币不够买内部消息（{0}💰）", cost)); sfx("Funk", 0.25); return }
        s.coins -= cost
        recordPaid(cost, lz("🕵 情报"))
        revealInsider(announce: true)
        sfx("Purr", 0.3)
        save()
    }

    func revealInsider(announce: Bool) {
        let real = s.priceNext / max(0.01, s.priceIndex) - 1
        let actual = Market.dir(real)
        if Double.random(in: 0...1) < Market.insiderAcc {
            s.insiderCall = actual
            s.insiderMag = real + Double.random(in: -0.03...0.03)
        } else {
            let c = Market.other(actual)
            s.insiderCall = c
            s.insiderMag = c == 0 ? Double.random(in: -0.02...0.02) : Double(c) * Double.random(in: 0.04...0.1)
        }
        guard announce else { return }
        let tip = lz("信息也是成本，也是资产。")
        let isNew = learn(tip)
        banner(lz("🕵 内部消息：下期羊价{0}，约 {1}\n（大约 9 成准）", Market.call(s.insiderCall), Market.signedPct(s.insiderMag))
               + (isNew ? lz("\n💡 {0}（新感悟）", tip) : ""), 5)
    }

    // MARK: 买卖时的感悟
    func noteTrade(sell: Bool, n: Int) {
        s.workLoad += Double(n)
        let i = s.priceIndex
        if n >= 3 { diary(lz("羊价 {0}% 时{1} {2} 只{3}", Market.pct(i), sell ? lz("卖出") : lz("买入"), n, sell ? lz("大羊") : lz("小羊"))) }
        guard !tradeQuiet else { return }
        var tip: String?
        if sell && i < 0.8 {
            tip = lz("恐慌时卖出，常常卖在最低点。")
        } else if sell && i > 1.3 {
            tip = lz("高位卖出靠耐心，不靠运气。")
        } else if !sell && i < 0.8 {
            tip = lz("便宜的时候买，需要勇气。")
        } else if !sell && i > 1.3 {
            tip = lz("追高买入，赚的是心跳。")
        }
        if let t = tip, learn(t) { banner(lz("💡 {0}（新感悟）", t), 3.5) }
    }

    /// 合同期内卖羊：记下比随行就市多赚 / 少赚多少，并扣减交货数
    func noteContractSale(_ sh: Sheep, _ p: Int) {
        guard s.lockLeft > 0 else { return }
        s.lockDiff += p - priceAt(sh, s.priceIndex)
        if s.lockQty > 0 { s.lockQty -= 1 }
    }

    // MARK: 黑天鹅
    func handleShock(_ shock: Int, old: Double) {
        priceFlashUntil = Date().addingTimeInterval(30)
        let was = Market.pct(old), now = Market.pct(s.priceIndex)
        sfx(shock < 0 ? "Basso" : "Hero", 0.4)
        onNotify?(shock < 0 ? lz("📉 羊价暴跌！{0}% → {1}%", was, now) : lz("📈 羊价暴涨！{0}% → {1}%", was, now), s.news)
        diary(lz("羊价{0}：{1}% → {2}%", shock < 0 ? lz("暴跌") : lz("暴涨"), was, now))
        if adults.isEmpty && s.coins < lambPrice {
            banner(lz("{0}\n羊价 {1}% → {2}%", s.news, was, now), 5)
            return
        }
        queueChoice(shock < 0 ? crashCard(old) : boomCard(old), after: 1)
    }

    var affordableLambs: Int {
        min(5, max(0, capacity - s.sheep.count), max(0, s.coins) / max(1, lambPrice))
    }

    func crashCard(_ old: Double) -> Choice {
        let was = Market.pct(old), now = Market.pct(s.priceIndex)
        let a = adults.count, lp = lambPrice, k = affordableLambs
        var opts: [ChoiceOption] = []
        if a > 0 {
            opts.append(ChoiceOption(title: lzk("😱 跟着抛售"), detail: lz("卖掉全部 {0} 只大羊", a), result: lz("😱 卖掉了大羊。三期后见分晓"),
                                     insight: "", apply: { [weak self] in
                guard let self = self else { return }
                self.tradeQuiet = true
                self.sellAll()
                self.tradeQuiet = false
                self.startReview(1)
            }))
        }
        opts.append(ChoiceOption(title: lzk("🧘 拿住不卖"), detail: lz("等它涨回来"), result: lz("🧘 你决定拿住。三期后见分晓"),
                                 insight: "", apply: { [weak self] in self?.startReview(2) }))
        if k > 0 {
            opts.append(ChoiceOption(title: lzk("🛒 抄底"), detail: lz("买 {0} 只小羊 · {1}💰/只", k, lp), result: lz("🛒 抄底买了小羊。三期后见分晓"),
                                     insight: "", apply: { [weak self] in
                guard let self = self else { return }
                self.tradeQuiet = true
                self.buyLambs(k)
                self.tradeQuiet = false
                self.startReview(3)
            }))
        }
        return Choice(icon: "📉", title: lzk("羊价暴跌！{0}% → {1}%", was, now),
                      body: lz("{0}\n集市上人心惶惶，邻居们都在贱卖。你有 {1} 只大羊、{2}💰。\n", s.news, a, fmt(s.coins))
                          + lz("黑天鹅之后，羊价可能反弹，也可能继续跌。你的选择 3 期（约 30 分钟）后见分晓。"),
                      options: opts)
    }

    func boomCard(_ old: Double) -> Choice {
        let was = Market.pct(old), now = Market.pct(s.priceIndex)
        let a = adults.count, half = (adults.count + 1) / 2, lp = lambPrice, k = affordableLambs
        var opts: [ChoiceOption] = []
        if a > 0 {
            opts.append(ChoiceOption(title: lzk("💰 高位卖一半"), detail: lz("卖 {0} 只最值钱的大羊", half), result: lz("💰 高位卖出了一半大羊。三期后见分晓"),
                                     insight: "", apply: { [weak self] in
                guard let self = self else { return }
                let (n, total) = self.sellTopHalf()
                if n > 0 { self.say(lz("💰 高位卖出 {0} 只大羊 +{1}", n, total)) }
                self.startReview(4)
            }))
        }
        if k > 0 {
            opts.append(ChoiceOption(title: lzk("📈 追高买小羊"), detail: lz("买 {0} 只 · {1}💰/只", k, lp), result: lz("📈 追高买了小羊。三期后见分晓"),
                                     insight: "", apply: { [weak self] in
                guard let self = self else { return }
                self.tradeQuiet = true
                self.buyLambs(k)
                self.tradeQuiet = false
                self.startReview(5)
            }))
        }
        opts.append(ChoiceOption(title: lzk("🧘 不动"), detail: lz("看看再说"), result: lz("🧘 你按兵不动。三期后见分晓"),
                                 insight: "", apply: { [weak self] in self?.startReview(6) }))
        return Choice(icon: "📈", title: lzk("羊价暴涨！{0}% → {1}%", was, now),
                      body: lz("{0}\n人人都说还会涨。你有 {1} 只大羊、{2}💰。\n", s.news, a, fmt(s.coins))
                          + lz("暴涨之后，羊价可能回落，也可能继续涨。你的选择 3 期（约 30 分钟）后见分晓。"),
                      options: opts)
    }

    func sellTopHalf() -> (Int, Int) {
        let list = adults.sorted { sellPrice($0) > sellPrice($1) }
        let ids = list.prefix((list.count + 1) / 2).map { $0.id }
        var total = 0
        for id in ids { total += sell(id: id) }
        if !ids.isEmpty {
            complete(.sell)
            sfx("Glass", 0.4)
        }
        return (ids.count, total)
    }

    func startReview(_ kind: Int) {
        s.reviewKind = kind
        s.reviewIndex = s.priceIndex
        s.reviewLeft = Market.reviewPeriods
        diary(lz("{0}（羊价 {1}%）", Market.reviewWhat[min(6, max(0, kind))], Market.pct(s.priceIndex)))
    }

    /// 三期后揭晓当时的决定
    func revealReview() {
        let ch = s.priceIndex / max(0.01, s.reviewIndex) - 1
        let up = ch > 0.02, down = ch < -0.02
        let p = "\(abs(Market.pct(ch)))%"
        let crashMoved = up ? lz("回升了 {0}", p) : (down ? lz("又跌了 {0}", p) : lz("基本没动"))
        let boomMoved = up ? lz("又涨了 {0}", p) : (down ? lz("回落了 {0}", p) : lz("基本没动"))
        let kind = s.reviewKind
        let tip: String
        switch kind {
        case 1: tip = up ? lz("恐慌时卖出，常常卖在最低点。") : lz("止损不丢人，扛不住才可怕。")
        case 2: tip = up ? lz("坐得住，也是一种本事。") : lz("拿住不是信仰，要算清扛得住多久。")
        case 3: tip = up ? lz("别人恐惧时贪婪——前提是你扛得住。") : lz("便宜还可以更便宜。")
        case 4: tip = down ? lz("高位卖出靠耐心，不靠运气。") : lz("卖飞也是赚，别和后悔较劲。")
        case 5: tip = up ? lz("这次赢了，是运气还是本事？") : lz("追高买入，赚的是心跳。")
        case 6: tip = lz("看不懂的时候，不动也是一种选择。")
        default: return
        }
        s.reviewKind = 0
        let text = lz("{0}，之后羊价{1}", Market.reviewWhat[kind], kind <= 3 ? crashMoved : boomMoved)
        let isNew = learn(tip)
        diary(text)
        banner(lz("⏳ 三期前的决定揭晓了\n{0}\n💡 {1}", text, tip) + (isNew ? lz("（新感悟）") : ""), 6)
        sfx(isNew ? "Hero" : "Purr", 0.35)
    }

    // MARK: 收购合同
    func contractCard() -> Choice {
        let qty = max(1, min(3, adults.count))
        let (c, ins) = bestCall
        let pctNow = Market.pct(s.priceIndex)
        let body = lz("收购商老李想签一份锁价合同：接下来 {0} 期（约 30 分钟），你卖羊、卖羊毛都按签约时的羊价结算", Market.contractPeriods)
            + lz("（现在 {0}%，羊毛 {1}💰/身）。\n", pctNow, marketWoolPrice)
            + lz("到期自动按锁定价交货 {0} 只大羊，交不出每只赔 {1}💰。\n", qty, Market.penalty)
            + lz("{0}说下期{1}。跌了你赚，涨了你亏。", ins ? lz("🕵 内部消息") : lz("📰 日报"), Market.call(c))
        return Choice(icon: "✍️", title: lzk("收购商老李上门"), body: body, options: [
            ChoiceOption(title: lzk("✍️ 签合同"), detail: lz("锁定现价 · 交货 {0} 只", qty), result: lz("✍️ 合同签好了：卖羊卖毛按锁定价，到期交货 {0} 只", qty),
                         insight: "", apply: { [weak self] in self?.signContract(qty) }),
            ChoiceOption(title: lzk("🎲 不签"), detail: lz("随行就市"), result: lz("🎲 没签合同，价格跟着行情走"),
                         insight: "", apply: { [weak self] in
                guard let self = self else { return }
                self.diary(lz("没签老李的锁价合同（羊价 {0}%）", Market.pct(self.s.priceIndex)))
            }),
        ])
    }

    func signContract(_ qty: Int) {
        s.lockIndex = s.priceIndex
        s.lockLeft = Market.contractPeriods
        s.lockQty = qty
        s.lockDiff = 0
        diary(lz("和老李签了锁价合同：羊价 {0}%，交货 {1} 只", Market.pct(s.lockIndex), qty))
    }

    func finishContract() {
        var owed = s.lockQty
        var delivered = 0
        while owed > 0, let sh = adults.min(by: { value($0) < value($1) }) {
            _ = sell(id: sh.id)
            delivered += 1
            owed -= 1
        }
        var penalty = 0
        if owed > 0 {
            penalty = owed * Market.penalty
            s.coins -= penalty
            s.totalLost += penalty
            recordPaid(penalty, lz("✍️ 违约金"))
        }
        s.lockQty = 0
        adjRep(penalty > 0 ? -5 : 3)
        let diff = s.lockDiff - penalty
        let tip: String
        if penalty > 0 {
            tip = lz("签合同前，先想想自己交不交得出货。")
        } else if diff > 0 {
            tip = lz("锁价让你躲过了下跌。")
        } else if diff < 0 {
            tip = lz("锁定价格，就是放弃暴利来换安心。")
        } else {
            tip = lz("合同的价值，在于你睡得着觉。")
        }
        let isNew = learn(tip)
        var msg = lz("✍️ 和老李的合同到期了") + (delivered > 0 ? lz("，交货 {0} 只大羊", delivered) : "")
        msg += lz("\n比随行就市") + (diff >= 0 ? lz("多赚 {0}💰", fmt(diff)) : lz("少赚 {0}💰", fmt(-diff))) + (penalty > 0 ? lz("（含违约金 -{0}）", penalty) : "")
        msg += "\n💡 \(tip)" + (isNew ? lz("（新感悟）") : "")
        banner(msg, 6)
        diary(lz("锁价合同到期：比市价{0} {1}💰", diff >= 0 ? lz("多赚") : lz("少赚"), abs(diff)))
        s.lockDiff = 0
    }

    // MARK: 介绍卡
    func priceIntroCard() -> Choice {
        Choice(icon: "📰", title: lzk("新玩法：羊价行情"),
               body: lz("草原上的羊价每 10 分钟变一次，在 60%–160% 之间涨跌。买小羊、卖大羊、羊毛都跟着变，财富值也按市价算。\n")
                   + lz("右上角 🐑 是羊价指数，📰 是草原日报对下一期的预测（大约 7 成准）。花点钱能买 🕵 内部消息（大约 9 成准）。\n")
                   + lz("偶尔会有暴涨暴跌，收购商也会上门签锁价合同。低买高卖，说起来容易。"),
               options: [
                ChoiceOption(title: lzk("📰 我会看日报"), detail: lz("自己判断行情"), result: lz("📰 订了一份草原日报"),
                             insight: lz("低买高卖，说起来容易。"), apply: {}),
                ChoiceOption(title: lzk("🕵 免费试一条内部消息"), detail: lz("老李悄悄告诉你"), result: lz("🕵 第一条内部消息送你了：看右上角的 🕵"),
                             insight: lz("信息也是成本，也是资产。"), apply: { [weak self] in self?.revealInsider(announce: false) }),
               ])
    }

    var marketRulesText: String {
        [
            lz("羊价指数每 10 分钟变一次（60%–160%），现在 {0}%（{1}）。", Market.pct(s.priceIndex), regimeName),
            lz("• 买小羊、卖大羊都按指数算：便宜时买小羊，养大后在高位卖，就是低买高卖"),
            lz("• 羊毛价格也跟着变，但只有一半幅度；财富值按市价算：牛市里你觉得自己很有钱，熊市里又觉得很穷——羊还是那些羊"),
            lz("• 📰 草原日报：每期预测下一期涨跌，大约 7 成准；看标题也能猜出大势（牛市、熊市一般持续 3–6 期）"),
            lz("• 🕵 内部消息：花 {0}💰 买，大约 9 成准，还告诉你涨跌幅度", insiderCost),
            lz("• 🎲 黑天鹅：每期约 7% 机会暴跌或暴涨 35%，日报也预测不到。你当时的选择 3 期后揭晓"),
            lz("• ✍️ 收购合同：收购商偶尔上门，按现价锁定 30 分钟，期间卖羊和羊毛都按锁定价；到期自动交货，交不出每只赔 {0}💰", Market.penalty),
            lz("• 集市 ×1.5、秋收 +20% 和羊价指数叠加：集市赶上牛市，能卖出天价"),
        ].joined(separator: "\n")
    }
}

// MARK: - 牧场：羊价小面板
extension PastureView {
    func drawTicker(_ g: Game, t: CGFloat) {
        let W = bounds.width, H = bounds.height
        guard HUD.showTicker(W) else {
            tickerRect = .zero
            return
        }
        let r = NSRect(x: W - 10 - HUD.coinW - 8 - HUD.tickerW, y: H - 10 - 46, width: HUD.tickerW, height: 46)
        tickerRect = r
        panel(r)
        let h = g.s.priceHistory
        let idx = g.s.priceIndex
        let prev = h.count >= 2 ? h[h.count - 2] : idx
        let col = idx >= 1 ? rgb(0.76, 0.90, 0.56) : rgb(1, 0.64, 0.55)
        if Date() < g.priceFlashUntil {
            col.withAlphaComponent(0.5 + 0.4 * sin(t * 6)).setStroke()
            let bp = NSBezierPath(roundedRect: r, xRadius: 10, yRadius: 10)
            bp.lineWidth = 2.5
            bp.stroke()
        }
        let left = r.minX + 9, right = r.maxX - 9

        // 第一行：🐑 羊价 ▲（左）· 下次变动倒计时（右）
        drawEmoji("🐑", at: NSPoint(x: left + 6, y: r.maxY - 14), size: 14, flip: false)
        let arrow = abs(idx - prev) < 0.005 ? "" : (idx > prev ? " ▲" : " ▼")
        let pw = hudText("\(Market.pct(idx))%" + arrow, x: left + 18, y: r.maxY - 23, maxW: r.width * 0.55, size: 14, color: col) { gameMono($0, .heavy) }
        let clock = lz("⏱{0}分", g.priceMinutesLeft) + (g.s.lockLeft > 0 ? " ✍️" : "")
        hudText(clock, x: right, y: r.maxY - 17, maxW: right - (left + 18 + pw + 6), size: 9.5,
                color: PastureUI.cream.withAlphaComponent(0.85), right: true) { gameMono($0, .semibold) }

        // 第二行：迷你走势（左）· 📰/🕵 预测（右），图标和文字分开画
        let (c, ins) = g.bestCall
        let ff = gameFont(9.5, .bold)
        let cw = hudText(Market.call(c), x: right, y: r.minY + 4, maxW: r.width * 0.45, size: 9.5, color: Market.callColor(c), right: true) { gameFont($0, .bold) }
        let iconX = right - cw - 8
        drawEmoji(ins ? "🕵" : "📰", at: NSPoint(x: iconX, y: hudMid(r.minY + 4, ff)), size: 11, flip: false)
        let sp = NSRect(x: left, y: r.minY + 6, width: max(20, min(64, iconX - 10 - left)), height: 12)
        let pts = Array(h.suffix(12))
        if pts.count >= 2 {
            let lo = min(pts.min() ?? 1, 0.95), hi = max(pts.max() ?? 1, 1.05)
            func p(_ i: Int) -> NSPoint {
                NSPoint(x: sp.minX + sp.width * CGFloat(i) / CGFloat(pts.count - 1),
                        y: sp.minY + sp.height * CGFloat((pts[i] - lo) / (hi - lo)))
            }
            let baseY = sp.minY + sp.height * CGFloat((1 - lo) / (hi - lo))
            PastureUI.cream.withAlphaComponent(0.20).setFill()
            NSRect(x: sp.minX, y: baseY, width: sp.width, height: 0.8).fill()
            let path = NSBezierPath()
            path.move(to: p(0))
            for i in 1..<pts.count { path.line(to: p(i)) }
            if let area = path.copy() as? NSBezierPath {
                area.line(to: NSPoint(x: sp.maxX, y: sp.minY))
                area.line(to: NSPoint(x: sp.minX, y: sp.minY))
                area.close()
                col.withAlphaComponent(0.17).setFill()
                area.fill()
            }
            col.setStroke()
            path.lineWidth = 1.3
            path.lineJoinStyle = .round
            path.lineCapStyle = .round
            path.stroke()
            let end = p(pts.count - 1)
            col.setFill()
            NSBezierPath(ovalIn: NSRect(x: end.x - 1.5, y: end.y - 1.5, width: 3, height: 3)).fill()
        }
    }
}

// MARK: - 财富庄园窗口：📈 行情页
extension WealthView {
    func drawMarket(_ g: Game, _ r: NSRect, t: CGFloat) {
        let gap: CGFloat = 14
        let lw = (r.width - gap) * 0.58
        let chartH = r.height * 0.58
        let chart = NSRect(x: r.minX, y: r.maxY - chartH, width: lw, height: chartH)
        let table = NSRect(x: r.minX, y: r.minY, width: lw, height: r.height - chartH - 12)
        let rx = r.minX + lw + gap, rw = r.width - lw - gap
        let newsH = r.height * 0.56
        let news = NSRect(x: rx, y: r.maxY - newsH, width: rw, height: newsH)
        let deal = NSRect(x: rx, y: r.minY, width: rw, height: r.height - newsH - 12)
        drawPriceChart(g, chart, t: t)
        drawPriceTable(g, table)
        drawNews(g, news)
        drawDeal(g, deal)
        drawToast(g)
    }

    func drawPriceChart(_ g: Game, _ r: NSRect, t: CGFloat) {
        card(r, lz("📈 羊价指数 · {0}", g.regimeName))
        txt(lz("⏱ {0} 分钟后变动", g.priceMinutesLeft), r.maxX - 14, r.maxY - 21, 11, NSColor(white: 1, alpha: 0.65), weight: .semibold, right: true)
        let area = NSRect(x: r.minX + 46, y: r.minY + 22, width: r.width - 64, height: r.height - 60)
        guard area.height > 20 else { return }
        let lo = 0.5, hi = 1.7
        func yOf(_ v: Double) -> CGFloat { area.minY + area.height * CGFloat((v - lo) / (hi - lo)) }
        for (v, label) in [(0.6, "60%"), (1.0, "100%"), (1.6, "160%")] {
            let y = yOf(v)
            let line = NSBezierPath()
            line.move(to: NSPoint(x: area.minX, y: y))
            line.line(to: NSPoint(x: area.maxX, y: y))
            if v == 1.0 {
                gold.withAlphaComponent(0.5).setStroke()
                let dash: [CGFloat] = [5, 4]
                line.setLineDash(dash, count: 2, phase: 0)
            } else {
                NSColor(white: 1, alpha: 0.12).setStroke()
            }
            line.lineWidth = 1
            line.stroke()
            txt(label, area.minX - 8, y - 7, 9.5, NSColor(white: 1, alpha: 0.5), weight: .semibold, right: true, mono: true)
        }
        if g.s.lockLeft > 0 {
            let y = yOf(g.s.lockIndex)
            let line = NSBezierPath()
            line.move(to: NSPoint(x: area.minX, y: y))
            line.line(to: NSPoint(x: area.maxX, y: y))
            rgb(0.5, 0.8, 1, 0.8).setStroke()
            let dash: [CGFloat] = [3, 3]
            line.setLineDash(dash, count: 2, phase: 0)
            line.lineWidth = 1.5
            line.stroke()
            txt(lz("✍️ 锁价 {0}%", Market.pct(g.s.lockIndex)), area.minX + 4, y + 3, 10, rgb(0.6, 0.85, 1), weight: .bold)
        }
        let h = Array(g.s.priceHistory.suffix(36))
        guard h.count >= 2, let last = h.last else {
            drawText(lz("行情记录中…每 10 分钟一个点"), center: NSPoint(x: area.midX, y: area.midY), size: 11.5,
                     color: NSColor(white: 1, alpha: 0.6), weight: .semibold)
            return
        }
        func pt(_ i: Int) -> NSPoint {
            NSPoint(x: area.minX + area.width * CGFloat(i) / CGFloat(h.count - 1), y: yOf(h[i]))
        }
        let path = NSBezierPath()
        path.move(to: pt(0))
        for i in 1..<h.count { path.line(to: pt(i)) }
        if let fillP = path.copy() as? NSBezierPath {
            fillP.line(to: NSPoint(x: area.maxX, y: area.minY))
            fillP.line(to: NSPoint(x: area.minX, y: area.minY))
            fillP.close()
            NSGradient(colors: [gold.withAlphaComponent(0.02), gold.withAlphaComponent(0.28)])?.draw(in: fillP, angle: 90)
        }
        gold.setStroke()
        path.lineWidth = 2
        path.lineJoinStyle = .round
        path.stroke()
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.55, 0.45)
        for i in 0..<h.count {
            let p = pt(i)
            (h[i] >= 1 ? green : red).setFill()
            NSBezierPath(ovalIn: NSRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5)).fill()
        }
        let end = pt(h.count - 1)
        let pr = 4 + 2 * abs(sin(t * 3))
        gold.withAlphaComponent(0.35).setFill()
        NSBezierPath(ovalIn: NSRect(x: end.x - pr * 1.8, y: end.y - pr * 1.8, width: pr * 3.6, height: pr * 3.6)).fill()
        drawText("\(Market.pct(last))%", center: NSPoint(x: min(end.x, area.maxX - 22), y: min(area.maxY, end.y + 16)), size: 13,
                 color: last >= 1 ? green : red)
        txt(lz("近 {0} 期（约 {1} 分钟）· 绿点高于 100%，红点低于 100%", h.count - 1, (h.count - 1) * 10), area.minX, r.minY + 6, 10,
            NSColor(white: 1, alpha: 0.5), weight: .semibold)
    }

    func drawPriceTable(_ g: Game, _ r: NSRect) {
        card(r, lz("💲 现在的价格"))
        let pct = Market.pct(g.s.priceIndex)
        var rows: [(String, String, String)] = []
        rows.append((lz("🐣 买小羊"), "\(g.lambPrice)💰", lz("基准 {0} × 羊价 {1}%", g.seasonRule.lambPrice, pct)))
        var mult = [lz("羊价 {0}%", Market.pct(g.sellIndex)) + (g.s.lockLeft > 0 ? lz("（合同锁价）") : "")]
        if g.marketOpen { mult.append(lz("集市 ×1.5")) }
        if g.seasonRule.sellBonus != 1 { mult.append(lz("秋收 ×{0}", rateStr(g.seasonRule.sellBonus))) }
        if g.truckBonus > 1 { mult.append(lz("车队 ×{0}", rateStr(g.truckBonus))) }
        let best = g.bestSellPrice
        rows.append((lz("🐑 卖大羊"), best.map { "\($0)💰" } ?? "—",
                     best == nil ? lz("还没有大羊") : lz("最值钱那只 · ") + mult.joined(separator: " × ")))
        let woolOn = g.seasonRule.woolMult > 0
        rows.append((lz("✂️ 羊毛"), woolOn ? lz("{0}💰/身", g.woolPrice) : "—", woolOn ? lz("基准 {0}，跟着羊价变一半", Rule.woolPrice) + (g.woolBizMult > 1 ? lz(" · 作坊 ×{0}", rateStr(g.woolBizMult)) : "") : lz("冬天不长毛")))
        let hv = g.herdValue
        let share = g.wealth > 0 ? Int(Double(hv) / Double(g.wealth) * 100) : 0
        rows.append((lz("🐑 羊群市值"), "\(fmt(hv))💰", lz("{0} 只 · 占财富 {1}%", g.s.sheep.count, share)))
        let rowH = min(26, (r.height - 56) / CGFloat(rows.count))
        var y = r.maxY - 46
        for row in rows {
            txt(row.0, r.minX + 14, y, 12, .white, weight: .bold)
            txt(row.1, r.minX + 120, y, 13, gold, weight: .heavy, mono: true)
            txt(row.2, r.maxX - 14, y + 1, 10.5, NSColor(white: 1, alpha: 0.55), weight: .semibold, right: true)
            y -= rowH
        }
        txt(lz("💡 羊价低时买小羊，养大后等高位再卖；集市赶上牛市，能卖出天价"), r.minX + 14, r.minY + 10, 10.5,
            NSColor(white: 1, alpha: 0.6), weight: .semibold)
    }

    func drawNews(_ g: Game, _ r: NSRect) {
        card(r, lz("📰 草原日报 · 第 {0} 期", g.s.newsTotal + 1))
        let inner = r.width - 28
        let headTop = r.maxY - 32
        para(g.s.news, NSRect(x: r.minX + 14, y: headTop - 44, width: inner, height: 44), 14, .white, weight: .heavy)
        var y = headTop - 44 - 22
        let c = g.s.newsCall
        txt(lz("下期预测：{0} {1}", Market.callIcon(c), Market.call(c)), r.minX + 14, y, 13, Market.callColor(c), weight: .heavy)
        let acc = g.s.newsTotal > 0 ? lz("猜对 {0}/{1} 次", g.s.newsRight, g.s.newsTotal) : lz("大约 7 成准")
        txt(lz("日报战绩：{0}", acc), r.maxX - 14, y + 1, 10.5, NSColor(white: 1, alpha: 0.6), weight: .semibold, right: true)
        y -= 40
        let box = NSRect(x: r.minX + 14, y: y, width: inner, height: 30)
        let bp = NSBezierPath(roundedRect: box, xRadius: 10, yRadius: 10)
        if g.hasInsider {
            insiderRect = .zero
            rgb(0.45, 0.25, 0.7, 0.85).setFill()
            bp.fill()
            let ic = g.s.insiderCall
            drawText(lz("🕵 内部消息：下期{0}，约 {1}", Market.call(ic), Market.signedPct(g.s.insiderMag)), center: NSPoint(x: box.midX, y: box.midY),
                     size: 12.5, color: .white, weight: .heavy)
        } else {
            insiderRect = box
            let can = g.s.coins >= g.insiderCost
            NSGradient(colors: can ? [rgb(0.65, 0.42, 0.98), rgb(0.42, 0.22, 0.78)] : [rgb(0.5, 0.5, 0.5), rgb(0.35, 0.35, 0.35)])?
                .draw(in: bp, angle: -90)
            drawText(lz("🕵 买内部消息 · {0}💰 · 大约 9 成准，还告诉你涨跌幅度", g.insiderCost), center: NSPoint(x: box.midX, y: box.midY),
                     size: 11.5, color: .white, weight: .heavy)
        }
        var foot = lz("消息不是事实：日报大约 7 成准，看标题也能猜大势；黑天鹅谁都预测不到。")
        if g.s.insiderTotal > 0 { foot += lz("\n内部消息战绩：猜对 {0}/{1} 次", g.s.insiderRight, g.s.insiderTotal) }
        let footH = max(10, box.minY - 10 - (r.minY + 8))
        para(foot, NSRect(x: r.minX + 14, y: r.minY + 8, width: inner, height: footH), 10.5, NSColor(white: 1, alpha: 0.55))
    }

    func drawDeal(_ g: Game, _ r: NSRect) {
        card(r, lz("✍️ 收购合同"))
        let dim = NSColor(white: 1, alpha: 0.65)
        let x = r.minX + 14
        var y = r.maxY - 46
        if g.s.lockLeft > 0 {
            txt(lz("锁定羊价 {0}% · 还剩 {1} 期（约 {2} 分钟）", Market.pct(g.s.lockIndex), g.s.lockLeft, g.s.lockLeft * 10), x, y, 12.5,
                rgb(0.6, 0.85, 1), weight: .heavy)
            y -= 21
            txt(lz("到期自动交货 {0} 只大羊，交不出每只赔 {1}💰", g.s.lockQty, Market.penalty), x, y, 11, dim, weight: .semibold)
            y -= 21
            let d = g.s.lockDiff
            txt(lz("到目前比随行就市：") + (d >= 0 ? "+" : "") + fmt(d) + "💰", x, y, 12,
                d >= 0 ? rgb(0.55, 0.95, 0.45) : rgb(1, 0.55, 0.45), weight: .heavy)
            y -= 24
        } else {
            para(lz("暂无合同。收购商老李偶尔会上门，按现价锁定 30 分钟：跌了你赚，涨了你亏，到期还要交货。"),
                 NSRect(x: x, y: y - 26, width: r.width - 28, height: 42), 11, dim)
            y -= 48
        }
        if g.s.reviewLeft > 0 {
            let what = Market.reviewWhat[min(6, max(0, g.s.reviewKind))]
            txt(lz("⏳ 你「{0}」的结果，{1} 期后揭晓", what, g.s.reviewLeft), x, max(r.minY + 10, y), 11.5, gold, weight: .bold)
        }
    }
}
