// 放羊 · 人生大劫：草原大瘟疫 · 百年白灾 · 草原大火 · 一场大病 · 阿爸病重 · 金融危机
// 大约每 3–4.5 小时一场 · 天灾先有 90 秒不祥之兆 · 画面跟着变 · 当场抉择 · 劫后余生得一句 🌟 金色感悟 · 退休时回顾
import Cocoa

enum Catas {
    static let firstDelay: Double = 1200          // 第一场：大约 20 分钟后
    static let gapMin: Double = 3 * 3600
    static let gapMax: Double = 4.5 * 3600
    static let omenLead: Double = 90
    static let names: [String: String] = [
        "plague": lz("🦠 草原大瘟疫"), "blizzard": lz("🌨️ 百年白灾"), "fire": lz("🔥 草原大火"),
        "illness": lz("🏥 一场大病"), "parent": lz("👴 阿爸病重"), "crisis": lz("💸 金融危机"),
    ]
    static let weather: Set<String> = ["plague", "blizzard", "fire", "crisis"]
    /// 劫后余生：每种大劫三条感悟（从头再来 / 吃一堑长一智 / 陪家人）
    static let lessons: [String: [String]] = [
        "plague": [lz("🌟 羊没了可以再养，心不能散。"), lz("🌟 疫苗打在平时，救命在一时。"), lz("🌟 最难的时候，家是最后的羊圈。")],
        "blizzard": [lz("🌟 熬过最冷的冬天，才配得上春天。"), lz("🌟 羊圈要在晴天修。"), lz("🌟 风雪再大，一家人挤在一起就是暖的。")],
        "fire": [lz("🌟 烧掉的是草，烧不掉的是根。"), lz("🌟 防火带不起眼，挡住的是半辈子的心血。"), lz("🌟 人在，一切就还在。")],
        "illness": [lz("🌟 从病床上站起来，才知道能走路是一种幸福。"), lz("🌟 健康是 1，钱是后面的 0。"), lz("🌟 病了才知道，谁一直守在身边。")],
        "crisis": [lz("🌟 潮水退去，才知道谁在裸泳。"), lz("🌟 危机里，现金就是氧气。"), lz("🌟 钱缩水了，日子还得过，人还得笑。")],
    ]
    static let held = lz("🌟 风险管理不是悲观，是对家人负责。")
}

fileprivate func cpct(_ x: Double) -> Int { Int((x * 100).rounded()) }

extension Game {
    // MARK: 状态
    var isAway: Bool { s.awayUntil > lifeNow }
    var awayMinutes: Int { Int(ceil(max(0, s.awayUntil - lifeNow) / 60)) }
    var awayText: String { s.awayWhy == "home" ? lz("🕯 你回老家陪阿爸了，羊毛等回来再剪") : lz("🏥 你还在住院，羊毛等出院再剪") }
    var catMinutesLeft: Int { Int(ceil(max(0, s.nextCatAt - lifeNow) / 60)) }

    func goAway(_ why: String, _ secs: Double) {
        s.awayWhy = why
        s.awayUntil = max(s.awayUntil, lifeNow + secs)
    }

    func startFX(_ kind: String, _ secs: Double) {
        fxKind = kind
        fxStart = Date()
        fxUntil = Date().addingTimeInterval(secs)
    }

    @discardableResult
    func catLose(_ frac: Double, _ icon: String) -> Int {
        let n = Int((Double(s.sheep.count) * min(0.9, max(0, frac))).rounded())
        return loseSheep(n, icon)
    }

    /// 随机挑几个产业各掉一级（有产业保险就赔）
    func damageBiz(_ n: Int) -> [String] {
        var hit: [String] = []
        for _ in 0..<max(0, n) {
            guard let d = Biz.all.filter({ bizLevel($0.id) > 0 }).randomElement() else { break }
            let lv = bizLevel(d.id)
            let spent = s.bizSpent[d.id] ?? 0
            let lost = spent / max(1, lv)
            s.biz[d.id] = lv - 1
            s.bizSpent[d.id] = lv - 1 > 0 ? spent - lost : 0
            if lv - 1 == 0 { bizAcc[d.id] = 0 }
            s.totalLost += lost
            if bizInsActive { payClaim(Int(Double(lost) * Risk.bizPayout)) }
            hit.append(d.icon + d.name)
        }
        return hit
    }

    func dumpShares() {
        guard s.shares > 0 else { return }
        let cash = Int((Double(s.shares) * s.sharePrice * 0.98).rounded())
        s.totalLost += max(0, s.shareCost - cash)
        s.coins += cash
        s.shares = 0
        s.shareCost = 0
    }

    // MARK: 每帧
    func tickCatastrophe(_ dt: Double) {
        guard s.riskIntro, !s.retired else { return }
        if s.nextCatAt < 0 {
            s.nextCatAt = lifeNow + Catas.firstDelay
            return
        }
        if !s.catPending.isEmpty {
            if lifeNow >= s.catAt && !wolfActive && tutorialStep == nil {
                let k = s.catPending
                s.catPending = ""
                strikeCat(k)
            }
            return
        }
        guard lifeNow >= s.nextCatAt, age >= 21, s.disaster.isEmpty, s.catKind.isEmpty, choiceQueue.isEmpty,
              !wolfActive, tutorialStep == nil, !isAway else { return }
        beginCat(pickCat())
    }

