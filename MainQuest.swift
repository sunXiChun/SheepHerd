// 放羊 · 人生主线：从放羊娃到财务自由
// 8 章 16 步，一步一个明确目标 · 左上角 🎯 主线随时告诉你下一步 · 每章完成有一段故事 · 主线进度也会提前解锁新玩法
import Cocoa

struct MQStep {
    let id: String
    let chapter: Int
    let title: String
    let hint: String
    let reward: Int
    let action: String
    let check: (Game) -> Bool
    let progress: ((Game) -> (Double, Double))?
}

struct MQChapter {
    let icon: String
    let name: String
    let open: String
    let done: String
    let insight: String
}

enum MQ {
    static let tutorialVersion = 2
    static let chapters: [MQChapter] = [
        MQChapter(icon: "🐑", name: lz("放羊娃"),
                  open: lz("18 岁，阿爸把三只羊交到你手里：「先学会放羊，再谈别的。」"),
                  done: lz("你学会了放羊。可你很快发现：剪一次毛、卖一只羊，都是拿时间换钱——一停手，钱就停了。"),
                  insight: lz("用时间换钱，一停手就没了。")),
        MQChapter(icon: "💰", name: lz("第一桶金"),
                  open: lz("草原上的老人说：手里有粮，心里不慌。先攒下第一桶金，再想想这辈子要走到哪里。"),
                  done: lz("第一桶金压在箱底，你也有了想去的地方。可光靠剪毛，剪到老也走不到。"),
                  insight: lz("有了目标，赚钱才有方向。")),
        MQChapter(icon: "🏪", name: lz("让钱干活"),
                  open: lz("老牧民巴图说：「光靠两只手不行，得有东西替你干活。」"),
                  done: lz("作坊的机器转起来了——这是你的第一份资产，睡觉的时候它也在替你赚钱。"),
                  insight: lz("资产，就是睡觉时也替你赚钱的东西。")),
        MQChapter(icon: "📈", name: lz("被动收入"),
                  open: lz("每小时自己进账的钱，才是真正属于你的收入。"),
                  done: lz("就算你一整天不剪毛，账上的钱也在一点点变多。"),
                  insight: lz("被动收入是自由的种子。")),
        MQChapter(icon: "🏠", name: lz("安家立业"),
                  open: lz("羊群大了，日子也该安顿下来。买房是安家，也是一道选择题：自己住，还是租出去？"),
                  done: lz("你有了自己的房子。花出去的钱，有的会回来，有的不会。"),
                  insight: lz("同一套房子，出租是资产，自住是负债。")),
        MQChapter(icon: "🚀", name: lz("快车道"),
                  open: lz("被动收入超过开销的那天，你就跳出了放羊圈。"),
                  done: lz("你终于不用再为下一笔账单发愁了。"),
                  insight: lz("被动收入超过开销的那天，你才真正自由。")),
        MQChapter(icon: "🌟", name: lz("人生梦想"),
                  open: lz("自由之后，你要用它去做什么？"),
                  done: lz("梦想实现了。那一刻，你想起了 18 岁时的那三只羊。"),
                  insight: lz("梦想不是买来的，是一路走过来的。")),
        MQChapter(icon: "🏁", name: lz("圆满"),
                  open: lz("60 岁，或者梦想实现以后，回头看看这一生。"),
                  done: lz("这一生走完了。下一世，你想换一种活法吗？"),
                  insight: lz("人生是一连串的选择。")),
    ]

    static let version = 2

    static func lvTitle(_ k: Int) -> String { lz("财富达到 {0}，升到 Lv{1}「{2}」", fmt(levels[k].need), k + 1, levels[k].name) }
    static func lvStep(_ k: Int, _ chapter: Int, _ reward: Int, _ hint: String) -> MQStep {
        MQStep(id: "lv\(k + 1)", chapter: chapter, title: lvTitle(k), hint: hint, reward: reward, action: "",
               check: { $0.levelIndex >= k }, progress: { (Double($0.wealth), Double(levels[k].need)) })
    }
    static func freeStep(_ pct: Int, _ chapter: Int, _ reward: Int, _ hint: String, title: String? = nil) -> MQStep {
        MQStep(id: "free\(pct)", chapter: chapter, title: title ?? lz("财务自由达到 {0}%", pct), hint: hint, reward: reward, action: "biz",
               check: { g in Int((g.freedom * 100).rounded(.down)) >= pct || (pct >= 100 && g.s.fastTrack) },
               progress: { ($0.freedom * 100, Double(pct)) })
    }

