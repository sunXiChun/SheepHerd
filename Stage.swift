// 放羊 · 第 8 轮：人生阶段与结局
// 青年 / 中年 / 老年 · 三十而立 · 五十知天命 · 🚀 快车道 · 🌟 人生梦想 · 60 岁退休 · 8 种结局 · 新的一生
import Cocoa

enum Stage: Int {
    case youth = 0, middle, old
    static let retireAge = 60
    static func of(_ age: Int) -> Stage { age < 30 ? .youth : (age < 50 ? .middle : .old) }
    var name: String { [lz("青年"), lz("中年"), lz("老年")][rawValue] }
    var icon: String { ["🌱", "🌳", "🍂"][rawValue] }
    var range: String { [lz("18–29 岁"), lz("30–49 岁"), lz("50–60 岁")][rawValue] }
    var effect: String {
        [
            lz("年轻力壮：剪毛收入 +10%；有机会上夜校投资自己"),
            lz("上有老下有小：多一项养家开销（成了家更多），家里的事也更多"),
            lz("体力下降：剪毛收入 −20%，多一项医疗开销，身体容易出问题"),
        ][rawValue]
    }
}

struct DreamDef {
    let id: String
    let icon: String
    let name: String
    let cost: Int
    let happy: Double
    let rep: Double
    let desc: String
}

enum Dreams {
    static let all: [DreamDef] = [
        DreamDef(id: "world", icon: "🌍", name: lz("带家人环游世界"), cost: 5000, happy: 60, rep: 0,
                 desc: lz("带上家人，去看看草原以外的世界")),
        DreamDef(id: "naadam", icon: "🐎", name: lz("办一场自己的那达慕"), cost: 4000, happy: 0, rep: 50,
                 desc: lz("请全草原的人来赛马、摔跤、喝酒唱歌")),
        DreamDef(id: "forest", icon: "🌳", name: lz("种下一片防沙林"), cost: 7000, happy: 40, rep: 40,
                 desc: lz("挡住风沙，留给下一代一片好草场")),
        DreamDef(id: "school", icon: "🏫", name: lz("在草原建一所学校"), cost: 8000, happy: 0, rep: 70,
                 desc: lz("让牧民的孩子不用走几十里去上学")),
        DreamDef(id: "lab", icon: "🧬", name: lz("建草原良种研究所"), cost: 10000, happy: 0, rep: 0,
                 desc: lz("培育更好的羊，需要至少 3 个产业撑着")),
        DreamDef(id: "island", icon: "🏝️", name: lz("在私人海岛上养老"), cost: 6000, happy: 50, rep: 0,
                 desc: lz("先买下私人海岛，再把它变成养老的家")),
    ]
    static func def(_ id: String) -> DreamDef? { all.first { $0.id == id } }
}

struct LifeRecord: Codable {
    var icon: String
    var title: String
    var age: Int
    var wealth: Int
    var peak: Int
    var happy: Int
    var rep: Int
    var bankrupt: Int
    var insights: Int
    var dream: String
}

struct Ending {
    let icon: String
    let title: String
    let text: String
    let insight: String
}

extension Game {
    // MARK: 阶段
    var stage: Stage { Stage.of(age) }
    var married: Bool { s.perks.contains("married") }
    var stageWoolMult: Double { [1.1, 1.0, 0.8][stage.rawValue] }
    var studyMult: Double { (s.perks.contains("study") ? 1.1 : 1) * (s.focus == 2 ? 1.05 : 1) }
    var familyCost: Double { stage == .middle ? livingCost * (married ? 0.4 : 0.15) : 0 }
    var medicalCost: Double {
        stage == .old ? livingCost * 0.25 + (s.perks.contains("checkup") ? 2 * Double(lvK) : 0) : 0
    }
    var yearsToRetire: Int { max(0, Stage.retireAge - age) }
    var dreamDef: DreamDef? { Dreams.def(s.dream) }

