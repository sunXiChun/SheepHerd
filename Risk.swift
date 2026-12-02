// 放羊 · 第 6 轮：风险体系
// 四季天灾（羊瘟 · 旱灾 · 草原火灾 · 白灾）+ 预警（会误报）· 羊群 / 产业保险（有等待期）· 疫苗 · 加固羊圈 · 防火带 · 守夜人 · 牧羊犬
import Cocoa

enum Risk {
    static let names = ["plague": lz("🦠 羊瘟"), "drought": lz("☀️ 旱灾"), "fire": lz("🔥 草原火灾"), "blizzard": lz("🌨️ 白灾")]
    static let seasonKind = ["plague", "drought", "fire", "blizzard"]          // 春 夏 秋 冬
    static let chance: [Double] = [0.08, 0.12, 0.07, 0.12]                    // 每季真实发生的概率
    static let falseAlarm = 0.5                                                // 误报 = 真实概率 × 0.5
    static let noWarning = 0.15                                                // 15% 的灾害没有预警
    static let warnLead: Double = 480                                          // 预警后 8 分钟来
    static let cooldown: Double = 1800                                         // 两次灾害至少隔 30 分钟
    static let insWait: Double = 900                                           // 保险等待期 15 分钟
    static let sheepPremium = 0.5                                              // 每只羊每小时
    static let bizPremium = 0.008                                              // 产业投入 × 0.8%/时
    static let sheepPayout = 0.7
    static let bizPayout = 0.8
    static let watchWage = 10.0
    static let dogFood = 3.0
    static let dogGrace: Double = 90
    static let plagueLoss = 0.3
    static let blizzardLoss = 0.25
    static let barnLoss = 0.05
    static let droughtLength: Double = 1200
    static let vaccineYears = 3
}

extension Game {
    // MARK: 状态
    var vaccineValid: Bool { s.vaccineUntil > s.year }
    var droughtActive: Bool { s.droughtUntil > lifeNow }
    var blizzardActive: Bool { s.blizzardUntil > lifeNow }
    var growthRisk: Double { droughtBites ? 0.5 : 1 }
    var hayRiskMult: Double { blizzardActive ? 2 : 1 }
    var wolfGraceSecs: Double { Rule.wolfGrace + (s.perks.contains("dog") ? Risk.dogGrace : 0) }
    var premiumMult: Double { min(2, 1 + 0.2 * Double(s.claims)) * (s.focus == 1 ? 0.8 : 1) }
    var sheepPremiumPerHour: Double { s.insSheep ? Risk.sheepPremium * Double(s.sheep.count) * premiumMult : 0 }
    var bizInsuredValue: Int { Biz.all.reduce(0) { $0 + (s.bizSpent[$1.id] ?? 0) } }
    var bizPremiumPerHour: Double { s.insBiz ? Double(bizInsuredValue) * Risk.bizPremium * (s.focus == 1 ? 0.8 : 1) : 0 }
    var insurancePerHour: Double { sheepPremiumPerHour + bizPremiumPerHour }
    var guardPerHour: Double { (s.watchman ? Risk.watchWage : 0) + (s.perks.contains("dog") ? Risk.dogFood : 0) }
    var sheepInsActive: Bool { s.insSheep && lifeNow - s.insSheepSince >= Risk.insWait }
    var bizInsActive: Bool { s.insBiz && lifeNow - s.insBizSince >= Risk.insWait }
    var vaccineCost: Int { max(20, 4 * s.sheep.count) }
    var barnCost: Int { 80 * lvK }
    var firebreakCost: Int { 60 * lvK }
    var disasterMinutes: Int { Int(ceil(max(0, s.disasterAt - lifeNow) / 60)) }

    func insWaitLeft(_ since: Double) -> Int { Int(ceil(max(0, Risk.insWait - (lifeNow - since)) / 60)) }

    var riskBadge: String {
        var t = ""
        if s.disasterWarned { t += "⚠️" }
        if droughtActive { t += "☀️" }
        if blizzardActive { t += "🌨️" }
        return t
    }