    /// 每一步的位置按模拟出来的人生节奏排：普通玩家（半小时看一眼牧场）大约在括号里的年纪走到
    static let steps: [MQStep] = [
        // 第 1 章 放羊娃（18 岁，前十几分钟）
        MQStep(id: "pet", chapter: 0, title: lzk("摸摸一只羊"), hint: lz("点草原上的任意一只羊"), reward: 10, action: "",
               check: { $0.s.questsDone.contains("pet") }, progress: nil),
        MQStep(id: "shear", chapter: 0, title: lzk("剪一次羊毛"),
               hint: lz("毛茸茸的大羊头上有 ✂️，点它，或按右下角 ✂️ 剪毛"), reward: 10, action: "",
               check: { $0.s.questsDone.contains("shear") || $0.s.totalEarned >= 600 }, progress: nil),
        MQStep(id: "buy", chapter: 0, title: lzk("买一只小羊"), hint: lz("右下角 🐣 买小羊；羊价低的时候买更划算"), reward: 10, action: "",
               check: { $0.s.questsDone.contains("buy") }, progress: nil),
        MQStep(id: "sell", chapter: 0, title: lzk("卖掉一只大羊"), hint: lz("右下角 💰 卖大羊，或右键一只大羊单独卖"), reward: 15, action: "",
               check: { $0.s.questsDone.contains("sell") }, progress: nil),
        // 第 2 章 第一桶金（约 19 岁）
        MQ.lvStep(1, 1, 20, lz("财富 = 现金 + 羊 + 产业 + 房车 − 负债。小羊长大、羊群变多，财富就涨")),
        MQStep(id: "cash200", chapter: 1, title: lzk("攒下 200💰 现金"),
               hint: lz("剪毛、卖羊、抓蝴蝶老鼠、捡草地上的 🍀；集市开张时卖价 ×1.5"), reward: 30, action: "",
               check: { $0.s.coins >= 200 || $0.s.totalEarned >= 700 }, progress: { (Double($0.s.coins), 200) }),
        MQStep(id: "pickdream", chapter: 1, title: lzk("选一个人生梦想"),
               hint: lz("点「去做」打开梦想页选一个：它是这一生的终点，主线最后就是去实现它"), reward: 20, action: "dream",
               check: { !$0.s.dream.isEmpty || !$0.s.dreamDone.isEmpty }, progress: nil),
        // 第 3 章 让钱干活（约 20–22 岁）
        MQStep(id: "biz1", chapter: 2, title: lzk("买下第一个产业"), hint: "", reward: 60, action: "biz",
               check: { $0.ownedBizCount >= 1 || $0.s.shares > 0 }, progress: { (Double($0.s.coins), Double(Biz.all[0].price)) }),
        MQ.lvStep(2, 2, 60, lz("羊群上限 12 只：让羊长满，卖掉养肥的大羊")),
        // 第 4 章 被动收入（约 24–26 岁）
        MQ.lvStep(3, 3, 80, lz("Lv3 可以承包草场多养羊；产业也算财富")),
        MQStep(id: "passive30", chapter: 3, title: lzk("被动收入达到每小时 30💰"), hint: "", reward: 100, action: "biz",
               check: { $0.passivePerHour >= 30 }, progress: { ($0.passivePerHour, 30) }),
        // 第 5 章 安家立业（约 26–28 岁）
        MQ.freeStep(25, 4, 120, lz("财务自由 = 被动收入 ÷ 支出")),
        MQStep(id: "house", chapter: 4, title: lzk("买下一套房子"),
               hint: lz("❤️ 人生页：房子自住省房租，租出去收租金——同一套房子，用法不同，性质就不同"), reward: 100, action: "life",
               check: { g in g.s.homesOwned.contains { $0 > 0 } }, progress: nil),
        MQ.freeStep(50, 4, 200, lz("产业升级收益更高；借信用社的钱买产业，回报要高过利息才划算")),
        // 第 6 章 快车道（约 30–40 岁）
        MQ.lvStep(4, 5, 200, lz("Lv5 解锁 🏷 羊绒品牌（还要声望 40）")),
        MQ.freeStep(75, 5, 300, lz("物价每年都在涨，被动收入要跑得比开销快")),
        MQ.lvStep(5, 5, 300, lz("羊群越大越值钱；股票和房子也算财富")),
        MQ.freeStep(100, 5, 500, lz("被动收入 ≥ 支出就跳出放羊圈"), title: lzk("被动收入超过支出，走上 🚀 快车道")),
        // 第 7 章 人生梦想（约 40–52 岁）
        MQStep(id: "dreamhalf", chapter: 6, title: lzk("为梦想攒下一半的钱"), hint: "", reward: 300, action: "dream",
               check: { g in !g.s.dreamDone.isEmpty || (g.dreamDef.map { g.s.coins * 2 >= $0.cost } ?? false) },
               progress: { g in g.dreamDef.map { (Double(g.s.coins), Double($0.cost) / 2) } ?? (0, 0) }),
        MQStep(id: "dreamreq", chapter: 6, title: lzk("满足梦想的其他条件"), hint: "", reward: 300, action: "dream",
               check: { g in !g.s.dreamDone.isEmpty || (g.dreamDef.map { d in g.dreamReqs(d).filter { !$0.0.hasPrefix("💰") }.allSatisfy { $0.1 } } ?? false) },
               progress: { g in
                   guard let d = g.dreamDef else { return (0, 0) }
                   let r = g.dreamReqs(d).filter { !$0.0.hasPrefix("💰") }
                   return (Double(r.filter { $0.1 }.count), Double(r.count))
               }),
        MQStep(id: "dream", chapter: 6, title: lzk("实现你的人生梦想"), hint: "", reward: 0, action: "dream",
               check: { !$0.s.dreamDone.isEmpty },
               progress: { g in g.dreamDef.map { (Double(g.s.coins), Double($0.cost)) } ?? (0, 0) }),
        // 第 8 章 圆满（60 岁，或者梦想实现以后）
        MQStep(id: "retire", chapter: 7, title: lzk("退休，看看这一生的结局"),
               hint: lz("60 岁自动退休；实现梦想后，也可以在梦想页提前退休"), reward: 0, action: "dream",
               check: { $0.s.retired }, progress: { (Double($0.age), Double(Stage.retireAge)) }),
    ]