    // MARK: 每帧
    func tickStage(_ dt: Double) {
        let w = wealth
        if w > s.peakWealth { s.peakWealth = w }
        if s.curveYear != s.year {
            s.curveYear = s.year
            s.lifeCurve.append(w)
            if s.lifeCurve.count > 120 { s.lifeCurve.removeFirst(s.lifeCurve.count - 120) }
        }
        if s.lifeIntro && !s.stageIntro && introReady(7) && choice == nil && choiceQueue.isEmpty && tutorialStep == nil {
            s.stageIntro = true
            s.stageSeen = stage.rawValue
            queueChoice(stageIntroCard(), after: 3)
            return
        }
        guard s.stageIntro else { return }
        if !s.retired && age >= Stage.retireAge {
            retire(early: false)
            return
        }
        if !s.retired && stage.rawValue > s.stageSeen && !wolfActive {
            s.stageSeen = stage.rawValue
            diary(lz("{0} 进入{1}", stage.icon, stage.name))
            onNotify?(lz("{0} {1} 岁，进入{2}", stage.icon, age, stage.name), stage.effect)
            queueChoice(stage == .middle ? marriageCard() : agingCard(), after: 1)
        }
        if !s.fastTrack && s.ftGrace > 0 { s.ftGrace = 0 }
        if !s.fastTrack && passivePerHour > 0 && freedom >= 1 {
            s.fastTrack = true
            diary(lz("🚀 走上快车道：被动收入超过了开销"))
            queueChoice(fastTrackCard(), after: 8)
        } else if s.fastTrack && s.ftGrace <= 0 && freedom < 0.9 {
            // 先给 5 分钟缓冲：一阵坏行情不至于马上掉下去
            s.ftGrace = 300
            banner(lz("📉 快车道告急！\n被动收入 {0}/时 只够付 {1}% 的开销\n5 分钟内回到 95% 就能保住", rateStr(passivePerHour), Int((freedom * 100).rounded())), 6)
            sfx("Funk", 0.35)
            onNotify?(lz("📉 快车道告急"), lz("被动收入跌了，5 分钟内回不来就掉回放羊圈"))
        } else if s.fastTrack && s.ftGrace > 0 && freedom >= 0.95 {
            s.ftGrace = 0
            say(lz("✅ 被动收入回来了，快车道保住了"), 5)
        } else if s.fastTrack && s.ftGrace > 0 {
            s.ftGrace = max(0, s.ftGrace - dt)
            guard s.ftGrace <= 0 else { return }
            guard freedom < 0.9 else { return }
            s.fastTrack = false
            diary(lz("📉 掉回放羊圈：被动收入跟不上开销了"))
            if !s.dreamDone.isEmpty && s.dreamRisky {
                let t2 = lz("🌟 把梦想建在一阵好行情上，行情走了，日子就紧了。")
                if learn(t2) { queueChoice(Choice(icon: "🌟", title: lzk("梦想之后"), body: lz("实现梦想时，你的被动收入大半靠好行情撑着。现在行情走了，你掉回了放羊圈。\n梦想没有白做，只是接下来的日子要重新攒。"),
                                                  options: [opt(lzk("💪 重新攒现金流"), lz("买些稳的产业"), lz("💪 你重新打开了产业页"), t2) { [weak self] in self?.onOpenBiz?() }]), after: 4) }
            }
            let tip = lz("自由不是终点，是需要维护的状态。")
            let isNew = learn(tip)
            banner(lz("📉 掉回放羊圈了\n被动收入 {0}/时 跟不上支出 {1}/时\n💡 {2}", rateStr(passivePerHour), rateStr(expensePerHour), tip)
                   + (isNew ? lz("（新感悟）") : ""), 6)
            sfx("Basso", 0.35)
            onNotify?(lz("📉 掉回放羊圈了"), lz("被动收入跟不上开销，快车道没了"))
        }
    }

    // MARK: 梦想
    func dreamReqs(_ d: DreamDef) -> [(String, Bool)] {
        var r: [(String, Bool)] = [(lz("🚀 走上快车道"), s.fastTrack), (lz("💰 现金 {0}", fmt(d.cost)), s.coins >= d.cost)]
        if d.happy > 0 { r.append((lz("❤️ 幸福 ≥ {0}", Int(d.happy)), s.happy >= d.happy)) }
        if d.rep > 0 { r.append((lz("⭐ 声望 ≥ {0}", Int(d.rep)), s.rep >= d.rep)) }
        if d.id == "lab" { r.append((lz("🏪 至少 3 个产业"), ownedBizCount >= 3)) }
        if d.id == "island" { r.append((lz("🏝 拥有私人海岛"), s.homesOwned.contains(levels.count - 1))) }
        return r
    }

    func canAchieve(_ d: DreamDef) -> Bool { s.dreamDone.isEmpty && dreamReqs(d).allSatisfy { $0.1 } }

    func dreamAction(_ a: String) {
        let parts = a.split(separator: ":").map(String.init)
        guard let verb = parts.first else { return }
        let id = parts.count > 1 ? parts[1] : ""
        switch verb {
        case "pick": pickDream(id)
        case "do": achieveDream(id)
        case "retire": retire(early: true)
        case "restart": offerLegacy()
        default: break
        }
        save()
    }

    func pickDream(_ id: String) {
        guard let d = Dreams.def(id), s.dreamDone.isEmpty else { return }
        let first = s.dream.isEmpty
        s.dream = id
        diary(lz("把人生梦想定为：{0}", d.name))
        let tip = lz("有了目标，赚钱才有方向。")
        let isNew = first ? learn(tip) : false
        banner(lz("{0} 人生梦想：{1}\n要 {2}💰，还要先走上快车道", d.icon, d.name, fmt(d.cost)) + (isNew ? lz("\n💡 {0}（新感悟）", tip) : ""), 5)
        sfx("Pop", 0.3)
    }

    func achieveDream(_ id: String) {
        guard let d = Dreams.def(id) else { return }
        guard canAchieve(d) else {
            let miss = dreamReqs(d).filter { !$0.1 }.map { $0.0 }.joined(separator: lz("、"))
            say(lz("还差：") + miss, 6)
            sfx("Funk", 0.25)
            return
        }
        s.dreamRisky = !dreamRiskReasons(d).isEmpty
        payOut(d.cost, lz("🌟 梦想"))
        s.dreamDone = d.id
        s.dream = d.id
        adjHappy(25)
        adjRep(10)
        diary(lz("🌟 实现了人生梦想：{0}", d.name))
        let tip = lz("梦想不是买来的，是一路走过来的。")
        let isNew = learn(tip)
        banner(lz("{0} 梦想实现了：{1}！\n❤️ +25 · ⭐ +10\n💡 {2}", d.icon, d.name, tip) + (isNew ? lz("（新感悟）") : ""), 7)
        confetti()
        sfx("Hero", 0.5)
        onNotify?(lz("🌟 梦想实现了"), d.name)
        if !s.retired { queueChoice(dreamDoneCard(d), after: 7.5) }
    }

