// 放羊 · 产业景气：每个产业的景气度、草原经济周期、产业大事件、衰退压力测试
// 目的：被动收入不再是一条直线。顺风时容易「看起来」自由了，逆风时才知道现金流稳不稳 —— 这会影响你什么时候花钱实现梦想
import Cocoa

/// 产业的波动性格
struct BizRisk {
    let sigma: Double      // 每 10 分钟景气的随机波动
    let econBeta: Double   // 跟经济周期的联动（0 = 不受影响，1.5 = 放大）
    let lo: Double         // 景气下限
    let hi: Double         // 景气上限
    let revert: Double     // 每期往 100% 回归的速度
    let risk: Int          // 显示用：风险 1–5 颗点
}

/// 产业大事件
struct BizEvent {
    let good: Bool
    let mult: Double       // 收入倍数（cash > 0 时不改收入）
    let secs: Double       // 持续多久（秒）
    let cash: Double       // 一次性奖金：× 产业原价 × 等级
    let summerOnly: Bool
    let text: String
}

enum Econ {
    static let target: [Int: Double] = [-1: 0.7, 0: 1.0, 1: 1.2]
    static let recession = 0.7
    static let minE = 0.45, maxE = 1.4
    static func phaseName(_ p: Int) -> String { p > 0 ? lz("繁荣") : (p < 0 ? lz("衰退") : lz("平稳")) }
    static func phaseIcon(_ p: Int) -> String { p > 0 ? "☀️" : (p < 0 ? "🌧" : "⛅") }
    static func turnWord(_ p: Int) -> String { p > 0 ? lz("转好") : (p < 0 ? lz("衰退") : lz("回到平稳")) }

    static let risk: [String: BizRisk] = [
        "cheese":  BizRisk(sigma: 0.06, econBeta: 0.3, lo: 0.7, hi: 1.3, revert: 0.2, risk: 1),
        "milktea": BizRisk(sigma: 0.05, econBeta: 0.2, lo: 0.75, hi: 1.25, revert: 0.25, risk: 1),
        "wind":    BizRisk(sigma: 0.04, econBeta: 0.0, lo: 0.8, hi: 1.2, revert: 0.3, risk: 1),
        "truck":   BizRisk(sigma: 0.12, econBeta: 0.8, lo: 0.55, hi: 1.5, revert: 0.2, risk: 2),
        "bbq":     BizRisk(sigma: 0.12, econBeta: 0.6, lo: 0.55, hi: 1.5, revert: 0.2, risk: 2),
        "inn":     BizRisk(sigma: 0.15, econBeta: 1.0, lo: 0.5, hi: 1.6, revert: 0.18, risk: 3),
        "horse":   BizRisk(sigma: 0.2, econBeta: 0.5, lo: 0.45, hi: 1.7, revert: 0.15, risk: 3),
        "brand":   BizRisk(sigma: 0.15, econBeta: 0.6, lo: 0.5, hi: 1.6, revert: 0.18, risk: 4),
        "resort":  BizRisk(sigma: 0.25, econBeta: 1.5, lo: 0.35, hi: 1.9, revert: 0.15, risk: 5),
        "live":    BizRisk(sigma: 0.42, econBeta: 0.8, lo: 0.15, hi: 3.0, revert: 0.1, risk: 5),
    ]