    /// 改了名字的老步骤
    static let aliases: [String: String] = ["cash300": "cash200"]

    /// 新玩家：走到这一步时，对应的新玩法立刻解锁（不用再等时间）
    static let unlockAt: [Int: String] = [1: "cash200", 2: "biz1", 3: "lv3", 4: "lv4", 5: "passive30", 6: "free25", 7: "free50", 8: "lv5"]

    static func index(_ id: String) -> Int { steps.firstIndex { $0.id == id } ?? steps.count }
    static func firstIndex(of chapter: Int) -> Int { steps.firstIndex { $0.chapter == chapter } ?? 0 }
}

fileprivate func mqText(_ s: String, _ r: NSRect, _ font: NSFont, _ color: NSColor, align: NSTextAlignment = .left,
                        wrap: Bool = false) {
    let ps = NSMutableParagraphStyle()
    ps.alignment = align
    ps.lineBreakMode = wrap ? .byWordWrapping : .byTruncatingTail
    if wrap { ps.lineSpacing = 2 }
    gameAttributedText(s, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: ps]).draw(in: r)
}

extension Game {
    // MARK: 状态
    var mainIndex: Int { max(0, min(MQ.steps.count, s.mainStep)) }
    var mainCurrent: MQStep? { mainIndex < MQ.steps.count ? MQ.steps[mainIndex] : nil }
    var mainChapter: Int { mainCurrent?.chapter ?? MQ.chapters.count }
    var mainComplete: Bool { s.mainStep >= MQ.steps.count }
    var mainAnchor: (Double, Double) { (120, H - 82) }

    func chapterSteps(_ c: Int) -> [MQStep] { MQ.steps.filter { $0.chapter == c } }

    func mainUnlocks(_ k: Int) -> Bool {
        guard let id = MQ.unlockAt[k] else { return false }
        return s.mainStep >= MQ.index(id)
    }

    func mainHint(_ st: MQStep) -> String {
        switch st.id {
        case "biz1":
            return lz("右下角 🏪 产业：🧶 羊毛作坊 {0}💰 最便宜，买下后剪毛收入 ×{1}", Biz.all[0].price, rateStr(Biz.woolMult[1]))
        case "passive30":
            return lz("🧀 奶酪坊（Lv2）：4 只以上大羊就开工，每只大羊每小时 {0}💰；🏕 民宿（Lv3）更赚；Lv3 起还能买股票", rateStr(Biz.cheesePerSheep))
        case "shear" where currentSeason == .winter:
            return lz("冬天羊不长毛，等开春再剪")
        case "dreamhalf":
            if let d = dreamDef { return lz("{0} {1}要 {2}💰。快车道上被动收入够花了，剩下的钱都可以攒起来", d.icon, d.name, fmt(d.cost)) }
            return lz("先去梦想页选一个梦想")
        case "dreamreq":
            if let d = dreamDef {
                let miss = dreamReqs(d).filter { !$0.0.hasPrefix("💰") && !$0.1 }.map { $0.0 }
                if !miss.isEmpty { return lz("还差：") + miss.joined(separator: lz("、")) + lz("（梦想页里能看到全部条件）") }
            }
            return lz("梦想页里能看到全部条件")
        case "dream":
            if let d = dreamDef { return lz("{0} {1}：攒够 {2}💰，去梦想页点「实现梦想」", d.icon, d.name, fmt(d.cost)) }
            return lz("先去梦想页选一个梦想")
        default:
            break
        }
        guard st.id.hasPrefix("free"), expensePerHour > 0 else { return st.hint }
        // 财务自由卡住了：看看是开销太高，还是被动收入太少
        let house = livingCost + homeRentCost + propertyUpkeep
        let share = house / expensePerHour
        if homeIndex > 0 && share > 0.35 {
            return lz("住房开销占了支出的 {0}%：搬到便宜点的房子，或者把房子买下来不交房租，离自由会近很多", Int(share * 100))
        }
        if interestPerHour > expensePerHour * 0.2 {
            return lz("利息占了支出的 {0}%：先还掉一些贷款", Int(interestPerHour / expensePerHour * 100))
        }
        let left = Biz.all.filter { bizUnlocked($0) && bizLevel($0.id) < Biz.maxLevel }.count
        if left > 0 { return st.hint + lz("；你还有 {0} 个产业可以买或升级", left) }
        return st.hint
    }