    // MARK: 结局
    func ending() -> Ending {
        let h = s.happy, r = s.rep, w = wealth
        let dname = Dreams.def(s.dreamDone)?.name ?? ""
        if !s.dreamDone.isEmpty && h >= 60 {
            return Ending(icon: "🏝", title: lzk("财务自由的传说牧神"),
                          text: lz("你跳出了放羊圈，走上快车道，实现了「{0}」，身边的人也过得幸福。草原上的人会讲很久你的故事。", dname),
                          insight: lz("自由，是能选择怎么过每一天。"))
        }
        if s.bankruptcies >= 2 {
            return Ending(icon: "🎲", title: lzk("起起落落的赌徒"),
                          text: lz("你破产过 {0} 次，每一次都从两只小羊重新开始。日子大起大落，但你从来没停下。", s.bankruptcies),
                          insight: lz("敢赌的人生很精彩，代价也很真实。"))
        }
        if r >= 85 {
            return Ending(icon: "🏫", title: lzk("草原慈善家"),
                          text: lz("乡亲们都记得你：守信用、肯帮人。你的名字被刻在了学校的石碑上。"),
                          insight: lz("人这一生，留下的是别人记得你什么。"))
        }
        if w >= levels[6].need && h < 40 {
            return Ending(icon: "👑", title: lzk("富而孤独的羊王"),
                          text: lz("你的羊群望不到边，账上的数字大得惊人。可回到家，灯总是黑的。"),
                          insight: lz("钱多到一定程度，就只是数字了。"))
        }
        if !s.dreamDone.isEmpty {
            return Ending(icon: "🌟", title: lzk("追梦人"),
                          text: lz("你实现了「{0}」，可一路走得太急，家人和自己都累了。", dname),
                          insight: lz("梦想实现了，别忘了身边的人。"))
        }
        if s.fastTrack || freedom >= 1 {
            return Ending(icon: "🏖", title: lzk("自由的老牧人"),
                          text: lz("你早早实现了财务自由，不用再为钱发愁。只是那个梦想，一直没有去做。"),
                          insight: lz("自由不是终点，而是起点。"))
        }
        if h >= 70 {
            return Ending(icon: "🌾", title: lzk("知足常乐的老牧人"),
                          text: lz("你没有大富大贵，但每天看着羊群吃草、家人围着火炉说笑，觉得这辈子值了。"),
                          insight: lz("知足的人，最富有。"))
        }
        return Ending(icon: "🐑", title: lzk("平凡的放羊人"),
                      text: lz("你放了一辈子羊，有过好年景，也挨过难关。日子平平淡淡，就这么过来了。"),
                      insight: lz("平凡的一生，也是认真过完的一生。"))
    }

    /// 离更好的结局还差什么
    var endingHint: String {
        if s.retired { return lz("这一生已经画上句号。可以开始新的一生，看看换一种活法会怎样。") }
        if !s.dreamDone.isEmpty && s.happy < 60 { return lz("梦想实现了，把幸福提到 60 以上，就是最好的结局") }
        if s.dream.isEmpty { return lz("先选一个人生梦想：走上快车道后实现它，才能拿到最好的结局") }
        if !s.fastTrack { return lz("被动收入还差 {0}/时 才能走上快车道", rateStr(max(0, expensePerHour - passivePerHour))) }
        if let d = dreamDef { return lz("已经在快车道上：攒够 {0}💰、满足条件，就去实现「{1}」", fmt(d.cost), d.name) }
        return ""
    }

    func memorable() -> [String] {
        let keys = [lz("梦想"), lz("财务自由"), lz("快车道"), lz("破产"), lz("买下"), lz("贱卖"), lz("借了"), lz("进入"), lz("成家"), lz("嘎查长"), lz("大劫")]
        return s.diary.filter { e in keys.contains { e.contains($0) } }.suffix(3).map(lzShow)
    }

    func retire(early: Bool) {
        guard !s.retired else { return }
        s.retired = true
        let e = ending()
        let rec = LifeRecord(icon: e.icon, title: e.title, age: age, wealth: wealth, peak: s.peakWealth, happy: Int(s.happy.rounded()),
                             rep: Int(s.rep.rounded()), bankrupt: s.bankruptcies, insights: s.insights.count,
                             dream: Dreams.def(s.dreamDone)?.name ?? "")
        s.lives.append(rec)
        if s.lives.count > 30 { s.lives.removeFirst(s.lives.count - 30) }
        diary(lz("🏁 {0}退休：{1} {2}", early ? lz("提前") : "", e.icon, e.title))
        confetti()
        sfx("Hero", 0.5)
        onNotify?(lz("🏁 {0} 岁退休：{1} {2}", age, e.icon, e.title), e.text)
        queueChoice(retireCard(e, rec), after: 1)
        save()
    }

    func restartLife(legacy: String = "") {
        let k = s
        let n = k.lives.count + 1
        newGame(keepSettings: true)
        s.lives = k.lives
        s.insights = k.insights
        s.insightAt = k.insightAt
        s.insightMark = k.insightMark
        s.dailyLog = k.dailyLog
        s.reviewLog = k.reviewLog
        s.journalIntro = k.journalIntro
        s.dayKey = k.dayKey
        s.dayPlay = k.dayPlay
        s.daySummaryShown = k.daySummaryShown
        s.dayIncome = k.dayIncome
        s.dayExpense = k.dayExpense
        s.dayBill = k.dayBill
        s.dayChoices = k.dayChoices
        s.calendarSeasons = k.calendarSeasons
        s.cardSlow = k.cardSlow
        s.rulesSeen = k.rulesSeen
        s.legacies = k.legacies
        s.tutorialVersion = k.tutorialVersion
        s.mainStep = MQ.firstIndex(of: 1)   // 新的一生：已经会放羊了，从「第一桶金」开始
        s.mainVersion = MQ.version
        s.staged = false
        s.financeIntro = true
        s.priceIntro = true
        s.bizIntro = true
        s.bankIntro = true
        s.cardsIntro = true
        s.riskIntro = true
        s.lifeIntro = true
        s.stageIntro = true
        s.stageSeen = 0
        s.nextCardAt = Cards.firstDelay
        s.diary = []
        bizAcc = [:]
        propAcc = 0
        choiceQueue = []
        emergencyYear = -1
        lastSeason = nil
        diary(lz("🔄 新的一生开始了（第 {0} 世）", n))
        applyLegacy(legacy)
        snapshotReview()
        rebaseDay()
        banner(lz("🔄 第 {0} 世，新的一生开始了\n18 岁 · 两只大羊一只小羊 · 一间草棚\n上一世收集的感悟都还在", n), 6)
        sfx("Hero", 0.4)
        save()
    }