    func pickCat() -> String {
        var deck: [(String, Double)] = []
        let se = currentSeason
        if s.sheep.count >= 5 {
            deck.append(("plague", se == .spring || se == .autumn ? 3 : 1.2))
            deck.append(("blizzard", se == .winter ? 4 : (se == .autumn ? 1.2 : 0)))
            deck.append(("fire", se == .summer || se == .autumn ? 3 : 0.6))
        }
        deck.append(("illness", 1 + Double(max(0, age - 22)) / 8))
        if levelIndex >= 2 { deck.append(("crisis", 1.8)) }
        if age >= 35 && age <= 56 && !s.catDone.contains("parent") { deck.append(("parent", 3)) }
        deck = deck.filter { $0.1 > 0 && $0.0 != s.lastCat }
        let total = deck.reduce(0) { $0 + $1.1 }
        guard total > 0 else { return "illness" }
        var r = Double.random(in: 0..<total)
        for d in deck {
            if r < d.1 { return d.0 }
            r -= d.1
        }
        return deck.last?.0 ?? "illness"
    }

    func omenText(_ kind: String) -> String {
        switch kind {
        case "plague": return lz("⚠️ 邻县的羊一群一群地倒下……兽医站的电话一直打不通")
        case "blizzard": return lz("⚠️ 天边压过来一大片铅灰色的云，风越来越冷")
        case "fire": return lz("⚠️ 远处的山头冒起了黑烟，风正往这边吹")
        default: return lz("⚠️ 收音机里说，城里的大公司一家接一家地倒闭了")
        }
    }

    func beginCat(_ kind: String) {
        s.nextCatAt = lifeNow + Double.random(in: Catas.gapMin...Catas.gapMax)
        s.lastCat = kind
        if Catas.weather.contains(kind) {
            s.catPending = kind
            s.catAt = lifeNow + Catas.omenLead
            startFX("omen", Catas.omenLead + 3)
            say(omenText(kind), Catas.omenLead)
            onNotify?(lz("⚠️ 草原上好像要出大事了"), omenText(kind))
            onPeek?()
            sfx("Basso", 0.3)
        } else {
            strikeCat(kind)
        }
        save()
    }

    func strikeCat(_ kind: String) {
        s.catKind = kind
        s.catW0 = wealth
        s.catSheep0 = s.sheep.count
        switch kind {
        case "plague":
            s.priceIndex = max(Market.minIndex, s.priceIndex * 0.8)
            priceFlashUntil = Date().addingTimeInterval(20)
        case "blizzard":
            s.blizzardUntil = lifeNow + max(600, Finance.yearLength - s.yearElapsed)
        case "crisis":
            s.priceIndex = max(Market.minIndex, s.priceIndex * 0.6)
            s.priceNext = max(Market.minIndex, s.priceNext * 0.75)
            s.sharePrice = max(40, s.sharePrice * 0.5)
            s.shareHistory.append(s.sharePrice)
            econCrisisHit()
            for i in s.loans.indices where s.loans[i].kind == 0 {
                s.loans[i].due = min(s.loans[i].due, s.year + 1)
            }
            priceFlashUntil = Date().addingTimeInterval(30)
        case "fire":
            econFireHit()
        case "parent":
            s.catDone.append("parent")
        default:
            break
        }
        startFX(kind == "parent" ? "grief" : kind, 50)
        onPeek?()
        sfx("Sosumi", 0.45)
        onNotify?("⚡ " + (Catas.names[kind] ?? kind), lz("人生大劫来了，打开牧场看看怎么办"))
        diary(lz("⚡ 大劫来了：") + (Catas.names[kind] ?? kind))
        choiceQueue.insert((Date(), catCard(kind)), at: 0)
        save()
    }