    func mainProgressText(_ st: MQStep, _ cur: Double, _ tgt: Double) -> String {
        if st.id.hasPrefix("free") { return "\(Int(cur.rounded(.down)))% / \(Int(tgt))%" }
        if st.id == "dreamreq" { return lz("{0} / {1} 项", Int(cur), Int(tgt)) }
        if st.id == "passive30" { return lz("{0} / {1}/时", rateStr(cur), Int(tgt)) }
        if st.id == "retire" { return lz("{0} / {1} 岁", Int(cur), Int(tgt)) }
        return "\(fmt(Int(cur.rounded()))) / \(fmt(Int(tgt)))"
    }

    // MARK: 每帧
    func tickMain(_ dt: Double) {
        if s.mainStep < 0 {
            fastForwardMain()
            return
        }
        if s.mainVersion < MQ.version {
            migrateMain()
            return
        }
        mainTimer += dt
        guard mainTimer >= 0.5 else { return }
        mainTimer = 0
        guard let st = mainCurrent, st.check(self), Date().timeIntervalSince(bannerBorn) > bannerLife + 0.3 else { return }
        var batch: [MQStep] = []
        while let c = mainCurrent, c.check(self), batch.count < 8 {
            batch.append(c)
            s.mainDone.append(c.id)
            s.mainStep = mainIndex + 1
        }
        if batch.isEmpty { batch = [st] }
        finishBatch(batch)
    }

    /// 已经做到的步骤直接记成完成（不给奖励），主线从真正卡住的那一步开始
    func silentAdvance(from start: Int) -> Int {
        var i = start
        while i < MQ.steps.count, MQ.steps[i].check(self) {
            if !s.mainDone.contains(MQ.steps[i].id) { s.mainDone.append(MQ.steps[i].id) }
            i += 1
        }
        return i
    }

    /// 第一次有主线的老存档
    func fastForwardMain() {
        let veteran = !s.lives.isEmpty || s.titleLevel > 0 || s.totalEarned >= 300
        var i = 0
        if veteran {
            for st in MQ.steps where st.chapter == 0 { s.mainDone.append(st.id) }
            i = MQ.firstIndex(of: 1)
        }
        s.mainStep = silentAdvance(from: i)
        s.mainVersion = MQ.version
        mainFlashUntil = Date().addingTimeInterval(8)
        save()
    }

    /// 主线换了新节奏：按新步骤重新算你走到哪了
    func migrateMain() {
        let done = Set(s.mainDone.map { MQ.aliases[$0] ?? $0 })
        let start = MQ.steps.firstIndex { !done.contains($0.id) } ?? MQ.steps.count
        s.mainDone = MQ.steps.prefix(start).map { $0.id }
        s.mainStep = silentAdvance(from: start)
        s.mainVersion = MQ.version
        mainFlashUntil = Date().addingTimeInterval(8)
        let where_ = mainCurrent.map { lz("第 {0} 章 {1}{2} · {3}", $0.chapter + 1, MQ.chapters[$0.chapter].icon, MQ.chapters[$0.chapter].name, $0.title) } ?? lz("已经走完")
        banner(lz("📜 人生主线按新节奏重新排过了\n你现在在：{0}\n产业回报、羊毛、繁殖和物价也一起调过", where_), 7)
        diary(lz("📜 主线换成新节奏，现在在：") + where_)
        save()
    }