    static func events(_ id: String) -> [BizEvent] {
        switch id {
        case "cheese":
            return [BizEvent(good: true, mult: 1.5, secs: 1500, cash: 0, summerOnly: false, text: lz("城里超市签了供货单")),
                    BizEvent(good: false, mult: 0.5, secs: 1200, cash: 0, summerOnly: false, text: lz("一批奶酪发霉，被退了货"))]
        case "milktea":
            return [BizEvent(good: true, mult: 1.5, secs: 1500, cash: 0, summerOnly: false, text: lz("新出的咸奶茶火了")),
                    BizEvent(good: false, mult: 0.7, secs: 2400, cash: 0, summerOnly: false, text: lz("隔壁开了一家便宜的奶茶店"))]
        case "wind":
            return [BizEvent(good: true, mult: 1.3, secs: 1800, cash: 0, summerOnly: false, text: lz("大风季来了，风车转个不停")),
                    BizEvent(good: false, mult: 0.5, secs: 900, cash: 0, summerOnly: false, text: lz("风机检修停机"))]
        case "truck":
            return [BizEvent(good: true, mult: 1.7, secs: 1500, cash: 0, summerOnly: false, text: lz("接到一笔大货运单")),
                    BizEvent(good: false, mult: 0.6, secs: 1800, cash: 0, summerOnly: false, text: lz("油价暴涨，跑一趟亏一趟"))]
        case "bbq":
            return [BizEvent(good: true, mult: 1.6, secs: 1500, cash: 0, summerOnly: false, text: lz("旅游团天天来包场")),
                    BizEvent(good: false, mult: 0, secs: 900, cash: 0, summerOnly: false, text: lz("卫生检查不合格，停业整顿"))]
        case "inn":
            return [BizEvent(good: true, mult: 1.8, secs: 1800, cash: 0, summerOnly: false, text: lz("网红来打卡，民宿天天客满")),
                    BizEvent(good: false, mult: 0.5, secs: 1800, cash: 0, summerOnly: false, text: lz("客人吃坏了肚子，差评刷屏"))]
        case "horse":
            return [BizEvent(good: true, mult: 1, secs: 0, cash: 0.25, summerOnly: true, text: lz("你的马在那达慕上夺冠了")),
                    BizEvent(good: true, mult: 1.6, secs: 1500, cash: 0, summerOnly: false, text: lz("马术俱乐部来包场训练")),
                    BizEvent(good: false, mult: 0.4, secs: 1800, cash: 0, summerOnly: false, text: lz("头马摔伤了腿，比赛全停"))]
        case "brand":
            return [BizEvent(good: true, mult: 1.8, secs: 1500, cash: 0, summerOnly: false, text: lz("明星穿了你家的羊绒衫")),
                    BizEvent(good: false, mult: 0.4, secs: 1800, cash: 0, summerOnly: false, text: lz("市面上冒出一堆仿冒货"))]
        case "resort":
            return [BizEvent(good: true, mult: 2, secs: 1800, cash: 0, summerOnly: false, text: lz("剧组包下了整个度假村拍戏")),
                    BizEvent(good: false, mult: 0.3, secs: 1800, cash: 0, summerOnly: false, text: lz("暴雨冲毁了进草原的路"))]
        case "live":
            return [BizEvent(good: true, mult: 3, secs: 1200, cash: 0, summerOnly: false, text: lz("一条放羊视频爆了，订单接不过来")),
                    BizEvent(good: false, mult: 0.1, secs: 2400, cash: 0, summerOnly: false, text: lz("直播翻车，粉丝跑了一大半")),
                    BizEvent(good: false, mult: 0.5, secs: 3000, cash: 0, summerOnly: false, text: lz("平台改了规则，流量少了一半"))]
        default:
            return []
        }
    }

    static func dots(_ n: Int) -> String { String(repeating: "●", count: n) + String(repeating: "○", count: max(0, 5 - n)) }
}

func gaussian() -> Double {
    let u1 = Double.random(in: 1e-9..<1), u2 = Double.random(in: 0..<1)
    return sqrt(-2 * log(u1)) * cos(2 * Double.pi * u2)
}

extension Game {
    // MARK: 景气系数
    /// 收入用的羊价：压力测试时按羊价跌到 80% 算
    var effPrice: Double { bizStress ? min(s.priceIndex, 0.8) : s.priceIndex }

    func bizFactor(_ id: String) -> Double {
        guard let r = Econ.risk[id] else { return 1 }
        if bizStress { return max(r.lo, 1 - 1.5 * r.sigma) * pow(Econ.recession, r.econBeta) }
        return (s.bizMood[id] ?? 1) * pow(s.econ, r.econBeta) * (s.bizEvMult[id] ?? 1)
    }

    /// 景气（不含大事件）：卡片上显示的那个百分比
    func bizMoodShown(_ id: String) -> Double {
        guard let r = Econ.risk[id] else { return 1 }
        return (s.bizMood[id] ?? 1) * pow(s.econ, r.econBeta)
    }

    // MARK: 压力测试：经济衰退 + 每个产业都走背运时，被动收入还剩多少
    var stressPassivePerHour: Double {
        bizStress = true
        defer { bizStress = false }
        return bizIncomePerHour(avg: true) + propertyIncome * 0.85
    }
    var stressFreedom: Double { expensePerHour <= 0 ? 1 : min(1, stressPassivePerHour / expensePerHour) }

    /// 被动收入里有多少来自高风险（4–5 颗点）的产业
    var volatileShare: Double {
        let total = bizIncomePerHour(avg: true)
        guard total > 0 else { return 0 }
        let v = Biz.all.filter { (Econ.risk[$0.id]?.risk ?? 0) >= 4 }.reduce(0) { $0 + bizIncome($1, avg: true) } * studyMult
            + shareDividendPerHour
        return min(1, v / total)
    }