    // MARK: 大劫当场的抉择
    func catCard(_ kind: String) -> Choice {
        let n = s.sheep.count
        let k = lvK
        let lp = priceLevel
        let title = lz("⚡ 人生大劫 · ") + (Catas.names[kind] ?? kind)
        switch kind {
        case "plague":
            let vac = vaccineValid
            let cull = vac ? 0.05 : 0.2
            let base = vac ? 0.12 : 0.45
            let cost = round10(Int(12 * Double(n) * lp))
            var o = [opt(lzk("🔪 扑杀病羊，隔离羊群"), lz("马上失去约 {0}% 的羊，瘟疫到此为止", cpct(cull)), lz("🔪 你含着泪处理了病羊"), "") { [weak self] in
                guard let self = self else { return }
                let lost = self.catLose(cull, "🦠")
                self.finishCat(kind, lz("🦠 大瘟疫：你扑杀了 {0} 只病羊，把剩下的羊隔开，瘟疫没再扩散", lost))
            }]
            if s.coins >= cost {
                o.append(opt(lzk("💊 花钱全力救治"), lz("-{0}💰 · 十分钟后见分晓", fmt(cost)), lz("💊 兽医连夜赶来，一只一只地打针"), "") { [weak self] in
                    self?.payOut(cost, lz("💊 救治"))
                    self?.later("cat_plague", 600, 0, vac ? 1 : 0)
                })
            }
            o.append(opt(lzk("🙏 听天由命"), lz("可能失去约 {0}% 的羊", cpct(base)), lz("🙏 你守在羊圈门口，一夜没合眼"), "") { [weak self] in
                self?.later("cat_plague", 600, 1, vac ? 1 : 0)
            })
            return Choice(icon: "🦠", title: title,
                          body: lz("邻县的瘟疫还是传过来了：羊群里已经有羊在咳嗽、发烧，一只接一只站不起来。")
                              + (vac ? lz("好在你打过疫苗，大部分羊扛得住。") : lz("没打过疫苗的羊群，可能要倒下快一半。"))
                              + lz("\n全草原的羊价跌了 20%。你现在有 {0} 只羊、{1}💰。", n, fmt(s.coins)),
                          options: o)
        case "blizzard":
            let barn = s.perks.contains("barn")
            let base = barn ? 0.15 : 0.55
            let cost = round10(Int(10 * Double(n) * lp))
            var o = [opt(lzk("🏠 把羊赶进屋，人和羊挤着过"), lz("失去约 {0}% 的羊 · ❤️ -8", cpct(base * 0.5)), lz("🏠 屋里挤满了羊，你三天没合眼"), "") { [weak self] in
                guard let self = self else { return }
                let lost = self.catLose(base * 0.5, "🌨️")
                self.adjHappy(-8)
                self.finishCat(kind, lz("🌨️ 百年白灾：你把羊赶进屋里挤了三天三夜，冻死了 {0} 只", lost))
            }]
            if s.coins >= cost {
                o.append(opt(lzk("🚚 连夜转场去南边"), lz("-{0}💰 · 赌一把", fmt(cost)), lz("🚚 车队顶着风雪出发了"), "") { [weak self] in
                    self?.payOut(cost, lz("🚚 转场"))
                    self?.later("cat_blizzard", 600, 0, barn ? 1 : 0)
                })
            }
            o.append(opt(lzk("🙏 守着羊圈等天亮"), lz("可能失去约 {0}% 的羊", cpct(base)), lz("🙏 你守在羊圈门口，听了一夜的风"), "") { [weak self] in
                guard let self = self else { return }
                let lost = self.catLose(base * Double.random(in: 0.8...1.2), "🌨️")
                self.finishCat(kind, lz("🌨️ 百年白灾：风雪停下来的时候，羊圈里冻死了 {0} 只羊", lost))
            })
            return Choice(icon: "🌨️", title: title,
                          body: lz("一场百年不遇的白灾：暴风雪三天三夜没停，雪埋到了羊圈顶。")
                              + (barn ? lz("加固过的羊圈挡住了大半风雪。") : lz("羊圈在风里吱呀作响，随时会塌。"))
                              + lz("\n你有 {0} 只羊，这个冬天剩下的日子草料还要多吃一倍。", n),
                          options: o)
        case "fire":
            if s.perks.contains("firebreak") {
                return Choice(icon: "🔥", title: title,
                              body: lz("草原大火烧过来了，火线有好几里长，烟把天都遮黑了。火烧到你修的防火带前，停住了。\n可隔壁几家没修防火带，火正往他们那边扑。"),
                              options: [
                                opt(lzk("🧯 去帮邻居救火"), "⭐ +8 · ❤️ -3", lz("🧯 你们拎着水桶在火线边站了一夜"), "") { [weak self] in
                                    guard let self = self else { return }
                                    let lost = self.catLose(0.03, "🔥")
                                    self.adjRep(8)
                                    self.adjHappy(-3)
                                    self.finishCat(kind, lz("🔥 草原大火：防火带挡住了火，你还帮邻居扑灭了火（失去 {0} 只羊）", lost))
                                },
                                opt(lzk("🏠 守着自家牧场"), lz("看好自己的羊"), lz("🏠 你守在防火带后面，看着火光烧了一夜"), "") { [weak self] in
                                    guard let self = self else { return }
                                    let lost = self.catLose(0.03, "🔥")
                                    self.finishCat(kind, lz("🔥 草原大火：防火带挡住了火，只跑丢了 {0} 只羊", lost))
                                },
                              ])
            }
            let hasBiz = ownedBizCount > 0
            let med = round10(Int(80 * Double(k) * lp))
            return Choice(icon: "🔥", title: title,
                          body: lz("草原大火烧过来了，火线有好几里长，风正往你这边吹。")
                              + (hasBiz ? lz("火要是烧到产业，几年的心血就没了。") : lz("火会烧掉草料，羊也跑不过火。"))
                              + lz("\n你有 {0} 只羊、{1} 个产业。", n, ownedBizCount),
                          options: [
                            opt(lzk("🧯 冲上去救火"), lz("损失少一半 · 你可能受伤"), lz("🧯 你冲进了浓烟里"), "") { [weak self] in
                                guard let self = self else { return }
                                let lost = self.catLose(0.08, "🔥")
                                let hit = self.damageBiz(hasBiz && Bool.random() ? 1 : 0)
                                var sum = lz("🔥 草原大火：你冲上去救火，失去 {0} 只羊", lost) + (hit.isEmpty ? "" : lz("，{0}掉了一级", hit.joined(separator: lz("、"))))
                                if Double.random(in: 0...1) < 0.6 {
                                    self.payOut(med, lz("🏥 医药费"))
                                    self.goAway("hospital", 600)
                                    self.adjHappy(-6)
                                    sum += lz("；你被烧伤，住进了医院")
                                }
                                self.finishCat(kind, sum)
                            },
                            opt(lzk("🐑 先救羊，别的顾不上"), hasBiz ? lz("羊没事 · 产业要遭殃") : lz("羊没事 · 草料保不住"), lz("🐑 你把羊群赶过了河"), "") { [weak self] in
                                guard let self = self else { return }
                                let lost = self.catLose(0.03, "🔥")
                                let hit = self.damageBiz(2)
                                if hit.isEmpty { self.s.hay = 0 }
                                self.finishCat(kind, lz("🔥 草原大火：羊群过了河（失去 {0} 只），", lost)
                                    + (hit.isEmpty ? lz("草料全烧光了") : lz("{0}被烧掉了一级", hit.joined(separator: lz("、")))))
                            },
                            opt(lzk("🏃 带着家人先跑"), lz("人最重要"), lz("🏃 你抱起孩子就往外跑"), "") { [weak self] in
                                guard let self = self else { return }
                                let lost = self.catLose(0.3, "🔥")
                                let hit = self.damageBiz(1)
                                self.adjHappy(2)
                                self.finishCat(kind, lz("🔥 草原大火：一家人都平安，羊群烧死了 {0} 只", lost) + (hit.isEmpty ? "" : lz("，{0}掉了一级", hit.joined(separator: lz("、")))))
                            },
                          ])
        case "illness":
            let bill = round10(max(Int(150 * Double(k) * lp), wealth / 8))
            let had = s.coins
            var o = [opt(lzk("💰 用积蓄治"), lz("-{0}💰 · 住院 10 分钟", fmt(bill)), lz("💰 你签了手术单"), "") { [weak self] in
                guard let self = self else { return }
                self.payOut(bill, lz("🏥 医药费"))
                self.goAway("hospital", 600)
                self.adjHappy(-5)
                self.finishCat(kind, lz("🏥 一场大病：手术很顺利，花了 {0}💰", fmt(bill)) + (had < bill ? lz("（积蓄不够，年终还要补上）") : ""))
            }]
            if bankAvailable >= bill || sharkAvailable >= bill {
                let bank = bankAvailable >= bill
                o.append(opt(bank ? lz("🏦 找信用社借钱治") : lz("💀 找老马借钱治"), bank ? lz("年息 {0}%", Market.pct(bankRate)) : lz("年息 30%"),
                             lz("💸 钱借到了，你签了手术单"), "") { [weak self] in
                    guard let self = self else { return }
                    _ = self.borrow(bank ? 0 : 1, bill, quiet: true)
                    self.payOut(bill, lz("🏥 医药费"))
                    self.goAway("hospital", 600)
                    self.adjHappy(-5)
                    self.finishCat(kind, lz("🏥 一场大病：借了 {0}💰 做手术，人保住了，背上了一笔债", fmt(bill)))
                })
            }
            o.append(opt(lzk("🌿 保守治疗，回家养着"), lz("-{0}💰 · 有风险", fmt(bill / 5)), lz("🌿 你拿了药，回家躺着"), "") { [weak self] in
                self?.payOut(bill / 5, lz("🏥 医药费"))
                self?.later("cat_illness", 900, bill)
            })
            return Choice(icon: "🏥", title: title,
                          body: lz("你在羊圈里晕倒了。醒来时躺在县医院，医生说要马上手术，前后要 {0}💰，还得住院一阵子。\n", fmt(bill))
                              + lz("住院期间不能剪羊毛，产业照常运转。你手上现金 {0}💰。", fmt(had)),
                          options: o)
        case "parent":
            let fare = round10(Int(40 * Double(k) * lp))
            let send = round10(Int(120 * Double(k) * lp))
            return Choice(icon: "👴", title: title,
                          body: lz("老家打来电话：阿爸病重，医生说可能就这几个月了。\n他在电话里说：「别担心我，羊要紧。」"),
                          options: [
                            opt(lzk("🏠 放下一切，回家陪他"), lz("-{0}💰 · 回老家 20 分钟，不能剪毛", fmt(fare)), lz("🏠 你连夜坐上了回老家的车"), "") { [weak self] in
                                guard let self = self else { return }
                                self.payOut(fare, lz("🚌 路费"))
                                self.goAway("home", 1200)
                                self.later("cat_parent", 1200, 0)
                            },
                            opt(lzk("💼 寄钱回去，自己留下"), lz("-{0}💰 · 继续赚钱", fmt(send)), lz("💼 你把钱寄了回去，在电话里说忙完就回"), "") { [weak self] in
                                self?.payOut(send, lz("💌 寄回老家"))
                                self?.later("cat_parent", 900, 1)
                            },
                            opt(lzk("📞 每天打电话，忙完这阵就回"), lz("不花钱"), lz("📞 你每天晚上都给阿爸打电话"), "") { [weak self] in
                                self?.later("cat_parent", 900, 2)
                            },
                          ])
        default:
            let canBuy = s.coins >= Biz.all[0].price
            var o = [opt(lzk("😱 恐慌抛售，换成现金"), lz("卖掉全部大羊和股票"), lz("😱 你在最低点卖光了大羊和股票"), "") { [weak self] in
                guard let self = self else { return }
                self.tradeQuiet = true
                if !self.adults.isEmpty { self.sellAll() }
                self.tradeQuiet = false
                self.dumpShares()
                self.later("cat_crisis", 1800, 0)
            },
                     opt(lzk("🧘 咬牙扛着，什么也不卖"), lz("等危机过去"), lz("🧘 你把账本合上，什么也没卖"), "") { [weak self] in
                self?.later("cat_crisis", 1800, 1)
            }]
            if canBuy {
                o.append(opt(lzk("🛒 有现金就抄底"), lz("20 分钟内产业六折"), lz("🛒 你揣着现金去找那些急着脱手的老板"), "") { [weak self] in
                    guard let self = self else { return }
                    self.s.saleUntil = self.lifeNow + 1200
                    self.later("cat_crisis", 1800, 2)
                    self.onOpenBiz?()
                })
            }
            return Choice(icon: "💸", title: title,
                          body: lz("城里爆发了金融危机：工厂倒闭，收购商不来了，羊价一夜跌了四成，牧业股份腰斩。")
                              + (bankDebt > 0 ? lz("信用社也开始抽贷：你的贷款明年就要全部还清。") : "")
                              + lz("\n你手上现金 {0}💰。危机大约 30 分钟后才会过去。", fmt(s.coins)),
                          options: o)
        }
    }