    // MARK: 抉择卡
    func stageIntroCard() -> Choice {
        Choice(icon: "🌟", title: lzk("新玩法：人生阶段与梦想"),
               body: lz("人生有三个阶段：🌱 青年（18–29）、🌳 中年（30–49）、🍂 老年（50–60），每个阶段的开销和机会都不一样。")
                   + lz("60 岁退休时，会按你的财富、幸福、声望和经历，得到不同的结局。\n")
                   + lz("被动收入超过开销，就走上 🚀 快车道；在快车道上实现一个 🌟 人生梦想，才算真正通关。你现在 {0} 岁，{1}{2}。", age, stage.icon, stage.name),
               options: [
                opt(lzk("🌟 去选一个梦想"), lz("6 个梦想可选"), lz("🌟 梦想页打开了"), lz("有了目标，赚钱才有方向。")) { [weak self] in self?.onOpenDream?() },
                opt(lzk("🤷 还没想好"), lz("以后再说"), lz("🤷 先放着羊，慢慢想"), lz("不知道要什么的时候，先照顾好眼前。")),
               ])
    }

    func marriageCard() -> Choice {
        let big = 150 * lvK, small = 40 * lvK
        var o: [ChoiceOption] = []
        if s.coins >= big {
            o.append(opt(lzk("💒 风光大办"), "-\(fmt(big))💰 · ❤️+15 ⭐+6", lz("💒 婚礼办了三天三夜，全草原的人都来了"),
                         lz("热闹是一时的，日子是一辈子的。")) { [weak self] in
                guard let self = self else { return }
                self.payOut(big, lz("💒 婚礼"))
                self.s.perks.append("married")
                self.adjHappy(15)
                self.adjRep(6)
                self.diary(lz("💒 成家了：风光大办婚礼"))
            })
        }
        let canSmall = s.coins >= small
        o.append(opt(canSmall ? lz("💍 简简单单办") : lz("💍 领个证就好"), canSmall ? "-\(fmt(small))💰 · ❤️+12" : lz("不花钱 · ❤️+8"),
                     lz("💍 你们成家了"), lz("两个人一起，日子才叫过日子。")) { [weak self] in
            guard let self = self else { return }
            if canSmall { self.payOut(small, lz("💒 婚礼")) }
            self.s.perks.append("married")
            self.adjHappy(canSmall ? 12 : 8)
            self.diary(lz("💍 成家了"))
        })
        o.append(opt(lzk("🧍 先一个人过"), lz("开销少，自由多"), lz("🧍 你决定先一个人过"), lz("一个人，也可以过得很好。")) { [weak self] in
            self?.diary(lz("30 岁，决定先一个人过"))
        })
        return Choice(icon: "💒", title: lzk("🌳 三十而立"),
                      body: lz("你 30 岁了，进入中年。阿妈说该成个家了，你心里也有一个人。\n")
                          + lz("成了家有人陪着（幸福长期 +6），但养家开销也更多：中年每小时多付生活费的 40%（单身 15%）。"), options: o)
    }

    func agingCard() -> Choice {
        let fee = 2 * lvK
        return Choice(icon: "🌅", title: lzk("🍂 五十知天命"),
                      body: lz("你 50 岁了，进入老年。腰开始疼，剪羊毛也没以前快了（剪毛收入 −20%），还多了一项医疗开销。\n")
                          + lz("离 60 岁退休还有 10 年。退休那天的结局，就看这些年。医生建议每年体检：每小时 {0}💰，身体出问题的机会少一半。", fee),
                      options: [
                        opt(lzk("🩺 每年体检"), lz("每时 -{0}💰", fee), lz("🩺 你在医院办了体检卡"), lz("花在健康上的钱，最不该省。")) { [weak self] in
                            self?.s.perks.append("checkup")
                            self?.diary(lz("50 岁，开始每年体检"))
                        },
                        opt(lzk("🍶 身体好着呢"), lz("省下体检钱"), lz("🍶 你说自己身体好着呢"), "") { [weak self] in
                            self?.diary(lz("50 岁，不肯去体检"))
                        },
                      ])
    }

    func fastTrackCard() -> Choice {
        var body = lz("被动收入 {0}/时 已经超过了开销 {1}/时：不剪毛、不卖羊，日子也过得下去。\n", rateStr(passivePerHour), rateStr(expensePerHour))
        if let d = dreamDef {
            body += lz("从现在起，你可以去实现人生梦想了：{0}{1}，要 {2}💰。", d.icon, d.name, fmt(d.cost))
        } else {
            body += lz("从现在起，你可以去实现人生梦想了。还没选梦想？去梦想页选一个。")
        }
        body += lz("\n小心：被动收入掉到开销的 90% 以下，就会掉回放羊圈。")
        return Choice(icon: "🚀", title: lzk("走上快车道"), body: body, options: [
            opt(lzk("🌟 去梦想页"), lz("看看还差什么"), lz("🌟 梦想页打开了"), lz("被动收入超过开销的那天，你才真正自由。")) { [weak self] in self?.onOpenDream?() },
            opt(lzk("🐑 接着放羊"), lz("不着急"), lz("🐑 你接着放羊，心里踏实多了"), lz("被动收入超过开销的那天，你才真正自由。")),
        ])
    }