    var stabilityLabel: String {
        let v = volatileShare
        return v < 0.25 ? lz("稳健") : (v < 0.55 ? lz("一般") : lz("靠行情"))
    }

    /// 实现梦想前要想清楚的事（空 = 放心）
    func dreamRiskReasons(_ d: DreamDef) -> [String] {
        var r: [String] = []
        let sp = stressPassivePerHour
        if expensePerHour > 0 && sp < expensePerHour {
            r.append(lz("📉 经济一衰退，被动收入只剩 {0}/时，付不起 {1}/时 的开销", rateStr(sp), rateStr(expensePerHour)))
        }
        let after = s.coins - d.cost
        let yearCost = expensePerHour * Finance.yearLength / 3600
        if yearCost > 0 && Double(after) < yearCost {
            r.append(lz("💰 花掉 {0} 后，现金只够 {1} 年开销", fmt(d.cost), String(format: "%.1f", max(0, Double(after)) / yearCost)))
        }
        if s.fastTrack && s.ftGrace > 0 { r.append(lz("⏳ 快车道正在告急")) }
        return r
    }

    // MARK: 每 10 分钟：经济周期 + 每个产业的景气
    func stepEconomy(_ shock: Int) {
        if s.econNext == 9 { s.econNext = nextPhase(s.econPhase) }
        s.econLeft -= 1
        if s.econLeft == 2 && s.econForecast == 9 {
            s.econForecast = Double.random(in: 0...1) < 0.7 ? s.econNext : [-1, 0, 1].filter { $0 != s.econNext }.randomElement() ?? 0
            if s.econForecast != s.econPhase && s.bizIntro {
                let f = s.econForecast
                say(lz("📰 经济学家预测：大约 {0} 分钟后草原经济会{1}（七成准）", Int(Market.period / 60) * 2, Econ.turnWord(f)), 8)
                diary(lz("📰 经济学家预测：草原经济快要{0}了", Econ.turnWord(f)))
            }
        }
        if s.econLeft <= 0 {
            let old = s.econPhase
            s.econPhase = s.econNext
            s.econNext = nextPhase(s.econPhase)
            s.econLeft = Int.random(in: 9...24)
            s.econForecast = 9
            if s.econPhase != old && s.bizIntro { announcePhase(s.econPhase) }
        }
        let tgt = Econ.target[s.econPhase] ?? 1
        s.econ = min(Econ.maxE, max(Econ.minE, s.econ + 0.35 * (tgt - s.econ) + 0.03 * gaussian()))
        s.econHistory.append(s.econ)
        if s.econHistory.count > Market.historyCap { s.econHistory.removeFirst(s.econHistory.count - Market.historyCap) }

        for (id, r) in Econ.risk {
            var m = s.bizMood[id] ?? 1
            m *= exp(r.sigma * gaussian() - r.sigma * r.sigma / 2)
            if shock != 0 { m *= 1 + 0.08 * Double(shock) * r.econBeta }
            m += r.revert * (1 - m)
            s.bizMood[id] = min(r.hi, max(r.lo, m))
        }
    }

    func nextPhase(_ p: Int) -> Int {
        let x = Double.random(in: 0...1)
        switch p {
        case 1: return x < 0.6 ? 0 : -1          // 繁荣之后：多半回稳，也可能直接衰退
        case -1: return x < 0.65 ? 0 : 1         // 衰退之后：多半回稳，也可能报复性反弹
        default: return x < 0.45 ? 1 : (x < 0.8 ? -1 : 0)
        }
    }

    func announcePhase(_ p: Int) {
        let hit = Biz.all.filter { bizLevel($0.id) > 0 && (Econ.risk[$0.id]?.econBeta ?? 0) >= 0.8 }.map { $0.icon }.joined()
        var msg: String
        var tip = ""
        switch p {
        case 1:
            msg = lz("☀️ 草原经济转好：游客多了，生意好做了\n度假村、民宿、直播、车队收入上涨")
            tip = lz("好行情会让每个人都觉得自己是天才。")
        case -1:
            msg = lz("🌧 草原经济进入衰退：游客少了，生意难做\n度假村、民宿、直播、车队收入下滑；风电、奶茶铺基本不受影响")
            tip = lz("顺风时赚的钱，要留一部分给逆风。")
        default:
            msg = lz("⛅ 草原经济回到平稳")
        }
        if !hit.isEmpty && p != 0 { msg += lz("\n你受影响的产业：{0}", hit) }
        if !tip.isEmpty, learn(tip) { msg += lz("\n💡 {0}（新感悟）", tip) }
        banner(msg, 7)
        sfx(p < 0 ? "Basso" : "Purr", 0.35)
        diary(lz("{0} 草原经济进入{1}", Econ.phaseIcon(p), Econ.phaseName(p)))
        if p < 0 { onNotify?(lz("🌧 草原经济进入衰退"), lz("看看你的被动收入还撑不撑得住开销")) }
    }