    func finishBatch(_ batch: [MQStep]) {
        guard let last = batch.last else { return }
        mainFlashUntil = Date().addingTimeInterval(4)
        let total = batch.reduce(0) { $0 + $1.reward }
        let (x, y) = mainAnchor
        if total > 0 {
            s.coins += total
            s.totalEarned += total
            recordIncome(total, Cat.bonus)
            float("🎯 +\(total)💰", x, y - 26, gold, 13)
            coinsFly(from: x, y, n: min(10, 4 + batch.count))
        }
        for st in batch { diary(lz("🎯 主线：") + st.title) }
        let rewardText = total > 0 ? " +\(total)💰" : ""
        let chapterDone = mainCurrent?.chapter != last.chapter
        let names = batch.count > 1 ? "\n" + batch.map { "✓ " + $0.title }.joined(separator: "\n") : ""
        if chapterDone {
            let c = MQ.chapters[last.chapter]
            let more = Set(batch.map { $0.chapter }).count > 1 ? lz("（一口气连过了好几章）") : ""
            banner(lz("📜 第 {0} 章完成：{1} {2}{3}{4}", last.chapter + 1, c.icon, c.name, rewardText, more) + names, batch.count > 1 ? 6 : 4)
            confetti()
            sfx("Hero", 0.45)
            if last.id != "retire" { queueChoice(chapterCard(last.chapter), after: batch.count > 1 ? 2 : 1.2) }
        } else if batch.count > 1 {
            banner(lz("✅ 主线一口气完成了 {0} 步{1}", batch.count, rewardText) + names + (mainCurrent.map { lz("\n下一步：{0}", $0.title) } ?? ""), 6)
            sfx("Purr", 0.4)
        } else {
            banner(lz("✅ 主线：{0}{1}", last.title, rewardText) + (mainCurrent.map { lz("\n下一步：{0}", $0.title) } ?? ""), 4)
            sfx("Purr", 0.4)
        }
        save()
    }

    func chapterCard(_ c: Int) -> Choice {
        let ch = MQ.chapters[c]
        var body = ch.done
        if c + 1 < MQ.chapters.count {
            let n = MQ.chapters[c + 1]
            body += lz("\n\n下一章：{0} {1}\n「{2}」", n.icon, n.name, n.open)
            if let st = mainCurrent { body += lz("\n🎯 第一步：{0}", st.title) }
        }
        return Choice(icon: ch.icon, title: lzk("第 {0} 章完成 · {1}", c + 1, ch.name), body: body, options: [
            opt(lzk("▶ 继续"), lz("去做下一步"), lz("▶ 新的一章开始了"), ch.insight),
            opt(lzk("📜 看人生主线"), lz("整条路怎么走"), lz("📜 人生主线打开了"), ch.insight) { [weak self] in self?.openMain() },
            opt(lzk("📤 晒一下"), lz("分享到 X / 微信"), lz("📤 分享卡做好了"), ch.insight) { [weak self] in
                guard let self = self else { return }
                self.queueChoice(self.shareChoice(), after: 0.8)
            },
        ])
    }

    // MARK: 操作
    func openMain() {
        guard !(aiControl && AIManager.shared.acting) else { return }
        mainOpen = true
        sfx("Tink", 0.2)
        onLevelChange?()
    }

    func closeMain() {
        mainOpen = false
        onLevelChange?()
    }

    func mainAction(_ a: String) {
        closeMain()
        switch a {
        case "biz": onOpenBiz?()
        case "dream": onOpenDream?()
        case "life": onOpenLife?()
        case "guide": startTutorial()
        default: break
        }
    }
}