    // MARK: 每帧
    func tickRisk(_ dt: Double) {
        if s.cardsIntro && !s.riskIntro && introReady(5) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.riskIntro = true
            s.riskKey = s.year * 4 + currentSeason.rawValue
            queueChoice(riskIntroCard(), after: 3)
            return
        }
        guard s.riskIntro else { return }
        s.premiumTotal += insurancePerHour * dt / 3600
        let key = s.year * 4 + currentSeason.rawValue
        if key != s.riskKey {
            s.riskKey = key
            rollDisaster()
        }
        if !s.disaster.isEmpty && lifeNow >= s.disasterAt && !wolfActive {
            strike()
        }
    }

    func rollDisaster() {
        guard s.disaster.isEmpty, age >= 20, lifeNow - s.lastDisaster >= Risk.cooldown else { return }
        let se = currentSeason.rawValue
        let kind = Risk.seasonKind[se]
        s.calmSeasons += 1
        // 太平越久，下一场越可能来
        let p = min(0.6, Risk.chance[se] * 1.6 * (1 + 0.35 * Double(max(0, s.calmSeasons - 1))))
        let r = Double.random(in: 0...1)
        if r < p {
            s.disaster = kind
            s.disasterReal = true
            s.calmSeasons = 0
            if Double.random(in: 0...1) < Risk.noWarning {
                s.disasterAt = lifeNow + Double.random(in: 120...600)
                s.disasterWarned = false
                s.disasterPrep = false
            } else {
                warn(kind)
            }
        } else if r < p * (1 + Risk.falseAlarm) {
            s.disaster = kind
            s.disasterReal = false
            warn(kind)
        }
    }

    func warn(_ kind: String) {
        s.disasterAt = lifeNow + Risk.warnLead
        s.disasterWarned = true
        s.disasterPrep = false
        let name = Risk.names[kind] ?? kind
        diary(lz("收到预警：{0}", name))
        onNotify?(lz("⚠️ 预警：{0}可能要来了", name), lz("大约 8 分钟后。打开牧场看看怎么准备"))
        sfx("Basso", 0.35)
        queueChoice(warnCard(kind), after: 0.5)
    }

    // MARK: 预警卡
    func warnCard(_ kind: String) -> Choice {
        let name = Risk.names[kind] ?? kind
        let lp = lz("预警不一定准：大约三分之一是虚惊一场。")
        let insNote = lz("（保险有 15 分钟等待期，现在买赶不上这一次）")
        var opts: [ChoiceOption] = []
        var body = ""
        let icon = String(name.prefix(2)).trimmingCharacters(in: .whitespaces)
        switch kind {
        case "plague":
            body = lz("兽医站发来预警：邻县的羊瘟可能 8 分钟后传到这里。没打疫苗的羊，大约会死掉三成，羊价也会跟着跌。\n") + lp
            if vaccineValid {
                body += lz("\n✓ 你的羊群疫苗还有效（到 {0} 岁）。", Finance.startAge + s.vaccineUntil)
            } else {
                let c = vaccineCost
                opts.append(opt(lzk("💉 全群打疫苗"), lz("-{0}💰 · 有效 {1} 年", fmt(c), Risk.vaccineYears), lz("💉 疫苗打完了，接下来就看老天"), "") { [weak self] in
                    self?.buyVaccine(quiet: true)
                    self?.s.disasterPrep = true
                })
            }
        case "drought":
            body = lz("气象站预警：大旱可能 8 分钟后开始，持续 20 分钟。旱灾期间草都枯了：羊只长一半、不长毛，还要吃草料。\n")
                + lz("你现在有 {0} 份草料，羊群 {1} 只，旱灾期间大约要 {2} 份。\n", Int(s.hay), s.sheep.count, Int(Double(s.sheep.count) * hayFactor * 2)) + lp
            let packs = max(1, Int(ceil((Double(s.sheep.count) * hayFactor * 2 - s.hay) / Rule.hayPackSize)))
            let c = packs * Rule.hayPackPrice
            if s.hay < Double(s.sheep.count) * hayFactor * 2 {
                opts.append(opt(lzk("🌾 囤 {0} 捆草料", packs), "-\(fmt(c))💰", lz("🌾 草料囤好了"), "") { [weak self] in
                    guard let self = self else { return }
                    for _ in 0..<packs where self.s.coins >= Rule.hayPackPrice { self.buyHay() }
                    self.s.disasterPrep = true
                })
            }
        case "fire":
            let owned = Biz.all.filter { bizLevel($0.id) > 0 }
            body = lz("草原上一连几周没下雨，防火站预警：可能 8 分钟后起火。")
                + (owned.isEmpty ? lz("火势会烧掉你的草料，还可能烧死几只羊。") : lz("火可能烧到你的产业，让它掉一级。")) + "\n" + lp
            if !s.perks.contains("firebreak") {
                let c = firebreakCost
                opts.append(opt(lzk("🔥 修防火带"), lz("-{0}💰 · 永久有效", fmt(c)), lz("🔥 防火带修好了"), "") { [weak self] in
                    self?.buyFirebreak(quiet: true)
                    self?.s.disasterPrep = true
                })
            } else {
                body += lz("\n✓ 你修过防火带。")
            }
            if !s.insBiz && !owned.isEmpty {
                opts.append(opt(lzk("🛡 买产业保险"), lz("每时 -{0} {1}", rateStr(Double(bizInsuredValue) * Risk.bizPremium), insNote),
                                lz("🛡 产业保险买好了，但这次赶不上"), lz("保险要在风平浪静时买。")) { [weak self] in
                    self?.toggleBizIns(quiet: true)
                })
            }
        default:
            body = lz("气象站发布白灾预警：一场暴风雪可能 8 分钟后到。羊圈不结实的话，大约冻死四分之一的羊；整个冬天草料也要多吃一倍。\n") + lp
            if !s.perks.contains("barn") {
                let c = barnCost
                opts.append(opt(lzk("🧱 加固羊圈"), lz("-{0}💰 · 永久有效", fmt(c)), lz("🧱 羊圈加固好了"), "") { [weak self] in
                    self?.buyBarn(quiet: true)
                    self?.s.disasterPrep = true
                })
            } else {
                body += lz("\n✓ 你的羊圈加固过了。")
            }
        }
        if !s.insSheep && kind != "drought" && kind != "fire" {
            opts.append(opt(lzk("🛡 买羊群保险"), lz("每时 -{0} {1}", rateStr(Risk.sheepPremium * Double(s.sheep.count)), insNote),
                            lz("🛡 羊群保险买好了，但这次赶不上"), lz("保险要在风平浪静时买。")) { [weak self] in
                self?.toggleSheepIns(quiet: true)
            })
        }
        opts.append(opt(lzk("🙈 不管它"), lz("赌它不来"), lz("🙈 你决定赌一把"), ""))
        if opts.count > 3 { opts.removeSubrange(2..<(opts.count - 1)) }
        return Choice(icon: icon, title: lzk("⚠️ 预警：{0}", name), body: body, options: opts)
    }

    // MARK: 灾害来了
    func strike() {
        let kind = s.disaster
        let real = s.disasterReal
        let prep = s.disasterPrep
        let warned = s.disasterWarned
        s.disaster = ""
        s.disasterWarned = false
        let name = Risk.names[kind] ?? kind
        guard real else {
            let tip = prep ? lz("有备无患，白花的钱也是安心钱。") : lz("这次赌对了，但预警不是每次都假。")
            logDisaster(lz("{0}预警解除，虚惊一场", name))
            reveal(lz("{0}的预警解除了，虚惊一场", name), tip, good: true)
            return
        }
        s.lastDisaster = lifeNow
        startFX(kind, 35)
        onPeek?()
        var text = ""
        var tip = ""
        var good = false
        switch kind {
        case "plague":
            if vaccineValid {
                text = lz("🦠 羊瘟来了，打过疫苗的羊群安然无恙")
                tip = lz("保险的价值，在事故发生前看不出来。")
                good = true
            } else {
                let before = s.insPaidOut
                let n = loseSheep(Int((Double(s.sheep.count) * Risk.plagueLoss).rounded(.up)), "🦠")
                let paid = s.insPaidOut - before
                text = lz("🦠 羊瘟来了，死了 {0} 只羊", n) + (paid > 0 ? lz("，保险赔了 {0}💰", fmt(paid)) : "")
                tip = paid > 0 ? lz("保险不能阻止灾难，但能让你站起来。") : lz("省下的小钱，赔进了大钱。")
            }
            s.priceIndex = max(Market.minIndex, s.priceIndex * 0.85)
            s.priceNext = max(Market.minIndex, s.priceNext * 0.9)
            text += lz("\n羊瘟让全草原的羊价跌了 15%")
        case "drought":
            s.droughtUntil = lifeNow + Risk.droughtLength
            let need = Double(s.sheep.count) * hayFactor * 2
            good = s.hay >= need || s.perks.contains("well")
            text = lz("☀️ 大旱开始了：接下来 20 分钟草都枯了，羊只长一半、不长毛，要吃草料")
                + (good ? lz("\n你囤的草料够用") : lz("\n草料不够，羊会挨饿"))
            tip = good ? lz("未雨绸缪，比亡羊补牢便宜。") : lz("等到用的时候，往往最贵。")
        case "fire":
            if s.perks.contains("firebreak") {
                text = lz("🔥 草原起火了，烧到防火带就停住了")
                tip = lz("防火带不起眼，却挡住了一场大火。")
                good = true
            } else if let d = Biz.all.filter({ bizLevel($0.id) > 0 }).randomElement() {
                let lv = bizLevel(d.id)
                let spent = s.bizSpent[d.id] ?? 0
                let lost = spent / max(1, lv)
                s.biz[d.id] = lv - 1
                s.bizSpent[d.id] = lv - 1 > 0 ? spent - lost : 0
                if lv - 1 == 0 { bizAcc[d.id] = 0 }
                s.totalLost += lost
                var paid = 0
                if bizInsActive {
                    paid = Int(Double(lost) * Risk.bizPayout)
                    payClaim(paid)
                }
                text = lz("🔥 草原火灾烧到了{0}{1}，", d.icon, d.name) + (lv - 1 > 0 ? lz("掉到 {0} 级", lv - 1) : lz("烧光了")) + lz("，损失 {0}💰", fmt(lost))
                    + (paid > 0 ? lz("\n产业保险赔了 {0}💰", fmt(paid)) : "")
                tip = paid > 0 ? lz("保险不能阻止灾难，但能让你站起来。") : lz("一把火，就能烧掉几年的积累。")
            } else {
                let hay = Int(s.hay)
                s.hay = 0
                let before = s.insPaidOut
                let n = loseSheep(max(1, s.sheep.count * 15 / 100), "🔥")
                let paid = s.insPaidOut - before
                text = lz("🔥 草原火灾烧光了 {0} 份草料，烧死 {1} 只羊", hay, n) + (paid > 0 ? lz("，保险赔了 {0}💰", fmt(paid)) : "")
                tip = lz("一把火，就能烧掉几年的积累。")
            }
        default:
            s.blizzardUntil = lifeNow + max(300, Finance.yearLength - s.yearElapsed)
            let barn = s.perks.contains("barn")
            let before = s.insPaidOut
            let n = loseSheep(Int((Double(s.sheep.count) * (barn ? Risk.barnLoss : Risk.blizzardLoss)).rounded()), "🌨️")
            let paid = s.insPaidOut - before
            text = lz("🌨️ 白灾来了：") + (n > 0 ? lz("冻死 {0} 只羊", n) : lz("羊群挤在羊圈里，一只都没冻着")) + (barn ? lz("（加固过的羊圈挡住了大半风雪）") : "")
                + (paid > 0 ? lz("，保险赔了 {0}💰", fmt(paid)) : "") + lz("\n这个冬天草料要多吃一倍")
            good = barn || n == 0
            tip = barn ? lz("未雨绸缪，比亡羊补牢便宜。") : (paid > 0 ? lz("保险不能阻止灾难，但能让你站起来。") : lz("天有不测风云，羊圈要早修。"))
        }
        if !warned { text = lz("（没有任何预警）") + text }
        logDisaster(text.components(separatedBy: "\n").first ?? text)
        priceFlashUntil = Date().addingTimeInterval(20)
        reveal(text, tip, good: good)
        save()
    }

    func logDisaster(_ t: @autoclosure () -> String) {
        let a = age
        s.disasterLog.append(lzMulti { lz("{0}岁 · ", a) + lzv(t()) })
        if s.disasterLog.count > 30 { s.disasterLog.removeFirst(s.disasterLog.count - 30) }
    }

    // MARK: 理赔
    /// 羊死了（狼、老鹰、天灾、卡牌）：保险过了等待期就赔 70%
    @discardableResult
    func claimSheep(_ value: Int) -> Int {
        guard value > 0, s.insSheep else { return 0 }
        guard sheepInsActive else {
            if !waitNoted {
                waitNoted = true
                say(lz("🛡 羊群保险还在等待期（{0} 分钟），这次不赔", insWaitLeft(s.insSheepSince)), 6)
            }
            return 0
        }
        let paid = max(1, Int(Double(value) * Risk.sheepPayout))
        payClaim(paid)
        s.claims += 1
        return paid
    }

    func payClaim(_ n: Int) {
        guard n > 0 else { return }
        s.coins += n
        s.insPaidOut += n
        recordIncome(n, Cat.claim)
        let (tx, ty) = coinTarget
        float("🛡 +\(fmt(n))", tx, ty - 46, rgb(0.5, 0.85, 1), 13)
    }

    // MARK: 防护操作
    func riskAction(_ a: String) {
        switch a {
        case "insSheep": toggleSheepIns()
        case "insBiz": toggleBizIns()
        case "watch": toggleWatchman()
        case "vaccine": buyVaccine()
        case "barn": buyBarn()
        case "firebreak": buyFirebreak()
        case "hay": buyHay()
        default: break
        }
        save()
    }

    func toggleSheepIns(quiet: Bool = false) {
        s.insSheep.toggle()
        waitNoted = false
        if s.insSheep {
            s.insSheepSince = lifeNow
            diary(lz("买了羊群保险"))
            if !quiet {
                let tip = lz("保险要在风平浪静时买。")
                let isNew = learn(tip)
                banner(lz("🛡 羊群保险生效倒计时 15 分钟\n每只羊每小时 {0}💰，羊死了赔市价的 70%\n💡 {1}", rateStr(Risk.sheepPremium * premiumMult), tip) + (isNew ? lz("（新感悟）") : ""), 5)
            }
        } else {
            diary(lz("退了羊群保险"))
            if !quiet { say(lz("🛡 羊群保险退掉了（已交的保费不退）"), 5) }
        }
        sfx("Pop", 0.3)
    }

    func toggleBizIns(quiet: Bool = false) {
        s.insBiz.toggle()
        if s.insBiz {
            s.insBizSince = lifeNow
            diary(lz("买了产业保险"))
            if !quiet { banner(lz("🛡 产业保险生效倒计时 15 分钟\n每小时 {0}💰，火灾损失赔 80%", rateStr(bizPremiumPerHour)), 5) }
        } else {
            diary(lz("退了产业保险"))
            if !quiet { say(lz("🛡 产业保险退掉了（已交的保费不退）"), 5) }
        }
        sfx("Pop", 0.3)
    }

    func toggleWatchman() {
        s.watchman.toggle()
        if s.watchman {
            diary(lz("雇了守夜人"))
            let tip = lz("花钱买时间，也是一种投资。")
            let isNew = learn(tip)
            banner(lz("🔦 雇了守夜人，每小时 {0}💰\n狼来了你没空管，他会帮你赶走（没有奖励）\n💡 {1}", Int(Risk.watchWage), tip) + (isNew ? lz("（新感悟）") : ""), 5)
        } else {
            diary(lz("辞退了守夜人"))
            say(lz("🔦 守夜人回家了，以后狼要你自己赶"), 5)
        }
        sfx("Pop", 0.3)
    }

    func buyVaccine(quiet: Bool = false) {
        let c = vaccineCost
        guard s.coins >= c else { say(lz("金币不够打疫苗（{0}💰）", fmt(c))); sfx("Funk", 0.25); return }
        payOut(c, lz("💉 疫苗"))
        s.vaccineUntil = s.year + Risk.vaccineYears
        diary(lz("全群打了疫苗（{0}💰），有效到 {1} 岁", fmt(c), Finance.startAge + s.vaccineUntil))
        if !quiet { say(lz("💉 全群打完疫苗，有效到 {0} 岁", Finance.startAge + s.vaccineUntil), 5) }
        sfx("Purr", 0.3)
    }

    func buyBarn(quiet: Bool = false) {
        let c = barnCost
        guard !s.perks.contains("barn") else { return }
        guard s.coins >= c else { say(lz("金币不够加固羊圈（{0}💰）", fmt(c))); sfx("Funk", 0.25); return }
        payOut(c, lz("🧱 加固羊圈"))
        s.perks.append("barn")
        diary(lz("加固了羊圈（{0}💰）", fmt(c)))
        if !quiet { say(lz("🧱 羊圈加固好了：白灾时冻死的羊少八成"), 5) }
        sfx("Purr", 0.3)
    }

    func buyFirebreak(quiet: Bool = false) {
        let c = firebreakCost
        guard !s.perks.contains("firebreak") else { return }
        guard s.coins >= c else { say(lz("金币不够修防火带（{0}💰）", fmt(c))); sfx("Funk", 0.25); return }
        payOut(c, lz("🔥 防火带"))
        s.perks.append("firebreak")
        diary(lz("修了防火带（{0}💰）", fmt(c)))
        if !quiet { say(lz("🔥 防火带修好了：草原火灾烧不过来"), 5) }
        sfx("Purr", 0.3)
    }

    /// 狼来了没人管：守夜人出手
    func watchmanDrive() {
        wolfActive = false
        wolfOverdue = false
        s.watchElapsed = 0
        let dir: Double = wolfX < W / 2 ? -1 : 1
        leavers.append(Leaver(x: wolfX, y: wolfY, vx: dir * 230, vy: 20, size: 30, emoji: "🐺", trail: "💨", hop: true, life: 3))
        float(lz("🔦 守夜人赶走了狼"), wolfX, wolfY + 34, rgb(0.6, 0.85, 1), 13)
        s.wolvesDriven += 1
        diary(lz("守夜人赶走了一次狼"))
        sfx("Tink", 0.3)
    }

    // MARK: 抉择卡：骗保、牧羊犬
    func buildRiskCard(_ id: String) -> Choice? {
        switch id {
        case "fraud":
            guard sheepInsActive, s.sheep.count >= 3 else { return nil }
            let fake = round10(3 * Int(Double(value(adults.first ?? s.sheep[0])) * s.priceIndex * Risk.sheepPayout))
            return mk(lz("🎴 诱惑"), "🤫", lz("邻居教你骗保"),
                      lz("邻居凑过来小声说：「就说狼叼走了 3 只羊，保险公司赔 {0}💰，他们又不会来数。」\n他说他去年就这么干过。", fmt(fake)),
                      [opt(lzk("🤫 照他说的报"), lz("+{0}💰？", fmt(fake)), lz("🤫 理赔申请交上去了"), "") { [weak self] in
                          self?.later("fraud", 900, fake)
                      },
                       opt(lzk("🙅 不干"), lz("睡得着最重要"), lz("🙅 你摇了摇头"), lz("不骗人，睡得香。"))])
        case "pup":
            guard !s.perks.contains("dog") else { return nil }
            return mk(lz("🎴 人情"), "🐕", lz("牧羊犬下崽了"),
                      lz("邻居家的牧羊犬下了一窝崽，送你一只。养大了，狼一来它就叫，你多 {0} 秒反应时间。\n不过每小时要 {1}💰 狗粮，一养就是一辈子。", Int(Risk.dogGrace), Int(Risk.dogFood)),
                      [opt(lzk("🐕 领养"), lz("每时 -{0}💰 · 赶狼时间 +{1} 秒", Int(Risk.dogFood), Int(Risk.dogGrace)), lz("🐕 小狗跟着你回家了"), lz("好伙伴，是最长情的投资。")) { [weak self] in
                          self?.s.perks.append("dog")
                          self?.diary(lz("领养了一只牧羊犬"))
                      },
                       opt(lzk("🙅 不养"), lz("养不起"), lz("🙅 你说现在养不起"), lz("责任和开销，都要量力而行。"))])
        default:
            return buildLifeCard(id)
        }
    }

    func resolveRisk(_ p: Pending) {
        guard p.kind == "fraud" else { resolveLife(p); return }
        if Double.random(in: 0...1) < 0.55 {
            payIn(p.a)
            reveal(lz("保险公司真的赔了 {0}💰，没人来查", fmt(p.a)), lz("这次骗到了，但你知道自己是谁。"), good: true)
        } else {
            let fine = p.a * 3
            payOut(fine, lz("🤫 骗保罚款"))
            s.insSheep = false
            s.claims += 3
            adjRep(-15)
            reveal(lz("保险公司派人来数羊，骗保被识破：罚款 {0}💰，保险被取消，以后保费更贵", fmt(fine)), lz("骗来的钱，利息最高。"), good: false)
        }
    }

    // MARK: 介绍卡
    func riskIntroCard() -> Choice {
        Choice(icon: "🛡", title: lzk("新玩法：天灾与防护"),
               body: lz("草原上每个季节都有自己的风险：春天羊瘟、夏天旱灾、秋天草原火灾、冬天白灾。大多数会提前 8 分钟预警，但预警有三分之一是虚惊，也有少数灾害毫无征兆。\n")
                   + lz("能做的准备：💉 疫苗、🧱 加固羊圈、🔥 防火带、🌾 囤草料，以及 🛡 保险（有 15 分钟等待期，临时抱佛脚来不及）。还能雇 🔦 守夜人帮你赶狼。\n防护都要花钱，花多少、防什么，是你的选择。"),
               options: [
                ChoiceOption(title: lzk("🛡 去看看防护"), detail: lz("打开风险页"), result: lz("🛡 风险页打开了"),
                             insight: lz("风险不会消失，只会被管理。"), apply: { [weak self] in self?.onOpenRisk?() }),
                ChoiceOption(title: lzk("🎲 先不管"), detail: lz("到时候再说"), result: lz("🎲 你决定见招拆招"),
                             insight: lz("不买保险，也是一种下注。"), apply: {}),
               ])
    }

    var riskRulesText: String {
        [
            lz("每个季节开始时可能触发一种天灾（同一时间只有一种，两次至少隔 30 分钟；太平越久，下一场越可能来）："),
            lz("• 🦠 春·羊瘟（13% 起）：没打疫苗死三成羊，全草原羊价 −15%。💉 疫苗每只 4💰，管 3 年"),
            lz("• ☀️ 夏·旱灾（19% 起）：持续 20 分钟，羊只长一半、不长毛、要吃草料。🌾 提前囤草料，🌾 草场承包能少吃"),
            lz("• 🔥 秋·草原火灾（11% 起）：一个产业掉一级（没有产业就烧草料和羊）。🔥 防火带一次修好永久有效"),
            lz("• 🌨️ 冬·白灾（19% 起）：冻死四分之一的羊，剩下的冬天草料吃双倍。🧱 加固羊圈后只冻死 5%"),
            lz("• ⚠️ 预警：85% 的灾害提前 8 分钟预警；另外还有误报，大约三分之一的预警是虚惊"),
            lz("• 🛡 羊群保险：每只羊每时 {0}💰，羊因狼、老鹰、天灾、意外死掉赔市价 70%；每理赔一次保费 +20%（最多翻倍）", rateStr(Risk.sheepPremium)),
            lz("• 🛡 产业保险：每时按产业投入的 0.8% 交，火灾损失赔 80%。两种保险都有 15 分钟等待期，退保不退钱"),
            lz("• 🔦 守夜人：每时 {0}💰，狼来了你没管，他会在叼羊前赶走（没有奖励）。🐕 牧羊犬（抉择卡里领养）：赶狼时间 +90 秒", Int(Risk.watchWage)),
        ].joined(separator: "\n")
    }
}