    func dreamDoneCard(_ d: DreamDef) -> Choice {
        Choice(icon: d.icon, title: lzk("梦想实现了，接下来呢？"),
               body: lz("「{0}」实现了。你 {1} 岁，离 60 岁退休还有 {2} 年。\n", d.name, age, yearsToRetire)
                   + lz("可以就此退休，看看这一生的结局；也可以接着放羊，把幸福和声望再往上提一提，结局会更好。"),
               options: [
                opt(lzk("🏁 就此退休"), lz("回顾这一生"), lz("🏁 你决定退休了"), lz("知道什么时候停下，也是一种智慧。")) { [weak self] in
                    self?.retire(early: true)
                },
                opt(lzk("🐑 接着放羊"), lz("日子还长"), lz("🐑 你接着放羊"), lz("日子还长，慢慢过。")),
               ])
    }

    func retireCard(_ e: Ending, _ rec: LifeRecord) -> Choice {
        var body = "\(e.icon) \(e.text)\n"
            + lz("💰 净资产 {0} · 最高 {1} · ❤️ {2} · ⭐ {3}\n", fmt(rec.wealth), fmt(rec.peak), rec.happy, rec.rep)
            + lz("🌟 梦想：{0} · 💥 破产 {1} 次 · 💡 收集感悟 {2} 条", rec.dream.isEmpty ? lz("没有实现") : lzShow(rec.dream), rec.bankrupt, rec.insights)
        let m = memorable()
        if !m.isEmpty { body += lz("\n难忘的时刻：") + m.joined(separator: lz("；")) }
        if !s.catLog.isEmpty { body += lz("\n⚡ 扛过的大劫 {0} 场：", s.catLog.count) + s.catLog.suffix(4).map(lzShow).joined(separator: lz("；")) }
        return Choice(icon: "🏁", title: lzk("{0} 岁退休 · {1}", rec.age, e.title), body: body, options: [
            opt(lzk("🔄 开始新的一生"), lz("18 岁重新来过 · 感悟保留"), lz("🔄 新的一生"), e.insight) { [weak self] in self?.offerLegacy() },
            opt(lzk("🌅 安享晚年"), lz("继续看着羊群"), lz("🌅 你坐在门口，看着羊群吃草"), e.insight),
            opt(lzk("📤 晒一晒这一生"), lz("分享到 X / 微信"), lz("📤 分享卡做好了"), e.insight) { [weak self] in
                guard let self = self else { return }
                self.queueChoice(self.shareChoice(), after: 0.8)
            },
        ])
    }

    func buildStageCard(_ id: String) -> Choice? {
        guard s.stageIntro else { return nil }
        switch id {
        case "health":
            guard stage == .old else { return nil }
            if s.perks.contains("checkup") && Bool.random() { return nil }
            let cost = 120 * lvK
            let cheap = round10(cost / 5)
            return mk(lz("🎴 健康"), "🩺", lz("身体出问题了"),
                      lz("最近总是胸口闷，医生说心脏不太好。做个手术要 {0}💰，一次治好。\n也可以先吃药调养，只要 {1}💰，但病情可能加重。", fmt(cost), fmt(cheap)),
                      [opt(lzk("🏥 做手术"), "-\(fmt(cost))💰 · ❤️ -3", lz("🏥 手术很顺利，你在病床上躺了一周"), lz("花在健康上的钱，最不该省。")) { [weak self] in
                          self?.payOut(cost, lz("🏥 医药费"))
                          self?.adjHappy(-3)
                      },
                       opt(lzk("🌿 吃药调养"), lz("-{0}💰 · 有风险", fmt(cheap)), lz("🌿 你拿了药回家"), "") { [weak self] in
                          self?.payOut(cheap, lz("🏥 医药费"))
                          self?.later("health", 1800, cost)
                      }])
        case "study":
            guard stage == .youth, !s.perks.contains("study") else { return nil }
            let cost = 80 * lvK
            guard s.coins >= cost else { return nil }
            return mk(lz("🎴 成长"), "📚", lz("镇上的夜校"),
                      lz("镇上开了夜校，教记账、谈生意、管产业。学费 {0}💰，每周三个晚上，要上一整年。\n学完以后，产业收益永久 +10%。只是这一年会累一些。", fmt(cost)),
                      [opt(lzk("📚 报名"), "-\(fmt(cost))💰 · ❤️ -3", lz("📚 你成了夜校里年纪最小的学生"), lz("年轻时最好的投资，是投资自己。")) { [weak self] in
                          guard let self = self else { return }
                          self.payOut(cost, lz("📚 学费"))
                          self.adjHappy(-3)
                          self.s.perks.append("study")
                          self.diary(lz("上夜校学经营：产业收益 +10%"))
                      },
                       opt(lzk("🙅 没空"), lz("放羊要紧"), lz("🙅 你说放羊要紧"), "")])
        default:
            return buildExtraCard(id)
        }
    }

    func resolveStage(_ p: Pending) {
        guard p.kind == "health" else { resolveExtra(p); return }
        if Double.random(in: 0...1) < 0.5 {
            payOut(p.a * 2, lz("🏥 医药费"))
            adjHappy(-15)
            reveal(lz("病情加重住进了医院，花了 {0}💰", fmt(p.a * 2)), lz("小病拖成大病，最贵。"), good: false)
        } else {
            reveal(lz("调养得不错，身体慢慢好起来了"), lz("这次运气好，体检还是要做。"), good: true)
        }
    }