    // MARK: 产业大事件
    func tickBizEvents(_ dt: Double) {
        for (id, left) in s.bizEvLeft where left > 0 {
            let l = left - dt
            if l <= 0 {
                s.bizEvLeft[id] = 0
                s.bizEvMult[id] = 1
                s.bizEvText[id] = ""
                if let d = Biz.def(id), bizLevel(id) > 0 { say(lz("{0} {1}恢复正常了", d.icon, d.name), 4) }
            } else {
                s.bizEvLeft[id] = l
            }
        }
        guard s.bizIntro, choice == nil || !choiceOpen else { return }
        s.bizEventTimer -= dt
        guard s.bizEventTimer <= 0 else { return }
        s.bizEventTimer = Double.random(in: 420...900)
        let owned = Biz.all.filter { bizLevel($0.id) > 0 && (Econ.risk[$0.id] != nil) && (s.bizEvLeft[$0.id] ?? 0) <= 0 }
        guard !owned.isEmpty else { return }
        let total = owned.reduce(0) { $0 + (Econ.risk[$1.id]?.risk ?? 1) }
        var x = Int.random(in: 0..<max(1, total))
        var pick = owned[0]
        for d in owned {
            x -= Econ.risk[d.id]?.risk ?? 1
            if x < 0 { pick = d; break }
        }
        let summer = currentSeason == .summer
        let evs = Econ.events(pick.id).filter { !$0.summerOnly || summer }
        let goodChance = 0.4 + s.rep / 250
        let wantGood = Double.random(in: 0...1) < goodChance
        guard let ev = (evs.filter { $0.good == wantGood }.randomElement() ?? evs.randomElement()) else { return }
        fireBizEvent(pick, ev)
    }

    func fireBizEvent(_ d: BizDef, _ ev: BizEvent) {
        let lv = bizLevel(d.id)
        if ev.cash > 0 {
            let n = Int((Double(d.price) * ev.cash * Double(max(1, lv))).rounded())
            s.coins += n
            s.totalEarned += n
            recordIncome(n, Cat.biz)
            banner(lz("{0} {1}：{2}\n奖金 +{3}💰", d.icon, d.name, ev.text, fmt(n)), 6)
            diary(lz("{0} {1}：{2}，奖金 +{3}💰", d.icon, d.name, lzv(ev.text), fmt(n)))
            confetti()
            sfx("Hero", 0.4)
            save()
            return
        }
        s.bizEvMult[d.id] = ev.mult
        s.bizEvLeft[d.id] = ev.secs
        let t = ev.text
        s.bizEvText[d.id] = lzMulti { lzv(t) }
        let mins = Int((ev.secs / 60).rounded())
        let eff = ev.mult == 0 ? lz("收入停了") : lz("收入 ×{0}", rateStr(ev.mult))
        banner(lz("{0} {1}：{2}\n{3}，大约持续 {4} 分钟", d.icon, d.name, ev.text, eff, mins), 6)
        diary(lz("{0} {1}：{2}", d.icon, d.name, lzv(t)))
        sfx(ev.good ? "Purr" : "Funk", 0.35)
        if !ev.good && volatileShare > 0.5 {
            let tip = lz("鸡蛋不要放在一个篮子里。")
            if learn(tip) { say(lz("💡 {0}（新感悟）", tip), 6) }
        }
        save()
    }

    // MARK: 人生大劫联动
    func econCrisisHit() {
        s.econ = min(s.econ, 0.55)
        s.econPhase = -1
        s.econNext = 0
        s.econLeft = max(s.econLeft, 9)
        s.econForecast = 9
        for (id, r) in Econ.risk { s.bizMood[id] = max(r.lo, (s.bizMood[id] ?? 1) * 0.85) }
    }

    func econCrisisOver() {
        s.econPhase = 1
        s.econNext = 0
        s.econLeft = 6
        s.econForecast = 9
        s.econ = min(Econ.maxE, s.econ + 0.25)
    }