// MARK: - 牧场：🎯 主线追踪条 · 📖 引导按钮 · 📜 主线面板
extension PastureView {
    func drawMainTracker(_ g: Game, t: CGFloat) {
        let H = bounds.height
        let r = NSRect(x: 10, y: H - 56 - 6 - HUD.trackerH, width: HUD.trackerW(bounds.width), height: HUD.trackerH)
        mainTrackerRect = r
        parchment(r, radius: 9)
        let flash = Date() < g.mainFlashUntil
        let ready = g.mainCurrent.map { $0.check(g) } ?? false
        if flash || ready {
            let p = wobblyPath(r.insetBy(dx: -2.5, dy: -2.5), radius: 11, amp: 0.5, seed: 5)
            gold.withAlphaComponent(0.55 + 0.4 * sin(t * 6)).setStroke()
            p.lineWidth = 2.5
            p.stroke()
        }
        let brown = PastureUI.ink
        guard let st = g.mainCurrent else {
            drawEmoji("🏁", at: NSPoint(x: r.minX + 16, y: r.maxY - 13), size: 13, flip: false)
            let (a, af, _) = hudFit(lz("这一生的主线走完了"), r.width - 42) { handFont($0) }
            mqText(a, NSRect(x: r.minX + 29, y: r.maxY - 22, width: r.width - 40, height: 18), af, brown)
            let (b, bf, _) = hudFit(lz("点开回顾，或开始新的一生"), r.width - 26, size: 10.5) { gameFont($0, .semibold) }
            mqText(b, NSRect(x: r.minX + 13, y: r.minY + 8, width: r.width - 26, height: 15), bf, PastureUI.mutedInk)
            return
        }
        let ch = MQ.chapters[st.chapter]
        let steps = g.chapterSteps(st.chapter)
        let k = steps.firstIndex { $0.id == st.id } ?? 0
        let pr = st.progress?(g)
        let hasBar = (pr?.1 ?? 0) > 0
        // 三行：① 章节图标 + 「第 N 章 · 名称」+ 右边步数小牌 ② 当前目标 ③ 进度条 + 百分比
        let padX: CGFloat = 11
        let row1 = r.maxY - 16                       // 第一行的中线
        drawEmoji(ch.icon, at: NSPoint(x: r.minX + padX + 7, y: row1), size: 14, flip: false)

        let stepS = "\(k + 1)/\(steps.count)"
        let sf = gameMono(9.5, .bold)
        let stepW = ceil((stepS as NSString).size(withAttributes: [.font: sf]).width) + 10
        let stepR = NSRect(x: r.maxX - padX - stepW, y: row1 - 7.5, width: stepW, height: 15)
        PastureUI.mutedInk.withAlphaComponent(0.13).setFill()
        NSBezierPath(roundedRect: stepR, xRadius: 7.5, yRadius: 7.5).fill()
        mqText(stepS, NSRect(x: stepR.minX, y: stepR.minY + 1.5, width: stepR.width, height: 13), sf,
               brown.withAlphaComponent(0.75), align: .center)

        let tx = r.minX + padX + 19
        let titleW = stepR.minX - 6 - tx
        let (ct, cf, _) = hudFit(lz("第{0}章 {1}{2}", st.chapter + 1, "", ch.name), titleW, size: 13) { handFont($0) }
        let th = cf.ascender - cf.descender
        mqText(ct, NSRect(x: tx, y: row1 - th / 2 - 1, width: titleW, height: th + 2), cf, brown)

        // 当前目标：实现梦想这一步，直接写出选的是哪个梦想
        var goal = st.title
        if st.id == "dream", let d = g.dreamDef { goal = d.icon + " " + d.name }
        let (dt, df, _) = hudFit((ready ? "✅ " : "") + goal, r.width - padX * 2, size: 10.5) { gameFont($0, .semibold) }
        let dh = df.ascender - df.descender
        let row2 = hasBar ? r.minY + 20 : r.minY + 13   // 第二行的中线
        mqText(dt, NSRect(x: r.minX + padX, y: row2 - dh / 2, width: r.width - padX * 2, height: dh + 2), df, PastureUI.mutedInk)

        if let pr = pr, pr.1 > 0 {
            let f = CGFloat(min(1, max(0, pr.0 / pr.1)))
            let pctS = "\(Int((f * 100).rounded()))%"
            let pf = gameMono(9, .bold)
            let pw = ceil((pctS as NSString).size(withAttributes: [.font: pf]).width)
            let bar = NSRect(x: r.minX + padX, y: r.minY + 7, width: r.width - padX * 2 - pw - 6, height: 4.5)
            PastureUI.mutedInk.withAlphaComponent(0.2).setFill()
            NSBezierPath(roundedRect: bar, xRadius: 2.25, yRadius: 2.25).fill()
            if f > 0 {
                let fr = NSRect(x: bar.minX, y: bar.minY, width: max(4.5, bar.width * f), height: bar.height)
                (ready ? PastureUI.fieldShadow : PastureUI.honey).setFill()
                NSBezierPath(roundedRect: fr, xRadius: 2.25, yRadius: 2.25).fill()
            }
            mqText(pctS, NSRect(x: bar.maxX + 4, y: bar.midY - 6.5, width: pw + 2, height: 12), pf,
                   brown.withAlphaComponent(0.7), align: .right)
        }
    }

    func drawGuideButton(_ g: Game, t: CGFloat) {
        let base = rulesBtnRect
        let r = bounds.width < 460
            ? NSRect(x: base.minX, y: base.minY - base.height - 4, width: base.width, height: base.height)
            : NSRect(x: base.minX - base.width - 4, y: base.minY, width: base.width, height: base.height)
        guideBtnRect = r
        iconButton("📖", in: r.insetBy(dx: 4, dy: 4), accent: PastureUI.cream,
                   hover: g.hoverPoint.map(r.contains) ?? false, active: g.tutorialStep != nil)
    }