// MARK: - 财富庄园窗口：🛡 风险页
extension WealthView {
    func handleRiskClick(_ g: Game, _ p: NSPoint) -> Bool {
        guard tab == 5, let h = riskHits.first(where: { $0.0.contains(p) }) else { return false }
        g.riskAction(h.1)
        return true
    }

    func drawRisk(_ g: Game, _ r: NSRect, t: CGFloat) {
        riskHits = []
        let gap: CGFloat = 14
        let lw = (r.width - gap) * 0.5
        let rx = r.minX + lw + gap, rw = r.width - lw - gap
        let left = NSRect(x: r.minX, y: r.minY, width: lw, height: r.height)
        let radarH = r.height * 0.6
        let radar = NSRect(x: rx, y: r.maxY - radarH, width: rw, height: radarH)
        let log = NSRect(x: rx, y: r.minY, width: rw, height: r.height - radarH - 12)
        drawProtection(g, left)
        drawRadar(g, radar, t: t)
        drawRiskLog(g, log)
        drawToast(g)
    }

    private func protRow(_ g: Game, _ r: NSRect, icon: String, title: String, status: String, ok: Bool,
                         button: String, enabled: Bool, action: String, style: Int = 0) {
        let rp = NSBezierPath(roundedRect: r, xRadius: 9, yRadius: 9)
        NSColor(white: 1, alpha: ok ? 0.09 : 0.04).setFill()
        rp.fill()
        drawEmoji(icon, at: NSPoint(x: r.minX + 18, y: r.midY), size: 18, flip: false)
        txt(title, r.minX + 36, r.midY + 1, 12, .white, weight: .heavy)
        txt(status, r.minX + 36, r.midY - 15, 10, ok ? rgb(0.55, 0.95, 0.45) : NSColor(white: 1, alpha: 0.55), weight: .semibold)
        let br = NSRect(x: r.maxX - 8 - 96, y: r.midY - 13, width: 96, height: 26)
        bizButton(br, button, enabled: enabled, style: style)
        if enabled { riskHits.append((br, action)) }
    }