    // MARK: 延迟揭晓
    func resolveCat(_ p: Pending) {
        let r = Double.random(in: 0...1)
        switch p.kind {
        case "cat_plague":
            let vac = p.b == 1
            if p.a == 0 {
                let good = r < 0.7
                let lost = catLose(good ? (vac ? 0.03 : 0.08) : (vac ? 0.1 : 0.3), "🦠")
                reveal(good ? lz("兽医忙了一整夜，大部分羊救回来了，只倒下 {0} 只", lost) : lz("药不够，兽医也累倒了，还是死了 {0} 只羊", lost),
                       good ? lz("能用钱解决的，都不是最大的问题。") : lz("有些损失，花钱也挡不住。"), good: good)
                finishCat("plague", good ? lz("🦠 大瘟疫：花钱救治，救回了大部分羊（失去 {0} 只）", lost) : lz("🦠 大瘟疫：救治没能挡住，失去 {0} 只羊", lost))
            } else {
                let lost = catLose((vac ? 0.12 : 0.45) * Double.random(in: 0.7...1.2), "🦠")
                reveal(lz("瘟疫在羊群里烧了整整一个星期，倒下了 {0} 只羊", lost), vac ? lz("疫苗挡住了大半，剩下的只能认。") : lz("侥幸是最贵的策略。"), good: vac)
                finishCat("plague", lz("🦠 大瘟疫：听天由命，失去 {0} 只羊", lost))
            }
        case "cat_blizzard":
            let barn = p.b == 1
            if r < 0.7 {
                let lost = catLose(barn ? 0.03 : 0.05, "🌨️")
                reveal(lz("转场的车队顶着风雪走了一夜，到南边时羊群只少了 {0} 只", lost), lz("敢动起来的人，才有活路。"), good: true)
                finishCat("blizzard", lz("🌨️ 百年白灾：连夜转场去了南边，只失去 {0} 只羊", lost))
            } else {
                let lost = catLose(barn ? 0.2 : 0.35, "🌨️")
                reveal(lz("转场的车半路陷进了雪窝，冻死了 {0} 只羊", lost), lz("赌赢了是勇气，赌输了也得认。"), good: false)
                finishCat("blizzard", lz("🌨️ 百年白灾：转场路上车陷进雪窝，失去 {0} 只羊", lost))
            }
        case "cat_illness":
            if r < 0.5 {
                if !s.perks.contains("frail") { s.perks.append("frail") }
                payOut(p.a / 2, lz("🏥 医药费"))
                goAway("hospital", 1500)
                adjHappy(-15)
                reveal(lz("病情反复，你又住进了医院，还落下了病根（剪毛收入 −15%）"), lz("小病拖成大病，最贵。"), good: false)
                finishCat("illness", lz("🏥 一场大病：保守治疗没扛住，二进医院，落下了病根"))
            } else {
                reveal(lz("你在家躺了一阵，慢慢缓过来了"), lz("这次运气好，下次别拖。"), good: true)
                finishCat("illness", lz("🏥 一场大病：保守治疗，慢慢缓过来了"))
            }
        case "cat_parent":
            startFX("grief", 40)
            switch p.a {
            case 0:
                if !s.perks.contains("peace") { s.perks.append("peace") }
                adjHappy(5)
                reveal(lz("阿爸走的那天，你握着他的手。他最后问：「羊群还好吗？」"), lz("🌟 子欲养而亲不待——还好，这一次你回来了。"), good: true)
            case 1:
                if !s.perks.contains("regret") { s.perks.append("regret") }
                adjHappy(-15)
                reveal(lz("阿爸走的时候，你还在集市上。寄回去的钱，他一分也没舍得花"), lz("🌟 钱可以再赚，有些人等不了。"), good: false)
            default:
                if !s.perks.contains("regret") { s.perks.append("regret") }
                adjHappy(-20)
                reveal(lz("你忙完那阵，阿爸已经走了。邻居说，他最后几天一直坐在门口，望着你回来的那条路"), lz("🌟 「等我忙完」，是世上最远的距离。"), good: false)
            }
            finishCat("parent", [lz("👴 阿爸病重：你回家陪他走完了最后一程"), lz("👴 阿爸病重：你留下赚钱，没能见上最后一面"),
                                 lz("👴 阿爸病重：你一直说忙完就回，没能赶上")][min(2, max(0, p.a))])
        case "cat_crisis":
            econCrisisOver()
            s.priceIndex = min(Market.maxIndex, s.priceIndex * 1.4)
            s.priceNext = min(Market.maxIndex, s.priceNext * 1.3)
            s.priceTrend = 1
            s.trendLeft = 4
            s.sharePrice *= 1.6
            s.shareHistory.append(s.sharePrice)
            priceFlashUntil = Date().addingTimeInterval(20)
            switch p.a {
            case 0:
                reveal(lz("危机过去了，羊价和股价都涨回来不少。你在最低点卖掉的，现在要花更多钱才买得回来"), lz("恐慌是最贵的情绪。"), good: false)
                finishCat("crisis", lz("💸 金融危机：你在最低点恐慌抛售，危机过去后才发现卖早了"))
            case 2:
                reveal(lz("危机过去了，你在最低点买下的产业，现在值钱多了"), lz("别人恐惧时贪婪——前提是你手里还有子弹。"), good: true)
                finishCat("crisis", lz("💸 金融危机：你揣着现金抄了底"))
            default:
                let debt = totalDebt > 0
                reveal(debt ? lz("危机过去了，你背着贷款熬了过来，每一笔账单都像在走钢丝") : lz("危机过去了，羊价一点点涨回来。你什么也没卖，熬过来了"),
                       debt ? lz("熬得过去的人，靠的是没借太多钱。") : lz("坐得住，也是一种本事。"), good: true)
                finishCat("crisis", lz("💸 金融危机：你咬牙扛了过去"))
            }
        default:
            break
        }
    }