    /// 返回 true 表示点击已被处理
    func handleMainClick(_ g: Game, _ p: NSPoint) -> Bool {
        if g.mainOpen {
            if let h = mainBtnRects.first(where: { $0.0.contains(p) }) {
                g.mainAction(h.1)
            } else if mainCloseRect.contains(p) || !mainCardRect.contains(p) {
                g.closeMain()
            }
            return true
        }
        if g.choice != nil && g.choiceOpen && !g.wolfActive && choiceCardRect.contains(p) { return false }
        if guideBtnRect.contains(p) {
            g.startTutorial()
            return true
        }
        if mainTrackerRect.contains(p) {
            g.openMain()
            return true
        }
        return false
    }

    func mainHoverTip(_ g: Game, _ hp: NSPoint) -> Bool {
        if mainTrackerRect.contains(hp) {
            let tip = g.mainCurrent.map { "🎯 " + g.mainHint($0) } ?? lz("🏁 这一生的主线走完了")
            pill(tip + lz(" · 点开看整条人生路"), fontSize: 10.5, anchor: NSPoint(x: mainTrackerRect.minX, y: mainTrackerRect.minY - 24),
                 centered: false)
            return true
        }
        if guideBtnRect.contains(hp) {
            pill(lz("📖 重看新手引导"), fontSize: 10.5, anchor: NSPoint(x: guideBtnRect.midX, y: guideBtnRect.minY - 22), centered: true)
            return true
        }
        return false
    }