    func drawProtection(_ g: Game, _ r: NSRect) {
        card(r, lz("🛡 防护"))
        txt(lz("每小时 -{0}💰", rateStr(g.insurancePerHour + g.guardPerHour)), r.maxX - 14, r.maxY - 21, 11, rgb(1, 0.6, 0.5), weight: .bold, right: true)
        let rows = 7
        let top = r.maxY - 36
        let rowH = min(52, (top - r.minY - 8) / CGFloat(rows))
        func rr(_ i: Int) -> NSRect { NSRect(x: r.minX + 10, y: top - CGFloat(i + 1) * rowH + 3, width: r.width - 20, height: rowH - 6) }

        let sheepStatus: String
        if g.s.insSheep {
            sheepStatus = g.sheepInsActive ? lz("✓ 生效中 · 每时 {0}💰 · 赔 70%", rateStr(g.sheepPremiumPerHour))
                : lz("⏳ 等待期还剩 {0} 分钟 · 每时 {1}💰", g.insWaitLeft(g.s.insSheepSince), rateStr(g.sheepPremiumPerHour))
        } else {
            sheepStatus = lz("每只羊每时 {0}💰 · 羊死了赔市价 70%", rateStr(Risk.sheepPremium * g.premiumMult))
        }
        protRow(g, rr(0), icon: "🐑", title: lzk("羊群保险"), status: sheepStatus, ok: g.sheepInsActive,
                button: g.s.insSheep ? lz("退保") : lz("投保"), enabled: true, action: "insSheep", style: g.s.insSheep ? 1 : 0)

        let bv = g.bizInsuredValue
        let bizStatus: String
        if g.s.insBiz {
            bizStatus = g.bizInsActive ? lz("✓ 生效中 · 每时 {0}💰 · 火灾赔 80%", rateStr(g.bizPremiumPerHour))
                : lz("⏳ 等待期还剩 {0} 分钟", g.insWaitLeft(g.s.insBizSince))
        } else {
            bizStatus = bv > 0 ? lz("每时 {0}💰（产业投入 {1} × 0.8%）", rateStr(Double(bv) * Risk.bizPremium), fmt(bv)) : lz("还没有产业")
        }
        protRow(g, rr(1), icon: "🏪", title: lzk("产业保险"), status: bizStatus, ok: g.bizInsActive,
                button: g.s.insBiz ? lz("退保") : lz("投保"), enabled: g.s.insBiz || bv > 0, action: "insBiz", style: g.s.insBiz ? 1 : 0)

        protRow(g, rr(2), icon: "💉", title: lzk("疫苗（防羊瘟）"),
                status: g.vaccineValid ? lz("✓ 有效到 {0} 岁", Finance.startAge + g.s.vaccineUntil) : lz("没打 · 全群 {0}💰，管 {1} 年", fmt(g.vaccineCost), Risk.vaccineYears),
                ok: g.vaccineValid, button: g.vaccineValid ? lz("已接种") : lz("打疫苗 {0}", fmt(g.vaccineCost)),
                enabled: !g.vaccineValid && g.s.coins >= g.vaccineCost, action: "vaccine")

        let barn = g.s.perks.contains("barn")
        protRow(g, rr(3), icon: "🧱", title: lzk("加固羊圈（防白灾）"), status: barn ? lz("✓ 白灾只冻死 5%") : lz("白灾冻死 25% → 5%，永久有效"),
                ok: barn, button: barn ? lz("已加固") : lz("加固 {0}", fmt(g.barnCost)), enabled: !barn && g.s.coins >= g.barnCost, action: "barn")

        let fb = g.s.perks.contains("firebreak")
        protRow(g, rr(4), icon: "🔥", title: lzk("防火带（防火灾）"), status: fb ? lz("✓ 草原火灾烧不过来") : lz("挡住草原火灾，永久有效"),
                ok: fb, button: fb ? lz("已修好") : lz("修建 {0}", fmt(g.firebreakCost)), enabled: !fb && g.s.coins >= g.firebreakCost, action: "firebreak")

        let need = Int(Double(g.s.sheep.count) * g.hayFactor * 2)
        protRow(g, rr(5), icon: "🌾", title: lzk("草料（防旱灾、过冬）"), status: lz("有 {0} 份 · 一场旱灾大约要 {1} 份", Int(g.s.hay), need),
                ok: g.s.hay >= Double(need), button: lz("买一捆 {0}", Rule.hayPackPrice), enabled: g.s.coins >= Rule.hayPackPrice, action: "hay")

        let dog = g.s.perks.contains("dog")
        protRow(g, rr(6), icon: "🔦", title: lzk("守夜人（防狼）"),
                status: (g.s.watchman ? lz("✓ 狼来了没人管，他来赶 · ") : lz("每时 {0}💰 · ", Int(Risk.watchWage))) + (dog ? lz("🐕 牧羊犬 +90 秒") : lz("没有牧羊犬")),
                ok: g.s.watchman, button: g.s.watchman ? lz("辞退") : lz("雇佣"), enabled: true, action: "watch", style: g.s.watchman ? 1 : 0)
    }