    // MARK: 劫后余生
    func finishCat(_ kind: String, _ summary: String) {
        let loss = max(0, s.catW0 - wealth)
        let lostSheep = max(0, s.catSheep0 - s.sheep.count)
        let a = age, nm = Catas.names[kind] ?? kind
        s.catLog.append(lzMulti { lz("{0}岁 · ", a) + lzv(nm) + (loss > 0 ? lz(" · 损失 {0}💰", fmt(loss)) : lz(" · 扛住了")) })
        if s.catLog.count > 20 { s.catLog.removeFirst(s.catLog.count - 20) }
        logDisaster("⚡ " + summary)
        diary(lz("⚡ 大劫 · ") + summary)
        s.catKind = ""
        if kind != "parent" {
            queueChoice(aftermathCard(kind, loss: loss, lostSheep: lostSheep, summary: summary), after: 6.5)
        }
        save()
    }

    func protectOption(_ kind: String) -> (String, String, () -> Void) {
        switch kind {
        case "plague":
            return (lz("全群打上了疫苗，管 3 年"), lz("免费打疫苗 · 管 3 年"), { [weak self] in
                guard let self = self else { return }
                self.s.vaccineUntil = self.s.year + Risk.vaccineYears
            })
        case "blizzard":
            if !s.perks.contains("barn") {
                return (lz("旗里的救灾队帮你加固了羊圈"), lz("免费加固羊圈 · 永久"), { [weak self] in self?.s.perks.append("barn") })
            }
            return (lz("救灾队送来了 60 份草料"), lz("+60 份草料"), { [weak self] in self?.s.hay += 60 })
        case "fire":
            if !s.perks.contains("firebreak") {
                return (lz("乡亲们一起帮你挖好了防火带"), lz("免费防火带 · 永久"), { [weak self] in self?.s.perks.append("firebreak") })
            }
            return (lz("你又把防火带加宽了一圈"), "⭐ +4", { [weak self] in self?.adjRep(4) })
        case "illness":
            if !s.perks.contains("checkup") {
                return (lz("你在医院办了体检卡，以后每年体检"), lz("每年体检 · 生病少一半"), { [weak self] in self?.s.perks.append("checkup") })
            }
            return (lz("医生给你配了一年的药，你也戒了酒"), "❤️ +6", { [weak self] in self?.adjHappy(6) })
        default:
            if !s.insSheep {
                return (lz("你把羊群和产业都上了保险"), lz("开始投保（保费照付）"), { [weak self] in
                    guard let self = self else { return }
                    self.s.insSheep = true
                    self.s.insSheepSince = self.lifeNow
                    if self.bizInsuredValue > 0 && !self.s.insBiz {
                        self.s.insBiz = true
                        self.s.insBizSince = self.lifeNow
                    }
                })
            }
            return (lz("你在账本上划了一道红线：现金永远留够一年开销"), "❤️ +4", { [weak self] in self?.adjHappy(4) })
        }
    }