    func drawMainQuest(_ g: Game, t: CGFloat) {
        mainBtnRects = []
        let W = bounds.width, H = bounds.height
        PastureUI.woodShadow.withAlphaComponent(0.42).setFill()
        bounds.fill(using: .sourceOver)
        let cw = min(760, W - 20), ch = H - 14
        let card = NSRect(x: (W - cw) / 2, y: 7, width: cw, height: ch)
        mainCardRect = card
        parchment(card, radius: 14)
        let ink = PastureUI.ink, dim = PastureUI.mutedInk
        let green = PastureUI.fieldShadow

        let ty = card.maxY - 30
        mqText(lz("📜 人生主线 · 从放羊娃到财务自由"), NSRect(x: card.minX + 14, y: ty, width: cw * 0.55, height: 22), handFont(16), ink)
        let dream = g.dreamDef.map { lz("终点：{0} {1}", $0.icon, $0.name) } ?? lz("终点：还没选梦想")
        mqText(dream, NSRect(x: card.minX + cw * 0.55, y: ty + 3, width: cw * 0.45 - 46, height: 16), gameFont(10.5, .bold), dim, align: .right)
        mainCloseRect = NSRect(x: card.maxX - 32, y: ty, width: 22, height: 22)
        overlayTab("✕", in: mainCloseRect, hover: g.hoverPoint.map(mainCloseRect.contains) ?? false, size: 12)
        overlayDivider(card, y: ty - 5)

        // 左边：8 章
        let top = ty - 10, bottom = card.minY + 10
        let lw = min(230, cw * 0.34)
        let n = MQ.chapters.count
        let rowH = min(24, (top - bottom) / CGFloat(n))
        let chapters = NSRect(x: card.minX + 12, y: top - CGFloat(n) * rowH, width: lw, height: CGFloat(n) * rowH)
        PastureUI.paperShadow.withAlphaComponent(0.56).setFill()
        NSBezierPath(roundedRect: chapters, xRadius: 8, yRadius: 8).fill()
        for (i, c) in MQ.chapters.enumerated() {
            let y = top - CGFloat(i + 1) * rowH
            let rr = NSRect(x: card.minX + 12, y: y + 1, width: lw, height: rowH - 2)
            let cur = i == g.mainChapter, done = i < g.mainChapter
            if cur {
                let p = NSBezierPath(roundedRect: rr.insetBy(dx: 3, dy: 0), xRadius: 6, yRadius: 6)
                PastureUI.honey.withAlphaComponent(0.65).setFill()
                p.fill()
            }
            let mark = done ? "✓" : (cur ? "▶" : "·")
            let col = done ? green : (cur ? ink : dim)
            let fs = min(11.5, rowH * 0.52)
            mqText(lz("{0} 第{1}章 {2} {3}", mark, i + 1, c.icon, c.name), NSRect(x: rr.minX + 6, y: rr.midY - fs * 0.68, width: rr.width - 10, height: fs * 1.4),
                   gameFont(fs, cur ? .heavy : .semibold), col)
        }

        // 右边：当前这一章
        let rx = card.minX + 12 + lw + 14, rw = card.maxX - 14 - rx
        let btnH: CGFloat = 26, btnY = bottom
        guard let st = g.mainCurrent else {
            mqText(lz("🏁 这一生的主线走完了"), NSRect(x: rx, y: top - 22, width: rw, height: 20), handFont(15), ink)
            mqText(lz("回顾这一生的结局，或者留一条家训，开始新的一生。"), NSRect(x: rx, y: top - 60, width: rw, height: 34),
                   gameFont(11), dim, wrap: true)
            let br = NSRect(x: rx, y: btnY, width: 130, height: btnH)
            let face = inkButton(br, top: rgb(0.47, 0.82, 0.34), bottom: rgb(0.24, 0.56, 0.16), edge: rgb(0.12, 0.33, 0.08), seed: 41)
            inkText(lz("🌟 去梦想页"), center: NSPoint(x: face.midX, y: face.midY), font: handFont(12.5), color: .white, outline: rgb(0.12, 0.33, 0.08))
            mainBtnRects.append((br, "dream"))
            return
        }
        let c = MQ.chapters[st.chapter]
        var y = top - 18
        mqText(lz("{0} 第{1}章 · {2}", c.icon, st.chapter + 1, c.name), NSRect(x: rx, y: y, width: rw, height: 19), handFont(14.5), ink)
        let storyH: CGFloat = H > 240 ? 32 : 28
        y -= 2 + storyH
        mqText(lz("「{0}」", c.open), NSRect(x: rx, y: y, width: rw, height: storyH), gameFont(10.5), dim, wrap: true)
        y -= 4
        for s2 in g.chapterSteps(st.chapter) {
            let idx = MQ.index(s2.id)
            let done = idx < g.mainIndex, cur = s2.id == st.id
            y -= 15
            let line = (done ? "✓ " : (cur ? "▶ " : "○ ")) + s2.title + (s2.reward > 0 ? "  +\(s2.reward)💰" : "")
            mqText(line, NSRect(x: rx, y: y, width: rw, height: 15), gameFont(11, cur ? .heavy : .medium), done ? green : (cur ? ink : dim))
        }
        var hintBottom = btnY + btnH + 6
        if let pr = st.progress?(g), pr.1 > 0 {
            let bar = NSRect(x: rx, y: btnY + btnH + 8, width: rw - 110, height: 7)
            rgb(0.6, 0.45, 0.25, 0.3).setFill()
            NSBezierPath(roundedRect: bar, xRadius: 3.5, yRadius: 3.5).fill()
            let f = CGFloat(min(1, max(0, pr.0 / pr.1)))
            if f > 0 {
                let fr = NSRect(x: bar.minX, y: bar.minY, width: max(7, bar.width * f), height: bar.height)
                NSGradient(colors: [rgb(1, 0.82, 0.3), rgb(0.9, 0.5, 0.1)])?
                    .draw(in: NSBezierPath(roundedRect: fr, xRadius: 3.5, yRadius: 3.5), angle: 0)
            }
            inkBarOutline(bar)
            mqText(g.mainProgressText(st, pr.0, pr.1), NSRect(x: bar.maxX + 8, y: bar.midY - 7, width: 102, height: 14),
                   gameMono(10.5, .bold), ink)
            hintBottom = bar.maxY + 5
        }
        let hintTop = y - 3
        if hintTop - hintBottom > 12 {
            mqText("💡 " + g.mainHint(st), NSRect(x: rx, y: hintBottom, width: rw, height: hintTop - hintBottom),
                   gameFont(10.5, .semibold), rgb(0.45, 0.28, 0.08), wrap: true)
        }
        var bx = rx
        let hp = g.hoverPoint
        if !st.action.isEmpty {
            let br = NSRect(x: bx, y: btnY, width: 104, height: btnH)
            let face = inkButton(br, top: rgb(0.47, 0.82, 0.34), bottom: rgb(0.24, 0.56, 0.16), edge: rgb(0.12, 0.33, 0.08),
                                 hover: hp.map { br.contains($0) } ?? false, seed: 41)
            inkText(lz("去做 →"), center: NSPoint(x: face.midX, y: face.midY), font: handFont(12.5), color: .white, outline: rgb(0.12, 0.33, 0.08))
            mainBtnRects.append((br, st.action))
            bx += 112
        }
        let gr = NSRect(x: bx, y: btnY, width: 116, height: btnH)
        let gf = inkButton(gr, top: rgb(0.99, 0.94, 0.82), bottom: rgb(0.87, 0.77, 0.58), edge: rgb(0.5, 0.33, 0.15),
                           hover: hp.map { gr.contains($0) } ?? false, seed: 43)
        inkText(lz("📖 新手引导"), center: NSPoint(x: gf.midX, y: gf.midY), font: gameFont(11, .heavy), color: rgb(0.32, 0.18, 0.06), outline: nil)
        mainBtnRects.append((gr, "guide"))
    }
}