    var stageRulesText: String {
        var lines = [
            lz("游戏开着每 1 小时 = 人生 1 年。18 岁开始，60 岁退休，一生大约 42 小时（一周的工作日）。现在 {0} 岁，{1}{2}，离退休 {3} 年。", age, stage.icon, stage.name, yearsToRetire),
        ]
        for st in [Stage.youth, .middle, .old] { lines.append(lz("• {0} {1}（{2}）：{3}", st.icon, st.name, st.range, st.effect)) }
        lines.append(lz("• 30 岁「三十而立」可以成家：幸福长期 +6，但养家开销更多；50 岁「五十知天命」可以选择每年体检"))
        lines.append(lz("• 🚀 快车道：被动收入 ≥ 支出就走上快车道；掉到 90% 以下会掉回放羊圈"))
        lines.append(lz("• 🌟 人生梦想：6 个梦想选 1 个，在快车道上攒够钱、满足条件才能实现。实现后可以提前退休，也可以接着过"))
        lines.append(lz("• 🏁 结局：传说牧神（实现梦想且幸福 ≥60）· 赌徒（破产 ≥2 次）· 慈善家（声望 ≥85）· 富而孤独的羊王（财富 ≥{0}、幸福 <40）· 追梦人 · 自由的老牧人 · 知足常乐（幸福 ≥70）· 平凡的放羊人", fmt(levels[6].need)))
        lines.append(lz("• 退休后可以开始新的一生：先留一条 🏮 家训（勤俭持家 +300💰 · 诚信为本 声望 50 起 · 耕读传家 产业 +10%），等级、羊、钱、房产都从头来，感悟和过去的人生记录会保留"))
        return lines.joined(separator: "\n")
    }
}

// MARK: - 财富庄园窗口：🌟 梦想页
extension WealthView {
    func handleDreamClick(_ g: Game, _ p: NSPoint) -> Bool {
        guard tab == 7, let h = dreamHits.first(where: { $0.0.contains(p) }) else { return false }
        if h.1.hasPrefix("do:"), let d = Dreams.def(String(h.1.dropFirst(3))) {
            let why = g.dreamRiskReasons(d)
            if !why.isEmpty && !(pendingSell == h.1 && Date().timeIntervalSince(pendingSellAt) < 8) {
                pendingSell = h.1
                pendingSellAt = Date()
                g.banner(lz("⚠️ 实现梦想前想一想：\n") + why.joined(separator: "\n") + lz("\n想好了就再点一次"), 7)
                g.sfx("Tink", 0.2)
                return true
            }
        }
        if (h.1 == "retire" || h.1 == "restart") && !(pendingSell == h.1 && Date().timeIntervalSince(pendingSellAt) < 3) {
            pendingSell = h.1
            pendingSellAt = Date()
            g.sfx("Tink", 0.2)
            return true
        }
        pendingSell = ""
        g.dreamAction(h.1)
        return true
    }

    func drawDream(_ g: Game, _ r: NSRect, t: CGFloat) {
        dreamHits = []
        let topH: CGFloat = 96
        drawTimeline(g, NSRect(x: r.minX, y: r.maxY - topH, width: r.width, height: topH))
        let below = r.maxY - topH - 12
        let gap: CGFloat = 14
        let lw = (r.width - gap) * 0.56
        let rx = r.minX + lw + gap, rw = r.width - lw - gap
        let fh = (below - r.minY - 12) * 0.4
        drawDreamList(g, NSRect(x: r.minX, y: r.minY, width: lw, height: below - r.minY))
        drawFastTrack(g, NSRect(x: rx, y: below - fh, width: rw, height: fh))
        drawEnding(g, NSRect(x: rx, y: r.minY, width: rw, height: below - fh - 12 - r.minY))
        drawToast(g)
    }

    func drawTimeline(_ g: Game, _ r: NSRect) {
        card(r, lz("⏳ 人生进度 · {0} 岁 · {1}{2}", g.age, g.stage.icon, g.stage.name) + (g.s.retired ? lz(" · 已退休") : lz(" · 离退休 {0} 年", g.yearsToRetire)))
        let bar = NSRect(x: r.minX + 24, y: r.minY + 38, width: r.width - 48, height: 12)
        func xAt(_ a: Int) -> CGFloat { bar.minX + bar.width * CGFloat(min(42, max(0, a - 18))) / 42 }
        let segs: [(Int, Int, NSColor)] = [(18, 30, rgb(0.45, 0.8, 0.35)), (30, 50, rgb(0.95, 0.72, 0.25)), (50, 60, rgb(0.75, 0.5, 0.9))]
        for (k, sg) in segs.enumerated() {
            let sr = NSRect(x: xAt(sg.0), y: bar.minY, width: xAt(sg.1) - xAt(sg.0), height: bar.height)
            let past = g.age >= sg.1
            sg.2.withAlphaComponent(past ? 0.95 : 0.4).setFill()
            NSBezierPath(roundedRect: sr.insetBy(dx: 1, dy: 0), xRadius: 6, yRadius: 6).fill()
            if g.age >= sg.0 && g.age < sg.1 {
                let done = NSRect(x: sr.minX, y: sr.minY, width: xAt(g.age) - sr.minX, height: sr.height)
                sg.2.setFill()
                NSBezierPath(roundedRect: done.insetBy(dx: 1, dy: 0), xRadius: 6, yRadius: 6).fill()
            }
            let st = Stage(rawValue: k) ?? .youth
            drawText("\(st.icon) \(st.name)", center: NSPoint(x: (xAt(sg.0) + xAt(sg.1)) / 2, y: bar.maxY + 9), size: 10,
                     color: NSColor(white: 1, alpha: 0.75), weight: .bold)
        }
        for a in [18, 30, 50, 60] {
            drawText(a == 60 ? "60 🏁" : "\(a)", center: NSPoint(x: xAt(a), y: bar.minY - 9), size: 9.5,
                     color: NSColor(white: 1, alpha: 0.55), weight: .semibold)
        }
        let mx = xAt(g.age)
        gold.setFill()
        let tri = NSBezierPath()
        tri.move(to: NSPoint(x: mx, y: bar.maxY + 1))
        tri.line(to: NSPoint(x: mx - 6, y: bar.maxY + 11))
        tri.line(to: NSPoint(x: mx + 6, y: bar.maxY + 11))
        tri.close()
        tri.fill()
        NSColor.white.setFill()
        NSRect(x: mx - 1, y: bar.minY - 2, width: 2, height: bar.height + 4).fill()
        txt(g.stage.effect, r.minX + 14, r.minY + 8, 10.5, NSColor(white: 1, alpha: 0.65), weight: .semibold)
    }