    func aftermathCard(_ kind: String, loss: Int, lostSheep: Int, summary: String) -> Choice {
        let w0 = s.catW0
        let held = loss <= max(20, w0 / 20)
        let ls = Catas.lessons[kind] ?? ["", "", ""]
        var body = summary + "\n"
        if held {
            body += lz("这一次你扛住了：净资产 {0} → {1}。平时做的准备，在今天救了你。", fmt(w0), fmt(wealth))
        } else {
            body += lz("这一场下来，净资产 {0} → {1}，少了 {2}💰", fmt(w0), fmt(wealth), fmt(loss)) + (lostSheep > 0 ? lz("，羊群少了 {0} 只", lostSheep) : "") + lz("。")
        }
        body += lz("\n劫后余生，你想怎么走下去？")
        let pr = protectOption(kind)
        return Choice(icon: held ? "🛡" : "🌅", title: held ? lz("你扛住了") : lz("劫后余生"), body: body, options: [
            opt(lzk("🔨 收拾残局，从头再来"), "⭐ +3 · ❤️ +3", lz("🔨 你卷起袖子，从第一只羊开始收拾"), ls[0]) { [weak self] in
                self?.adjRep(3)
                self?.adjHappy(3)
            },
            opt(lzk("🛡 吃一堑，长一智"), pr.1, "🛡 " + pr.0, held ? Catas.held : ls[1], pr.2),
            opt(lzk("❤️ 先陪家人缓一缓"), lz("❤️ +12 · 疲劳清零"), lz("❤️ 一家人围着炉子坐了一晚上，谁也没多说，但都在"), ls[2]) { [weak self] in
                self?.adjHappy(12)
                self?.s.workLoad = 0
            },
        ])
    }

    // MARK: 测试 & 规则
    func forceCatastrophe() {
        guard s.catKind.isEmpty, s.catPending.isEmpty else { say(lz("已经有一场大劫正在发生了")); return }
        if !s.riskIntro { s.riskIntro = true }
        beginCat(pickCat())
    }

    var catRulesText: String {
        [
            lz("人生大劫：大约每 3–4.5 小时（游戏里 3–4 年）来一场，第一场在新玩法开放后大约 20 分钟。下一场大约 {0} 分钟后。", catMinutesLeft),
            lz("• 天灾类：🦠 草原大瘟疫 · 🌨️ 百年白灾 · 🔥 草原大火 · 💸 金融危机。先有 90 秒不祥之兆（天暗下来），然后画面跟着变：雪暴、火线、病气、红色的跌价"),
            lz("• 人生类：🏥 一场大病（年纪越大越容易来）· 👴 阿爸病重（35–56 岁，一生一次）。毫无征兆"),
            lz("• 每一场都要你当场选：扑杀还是救治，转场还是硬扛，冲上去救火还是带家人先跑，回家陪阿爸还是留下赚钱……很多结果要过一阵才揭晓"),
            lz("• 平时的准备会救命：💉 疫苗、🧱 加固羊圈、🔥 防火带、🛡 保险、🛟 应急金、少借钱"),
            lz("• 住院、回老家期间不能剪毛，产业照常运转；落下病根剪毛收入 −15%；没见上阿爸最后一面，心里的遗憾会一直跟着你"),
            lz("• 劫后余生：选一条路走下去（从头再来 / 吃一堑长一智 / 陪家人），得到一句 🌟 金色感悟。退休时会回顾你扛过的每一场大劫"),
            lz("• 小天灾也更常见了：太平越久，下一场越可能来"),
            lz("现在：已经经历了 {0} 场大劫", s.catLog.count) + (s.catLog.isEmpty ? "" : lz("（") + s.catLog.suffix(3).map(lzShow).joined(separator: lz("；")) + lz("）")),
        ].joined(separator: "\n")
    }
}