    func econFireHit() {
        let t = lz("草原大火，游客都不敢来了")
        for id in ["inn", "resort", "horse"] where bizLevel(id) > 0 {
            s.bizEvMult[id] = 0.4
            s.bizEvLeft[id] = 1200
            s.bizEvText[id] = lzMulti { lzv(t) }
        }
    }
}

// MARK: - 产业页：📊 草原经济卡
extension WealthView {
    func drawEconCard(_ g: Game, _ r: NSRect) {
        woodPanel(r, radius: 12, dark: true, stitch: true, nails: false)
        let x = r.minX + 14, right = r.maxX - 14
        let p = g.s.econPhase
        let col = p > 0 ? rgb(0.55, 0.95, 0.45) : (p < 0 ? rgb(1, 0.55, 0.45) : rgb(0.5, 0.85, 1))
        let dim = NSColor(white: 1, alpha: 0.6)
        txt(lz("📊 草原经济 · {0} {1}", Econ.phaseIcon(p), Econ.phaseName(p)), x, r.maxY - 26, 13.5, gold, weight: .heavy)
        txt(lz("景气 {0}%", Int((g.s.econ * 100).rounded())), right, r.maxY - 26, 13, col, weight: .heavy, right: true, mono: true)

        // 走势
        let cw = min(260, r.width * 0.4)
        let cr = NSRect(x: x, y: r.minY + 14, width: cw, height: r.height - 56)
        NSColor(white: 1, alpha: 0.05).setFill()
        NSBezierPath(roundedRect: cr, xRadius: 6, yRadius: 6).fill()
        let h = Array(g.s.econHistory.suffix(36))
        if h.count >= 2 {
            let lo = Econ.minE, hi = Econ.maxE
            func pt(_ i: Int) -> NSPoint {
                NSPoint(x: cr.minX + 4 + (cr.width - 8) * CGFloat(i) / CGFloat(h.count - 1),
                        y: cr.minY + 4 + (cr.height - 8) * CGFloat((h[i] - lo) / (hi - lo)))
            }
            let baseY = cr.minY + 4 + (cr.height - 8) * CGFloat((1 - lo) / (hi - lo))
            NSColor(white: 1, alpha: 0.2).setFill()
            NSRect(x: cr.minX + 4, y: baseY, width: cr.width - 8, height: 0.8).fill()
            let path = NSBezierPath()
            path.move(to: pt(0))
            for i in 1..<h.count { path.line(to: pt(i)) }
            col.setStroke()
            path.lineWidth = 1.8
            path.lineJoinStyle = .round
            path.stroke()
        } else {
            txt(lz("每 10 分钟随行情变一次"), cr.minX + 8, cr.midY - 6, 10.5, dim, weight: .semibold)
        }

        // 右边：预测、谁受影响、压力测试
        let tx = cr.maxX + 16, tw = right - tx
        var y = r.maxY - 50
        func line(_ s: String, _ c: NSColor, _ size: CGFloat = 11, _ w: NSFont.Weight = .semibold) {
            hudText(s, x: tx, y: y, maxW: tw, size: size, color: c) { gameFont($0, w) }
            y -= 19
        }
        if g.s.econForecast != 9 {
            line(lz("📰 预测：大约 {0} 分钟后{1}（七成准）", max(0, g.s.econLeft) * Int(Market.period / 60), Econ.turnWord(g.s.econForecast)), rgb(1, 0.82, 0.45), 11, .bold)
        } else {
            line(lz("📰 经济每 1.5–4 年换一次方向，转向前会有预测"), dim)
        }
        line(lz("🎢 跟着经济大起大落：🏨 度假村 · 🏕️ 民宿 · 📱 直播 · 🚚 车队"), dim)
        line(lz("🛡 几乎不受影响：🌬️ 风电场 · 🍵 奶茶铺 · 🧀 奶酪坊"), dim)
        let sp = g.stressPassivePerHour
        let ok = g.expensePerHour <= 0 || sp >= g.expensePerHour
        y -= 4
        line(lz("📉 衰退压力测试：被动收入 +{0}/时 · 自由 {1}%", rateStr(sp), Int((g.stressFreedom * 100).rounded())),
             ok ? rgb(0.55, 0.95, 0.45) : rgb(1, 0.58, 0.48), 11.5, .heavy)
        line(ok ? lz("✅ 经济不好也撑得住开销") : lz("⚠️ 经济一衰退就会掉出快车道：多配一些稳的产业"), ok ? rgb(0.55, 0.95, 0.45) : rgb(1, 0.72, 0.35), 11, .bold)
    }
}