    func drawDreamList(_ g: Game, _ r: NSRect) {
        card(r, lz("🌟 人生梦想 · 走上快车道后才能实现"))
        let cols = 2, rows = 3
        let gap: CGFloat = 8
        let top = r.maxY - 32, bottom = r.minY + 8
        let cw = (r.width - 20 - gap) / CGFloat(cols)
        let ch = (top - bottom - gap * CGFloat(rows - 1)) / CGFloat(rows)
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.58, 0.48)
        for (k, d) in Dreams.all.enumerated() {
            let cell = NSRect(x: r.minX + 10 + CGFloat(k % cols) * (cw + gap), y: top - CGFloat(k / cols + 1) * ch - CGFloat(k / cols) * gap,
                              width: cw, height: ch)
            let chosen = g.s.dream == d.id
            let done = g.s.dreamDone == d.id
            let p = NSBezierPath(roundedRect: cell, xRadius: 10, yRadius: 10)
            if chosen || done {
                NSGradient(colors: [rgb(0.45, 0.32, 0.1, 0.92), rgb(0.25, 0.16, 0.05, 0.92)])?.draw(in: p, angle: -90)
            } else {
                NSColor(white: 1, alpha: 0.05).setFill()
                p.fill()
            }
            (chosen || done ? gold : gold.withAlphaComponent(0.25)).setStroke()
            p.lineWidth = chosen ? 1.8 : 1
            p.stroke()
            drawEmoji(d.icon, at: NSPoint(x: cell.minX + 18, y: cell.maxY - 17), size: 20, flip: false)
            txt(d.name, cell.minX + 34, cell.maxY - 23, 12, .white, weight: .heavy)
            txt(fmt(d.cost) + "💰", cell.maxX - 10, cell.maxY - 23, 11, gold, weight: .bold, right: true)
            txt(d.desc, cell.minX + 10, cell.maxY - 40, 9.5, NSColor(white: 1, alpha: 0.55), weight: .semibold)
            var y = cell.maxY - 56
            var x = cell.minX + 10
            for req in g.dreamReqs(d) where req.0.hasPrefix("🚀") == false || chosen {
                let s = (req.1 ? "✓" : "✗") + req.0
                let w = (s as NSString).size(withAttributes: [.font: gameFont(9.5, .semibold)]).width + 8
                if x + w > cell.maxX - 6 {
                    x = cell.minX + 10
                    y -= 13
                }
                if y < cell.minY + 28 { break }
                txt(s, x, y, 9.5, req.1 ? green : red, weight: .semibold)
                x += w
            }
            let br = NSRect(x: cell.minX + 8, y: cell.minY + 6, width: cell.width - 16, height: 22)
            if done {
                bizButton(br, lz("✨ 已实现"), enabled: false, style: 0)
            } else if !g.s.dreamDone.isEmpty {
                bizButton(br, lz("这一生已经实现了一个梦想"), enabled: false, style: 1)
            } else if chosen {
                let can = g.canAchieve(d)
                let key = "do:\(d.id)"
                let pend = can && pendingSell == key && Date().timeIntervalSince(pendingSellAt) < 8
                bizButton(br, pend ? lz("⚠️ 再点一次：仍要实现") : (can ? lz("🌟 实现梦想 -{0}", fmt(d.cost)) : lz("条件还不够")), enabled: can, style: pend ? 2 : 0)
                if can { dreamHits.append((br, "do:\(d.id)")) }
            } else {
                bizButton(br, lz("选这个梦想"), enabled: true, style: 1)
                dreamHits.append((br, "pick:\(d.id)"))
            }
        }
    }

    func drawFastTrack(_ g: Game, _ r: NSRect) {
        let on = g.s.fastTrack
        card(r, on ? lz("🚀 快车道 · 已跳出放羊圈") : lz("🐑 放羊圈 · 还在靠干活过日子"))
        let x = r.minX + 14, right = r.maxX - 14, w = right - x
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.58, 0.48), amber = rgb(1, 0.72, 0.35)
        let muted = NSColor(white: 1, alpha: 0.55)

        // 一行「标签 …… 数值」：标签靠左（浅色），数值靠右（亮色），中间留白
        func row(_ label: String, _ value: String, y: CGFloat, from lx: CGFloat, color: NSColor, size: CGFloat = 11) {
            let lf = gameFont(10.5, .semibold)
            let lw = ceil(GameIcons.textSize(label, with: [.font: lf]).width)
            GameIcons.drawText(label, at: NSPoint(x: lx, y: y), with: [.font: lf, .foregroundColor: muted])
            hudText(value, x: right, y: y, maxW: right - lx - lw - 10, size: size, color: color, right: true,
                    minScale: 0.75) { gameMono($0, .bold) }
        }

        // ① 大号百分比 + 右边两行：被动收入 / 支出（数值右对齐，位置跟着百分比的实际宽度走）
        let pct = Int((g.freedom * 100).rounded())
        let pf = gameMono(28, .heavy)
        let pctS = "\(pct)%"
        let pw = ceil(GameIcons.textSize(pctS, with: [.font: pf]).width)
        let heroMid = r.maxY - 58
        GameIcons.drawText(pctS, at: NSPoint(x: x, y: heroMid + pf.descender - pf.capHeight / 2),   // 数字的视觉中线对准 heroMid
                           with: [.font: pf, .foregroundColor: on ? rgb(0.5, 0.85, 1) : NSColor(white: 1, alpha: 0.85)])
        let cx = x + pw + 16
        row(lz("被动收入"), lz("+{0}/时", rateStr(g.passivePerHour)), y: heroMid + 2, from: cx, color: green)
        row(lz("支出"), lz("-{0}/时", rateStr(g.expensePerHour)), y: heroMid - 16, from: cx, color: red)

        // ② 财务自由进度条
        lifeMeter(NSRect(x: x, y: r.maxY - 90, width: w, height: 10), min(100, g.freedom * 100), rgb(0.45, 0.88, 1), rgb(0.2, 0.55, 0.95))

        // ③ 衰退压力测试 / 现金流：和上面一样的「标签 …… 数值」两行，中间一条细分隔线
        var y = r.maxY - 104
        NSColor(white: 1, alpha: 0.08).setFill()
        NSRect(x: x, y: y, width: w, height: 1).fill()
        y -= 18
        let sf = g.stressFreedom
        let ok = sf >= 1
        let ep = g.s.econPhase
        row(lz("📉 衰退压力测试"), lz("自由 {0}%", Int((sf * 100).rounded())) + " · " + lz("被动 +{0}/时", rateStr(g.stressPassivePerHour)),
            y: y, from: x, color: ok ? green : amber, size: 10.5)
        y -= 17
        row(lz("🛡 现金流"), g.stabilityLabel + " · " + lz("高风险 {0}%", Int((g.volatileShare * 100).rounded()))
                + " · " + Econ.phaseIcon(ep) + " " + Econ.phaseName(ep),
            y: y, from: x, color: NSColor(white: 1, alpha: 0.8), size: 10.5)

        // ④ 一句建议：放得下才画
        let note: String
        if on && g.s.ftGrace > 0 {
            note = lz("⏳ 快车道告急：{0} 分钟内被动收入回到 95% 才能保住", Int(ceil(g.s.ftGrace / 60)))
        } else if on {
            note = ok ? lz("经济不好也撑得住：可以放心去实现梦想") : lz("现在的自由靠好行情撑着：实现梦想前，先多配些稳的产业或多留现金")
        } else {
            note = lz("还差 {0}/时 被动收入：买产业、把房子租出去、降低开销", rateStr(max(0, g.expensePerHour - g.passivePerHour)))
        }
        y -= 8
        if y - (r.minY + 8) >= 14 {
            para(note, NSRect(x: x, y: r.minY + 8, width: w, height: y - (r.minY + 8)), 10.5,
                 g.s.ftGrace > 0 ? amber : NSColor(white: 1, alpha: 0.6))
        }
    }

    func drawEnding(_ g: Game, _ r: NSRect) {
        let e = g.ending()
        card(r, g.s.retired ? lz("🏁 这一生的结局") : lz("🏁 如果现在退休"))
        let x = r.minX + 14
        drawEmoji(e.icon, at: NSPoint(x: x + 16, y: r.maxY - 52), size: 28, flip: false)
        txt(e.title, x + 40, r.maxY - 60, 16, gold, weight: .heavy)
        var y = r.maxY - 76
        para(e.text, NSRect(x: x, y: y - 34, width: r.width - 28, height: 36), 10.5, NSColor(white: 1, alpha: 0.75))
        y -= 52
        if !g.endingHint.isEmpty {
            para("💡 " + g.endingHint, NSRect(x: x, y: y - 22, width: r.width - 28, height: 30), 10.5, rgb(1, 0.82, 0.45), weight: .semibold)
            y -= 36
        }
        if !g.s.lives.isEmpty {
            txt(lz("过去的人生"), x, y, 10.5, NSColor(white: 1, alpha: 0.5), weight: .bold)
            y -= 16
            let start = max(0, g.s.lives.count - 3)
            for (k, l) in g.s.lives.suffix(3).enumerated() {
                if y < r.minY + 38 { break }
                txt(lz("第 {0} 世 · {1} {2} · {3} 岁 · {4}💰", start + k + 1, l.icon, lzShow(l.title), l.age, fmt(l.wealth)), x, y, 10.5,
                    NSColor(white: 1, alpha: 0.75), weight: .semibold)
                y -= 15
            }
        }
        let br = NSRect(x: x, y: r.minY + 8, width: r.width - 28, height: 24)
        let action = g.s.retired ? "restart" : "retire"
        let confirming = pendingSell == action && Date().timeIntervalSince(pendingSellAt) < 3
        if g.s.retired {
            bizButton(br, confirming ? lz("再点一次：开始新的一生") : lz("🔄 开始新的一生（感悟保留）"), enabled: true, style: confirming ? 2 : 0)
            dreamHits.append((br, action))
        } else if !g.s.dreamDone.isEmpty {
            bizButton(br, confirming ? lz("再点一次：确认退休") : lz("🏁 提前退休，回顾这一生"), enabled: true, style: confirming ? 2 : 1)
            dreamHits.append((br, action))
        }
    }
}