// MARK: - 牧场画面：灾难来了，草原跟着变
extension PastureView {
    func fxEdgeGlow(_ c: NSColor, _ d: CGFloat) {
        let b = bounds
        let g = NSGradient(colors: [c, c.withAlphaComponent(0)])
        g?.draw(in: NSRect(x: b.minX, y: b.maxY - d, width: b.width, height: d), angle: -90)
        g?.draw(in: NSRect(x: b.minX, y: b.minY, width: b.width, height: d), angle: 90)
        g?.draw(in: NSRect(x: b.minX, y: b.minY, width: d, height: b.height), angle: 0)
        g?.draw(in: NSRect(x: b.maxX - d, y: b.minY, width: d, height: b.height), angle: 180)
    }

    func fxTint(_ c: NSColor) {
        c.setFill()
        bounds.fill(using: .sourceOver)
    }

    func drawDisasterFX(_ g: Game, t: CGFloat, W: CGFloat, H: CGFloat, hy: CGFloat) {
        let now = Date()
        var kind = ""
        var k: CGFloat = 0
        if now < g.fxUntil {
            kind = g.fxKind
            let age = now.timeIntervalSince(g.fxStart), left = g.fxUntil.timeIntervalSince(now)
            k = CGFloat(max(0, min(1, min(age / 1.5, left / 5))))
        } else if g.droughtActive {
            kind = "drought"
            k = 0.5
        } else if g.blizzardActive && g.currentSeason == .winter {
            kind = "blizzard"
            k = 0.3
        }
        let side = min(W, H)
        if k > 0.01 {
            switch kind {
            case "omen":
                fxTint(rgb(0.12, 0.12, 0.18, 0.32 * k))
                let flash = max(0, sin(t * 1.3) - 0.96) * 25
                if flash > 0 { fxTint(NSColor(white: 1, alpha: 0.28 * flash * k)) }
                fxEdgeGlow(NSColor(white: 0, alpha: 0.45 * k), side * 0.3)
            case "blizzard":
                fxSnow(k, t, W, H)
                fxEdgeGlow(rgb(0.92, 0.96, 1, 0.7 * k), side * 0.28)
            case "fire":
                fxFire(k, t, W, H, hy)
                fxEdgeGlow(rgb(1, 0.3, 0.05, 0.4 * k), side * 0.22)
            case "plague":
                fxTint(rgb(0.45, 0.62, 0.25, 0.2 * k))
                for j in 0..<10 {
                    let fj = CGFloat(j)
                    let x = (fj * 131 + t * (6 + fj)).truncatingRemainder(dividingBy: W + 160) - 80
                    let y = hy * (0.15 + 0.7 * abs(sin(fj * 2.3))) + 8 * sin(t * 0.7 + fj)
                    let w = 90 + 50 * abs(sin(fj)), h = w * 0.35
                    rgb(0.55, 0.72, 0.3, 0.17 * k).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x - w / 2, y: y - h / 2, width: w, height: h)).fill()
                }
                fxEdgeGlow(rgb(0.3, 0.4, 0.12, 0.5 * k), side * 0.26)
            case "drought":
                fxDrought(k, t, W, H, hy)
            case "illness":
                let beat = pow(max(0, sin(t * 2.6)), 6)
                fxTint(NSColor(white: 0.45, alpha: 0.28 * k))
                fxEdgeGlow(rgb(0.55, 0.04, 0.04, (0.35 + 0.4 * beat) * k), side * 0.36)
            case "crisis":
                fxTint(rgb(0.6, 0.1, 0.1, 0.13 * k))
                for j in 0..<Int(18 * k) {
                    let fj = CGFloat(j)
                    let y = H + 10 - (t * (40 + 20 * abs(sin(fj))) + fj * 53).truncatingRemainder(dividingBy: H + 30)
                    let x = W * (0.03 + 0.94 * abs(sin(fj * 7.7)))
                    drawText(j % 3 == 0 ? "📉" : "▼", center: NSPoint(x: x, y: y), size: 11 + 5 * abs(sin(fj * 1.3)),
                             color: rgb(1, 0.3, 0.3), alpha: 0.75 * k)
                }
                fxEdgeGlow(rgb(0.7, 0.05, 0.05, 0.35 * k), side * 0.24)
            case "grief":
                fxTint(rgb(0.28, 0.3, 0.38, 0.4 * k))
                for j in 0..<Int(30 * k) {
                    let fj = CGFloat(j)
                    let y = H + 6 - (t * (8 + 6 * abs(sin(fj))) + fj * 41).truncatingRemainder(dividingBy: H + 12)
                    let x = W * abs(sin(fj * 3.7)) + 10 * sin(t * 0.5 + fj)
                    NSColor(white: 1, alpha: 0.5 * k).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)).fill()
                }
            default:
                break
            }
        }
        if g.isAway {
            pill((g.s.awayWhy == "home" ? lz("🕯 回老家陪阿爸 · ") : lz("🏥 住院中 · ")) + lz("还剩 {0} 分钟 · 不能剪毛", g.awayMinutes), fontSize: 10.5,
                 anchor: NSPoint(x: W / 2, y: hy * 0.62), centered: true, tint: rgb(0.35, 0.3, 0.45, 0.9), textColor: .white)
        }
    }

    func fxSnow(_ k: CGFloat, _ t: CGFloat, _ W: CGFloat, _ H: CGFloat) {
        fxTint(rgb(0.82, 0.88, 1, 0.38 * k))
        NSColor(white: 1, alpha: 0.9).setFill()
        for i in 0..<Int(220 * k) {
            let fi = CGFloat(i)
            let sp = 140 + 120 * abs(sin(fi * 7.13))
            let y = H + 20 - (t * sp + fi * 37).truncatingRemainder(dividingBy: H + 40)
            let x = (fi * 53.7 + t * sp * 0.9).truncatingRemainder(dividingBy: W + 60) - 30
            let r = 0.9 + 1.8 * abs(sin(fi * 3.1))
            NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
        }
        let wind = NSBezierPath()
        for i in 0..<Int(14 * k) {
            let fi = CGFloat(i)
            let y = H * abs(sin(fi * 5.3))
            let x = (fi * 97 + t * 420).truncatingRemainder(dividingBy: W + 200) - 100
            wind.move(to: NSPoint(x: x, y: y))
            wind.curve(to: NSPoint(x: x + 90, y: y - 14), controlPoint1: NSPoint(x: x + 30, y: y + 4), controlPoint2: NSPoint(x: x + 60, y: y - 10))
        }
        wind.lineWidth = 1.2
        NSColor(white: 1, alpha: 0.45 * k).setStroke()
        wind.stroke()
    }

    func fxFire(_ k: CGFloat, _ t: CGFloat, _ W: CGFloat, _ H: CGFloat, _ hy: CGFloat) {
        fxTint(rgb(1, 0.35, 0.08, 0.14 * k))
        NSGradient(colors: [rgb(1, 0.45, 0.1, 0.65 * k), rgb(1, 0.45, 0.1, 0)])?
            .draw(in: NSRect(x: 0, y: hy - 30, width: W, height: min(H - hy + 30, 90)), angle: 90)
        var x: CGFloat = -10
        var i = 0
        while x < W + 10 {
            let fi = CGFloat(i)
            let fh = (14 + 12 * abs(sin(x * 0.13 + t * 6 + fi))) * k
            let base = hy - 4 + 3 * sin(x * 0.05)
            let tip = NSPoint(x: x + 3 * sin(t * 7 + fi), y: base + fh)
            let p = NSBezierPath()
            p.move(to: NSPoint(x: x - 7, y: base))
            p.curve(to: tip, controlPoint1: NSPoint(x: x - 6, y: base + fh * 0.5), controlPoint2: NSPoint(x: x - 2, y: base + fh * 0.8))
            p.curve(to: NSPoint(x: x + 7, y: base), controlPoint1: NSPoint(x: x + 2, y: base + fh * 0.8), controlPoint2: NSPoint(x: x + 6, y: base + fh * 0.5))
            p.close()
            (i % 2 == 0 ? rgb(1, 0.3, 0.05, 0.85 * k) : rgb(1, 0.55, 0.1, 0.85 * k)).setFill()
            p.fill()
            let q = NSBezierPath()
            q.move(to: NSPoint(x: x - 3, y: base))
            q.curve(to: NSPoint(x: tip.x, y: base + fh * 0.55), controlPoint1: NSPoint(x: x - 3, y: base + fh * 0.3),
                    controlPoint2: NSPoint(x: x - 1, y: base + fh * 0.45))
            q.curve(to: NSPoint(x: x + 3, y: base), controlPoint1: NSPoint(x: x + 1, y: base + fh * 0.45), controlPoint2: NSPoint(x: x + 3, y: base + fh * 0.3))
            q.close()
            rgb(1, 0.9, 0.35, 0.85 * k).setFill()
            q.fill()
            x += 12
            i += 1
        }
        for j in 0..<Int(26 * k) {
            let fj = CGFloat(j)
            let life = (t * 0.25 + fj * 0.137).truncatingRemainder(dividingBy: 1)
            let sx = (fj * 97.3).truncatingRemainder(dividingBy: max(1, W)) + life * 30
            let sy = hy + life * (H - hy + 30)
            let r = 8 + 22 * life
            NSColor(white: 0.22, alpha: 0.32 * k * (1 - life)).setFill()
            NSBezierPath(ovalIn: NSRect(x: sx - r, y: sy - r, width: 2 * r, height: 2 * r)).fill()
        }
        for j in 0..<Int(40 * k) {
            let fj = CGFloat(j)
            let life = (t * 0.5 + fj * 0.071).truncatingRemainder(dividingBy: 1)
            let ex = (fj * 61.7).truncatingRemainder(dividingBy: max(1, W)) + 12 * sin(t * 3 + fj)
            let ey = hy * 0.6 + life * (H * 0.6)
            rgb(1, 0.6, 0.15, 0.9 * k * (1 - life)).setFill()
            NSBezierPath(ovalIn: NSRect(x: ex - 1.3, y: ey - 1.3, width: 2.6, height: 2.6)).fill()
        }
    }

    func fxDrought(_ k: CGFloat, _ t: CGFloat, _ W: CGFloat, _ H: CGFloat, _ hy: CGFloat) {
        fxTint(rgb(1, 0.78, 0.35, 0.16 * k))
        let p = NSBezierPath()
        for j in 0..<14 {
            let fj = CGFloat(j)
            var x = W * (0.05 + 0.9 * abs(sin(fj * 12.9898)))
            var y = hy * (0.1 + 0.6 * abs(sin(fj * 78.233)))
            p.move(to: NSPoint(x: x, y: y))
            for s in 0..<5 {
                x += 8 + 6 * sin(fj + CGFloat(s) * 2.1)
                y += 5 * sin(fj * 3 + CGFloat(s) * 1.7)
                p.line(to: NSPoint(x: x, y: y))
            }
        }
        p.lineWidth = 1.2
        rgb(0.45, 0.3, 0.12, 0.55 * k).setStroke()
        p.stroke()
        let shimmer = NSBezierPath()
        for j in 0..<4 {
            let y0 = hy - 6 - CGFloat(j) * 9
            var x: CGFloat = 0
            shimmer.move(to: NSPoint(x: 0, y: y0))
            while x < W {
                x += 10
                shimmer.line(to: NSPoint(x: x, y: y0 + 2 * sin(x * 0.08 + t * 4 + CGFloat(j))))
            }
        }
        shimmer.lineWidth = 1
        NSColor(white: 1, alpha: 0.14 * k).setStroke()
        shimmer.stroke()
        fxEdgeGlow(rgb(1, 0.6, 0.2, 0.3 * k), min(W, H) * 0.22)
    }
}