    func drawRadar(_ g: Game, _ r: NSRect, t: CGFloat) {
        card(r, lz("📡 风险雷达"))
        let x = r.minX + 14
        var y = r.maxY - 50
        if !g.s.disaster.isEmpty && g.s.disasterWarned {
            let box = NSRect(x: x, y: y - 10, width: r.width - 28, height: 30)
            let bp = NSBezierPath(roundedRect: box, xRadius: 9, yRadius: 9)
            rgb(0.75, 0.15, 0.12, 0.55 + 0.25 * sin(t * 5)).setFill()
            bp.fill()
            drawText(lz("⚠️ 预警：{0} · 大约 {1} 分钟后", Risk.names[g.s.disaster] ?? "", g.disasterMinutes), center: NSPoint(x: box.midX, y: box.midY),
                     size: 12.5, color: .white)
            y -= 42
        } else if g.droughtActive || g.blizzardActive {
            let what = g.droughtActive ? lz("☀️ 旱灾中：羊只长一半、不长毛、吃草料") : lz("🌨️ 白灾过后：这个冬天草料吃双倍")
            txt(what, x, y, 12, rgb(1, 0.72, 0.35), weight: .heavy)
            y -= 26
        }
        let season = g.currentSeason.rawValue
        let sheepV = g.herdValue
        let rows: [(Int, String, String, Bool)] = [
            (0, lz("春 · 🦠 羊瘟 13%+"), g.vaccineValid ? lz("✓ 疫苗有效") : lz("可能损失约 {0}💰", fmt(Int(Double(sheepV) * Risk.plagueLoss))), g.vaccineValid),
            (1, lz("夏 · ☀️ 旱灾 19%+"), g.s.hay >= Double(g.s.sheep.count) * g.hayFactor * 2 ? lz("✓ 草料够") : lz("草料不够，羊会挨饿"),
             g.s.hay >= Double(g.s.sheep.count) * g.hayFactor * 2),
            (2, lz("秋 · 🔥 火灾 11%+"), g.s.perks.contains("firebreak") ? lz("✓ 有防火带") : (g.bizInsuredValue > 0 ? lz("一个产业可能掉一级") : lz("可能烧掉草料和羊")),
             g.s.perks.contains("firebreak")),
            (3, lz("冬 · 🌨️ 白灾 19%+"), g.s.perks.contains("barn") ? lz("✓ 羊圈加固过") : lz("可能损失约 {0}💰", fmt(Int(Double(sheepV) * Risk.blizzardLoss))),
             g.s.perks.contains("barn")),
        ]
        let rowH = min(30, (y - r.minY - 34) / 4)
        for row in rows {
            let now = row.0 == season
            if now {
                gold.withAlphaComponent(0.15).setFill()
                NSBezierPath(roundedRect: NSRect(x: x - 6, y: y - 7, width: r.width - 16, height: rowH - 2), xRadius: 6, yRadius: 6).fill()
            }
            txt((now ? "▶ " : "") + row.1, x, y, 12, now ? gold : .white, weight: .bold)
            txt(row.2, r.maxX - 14, y, 11, row.3 ? rgb(0.55, 0.95, 0.45) : rgb(1, 0.62, 0.45), weight: .semibold, right: true)
            y -= rowH
        }
        let ins = g.sheepInsActive ? lz("羊群保险生效中，损失赔 70%") : (g.s.insSheep ? lz("羊群保险在等待期") : lz("羊群没有保险"))
        txt("🛡 " + ins + lz(" · 全年保费约 {0}💰", fmt(Int(g.insurancePerHour.rounded()))), x, r.minY + 10, 10.5, NSColor(white: 1, alpha: 0.6), weight: .semibold)
    }

    func drawRiskLog(_ g: Game, _ r: NSRect) {
        card(r, lz("📜 灾害与理赔"))
        let paid = Int(g.s.premiumTotal.rounded()), got = g.s.insPaidOut
        let col = got >= paid ? rgb(0.55, 0.95, 0.45) : NSColor(white: 1, alpha: 0.7)
        txt(lz("累计保费 {0} · 理赔 {1}", fmt(paid), fmt(got)), r.maxX - 14, r.maxY - 21, 10.5, col, weight: .bold, right: true)
        let logs = g.s.disasterLog.reversed().map(lzShow)
        guard !logs.isEmpty else {
            drawText(lz("风平浪静。天灾来过之后，会记在这里"), center: NSPoint(x: r.midX, y: r.midY - 8), size: 11.5,
                     color: NSColor(white: 1, alpha: 0.55), weight: .semibold)
            return
        }
        var y = r.maxY - 46
        for l in logs {
            txt(l, r.minX + 14, y, 10.5, NSColor(white: 1, alpha: 0.78), weight: .semibold)
            y -= 18
            if y < r.minY + 6 { break }
        }
    }
}
