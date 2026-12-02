// 放羊 · 🤖 AI 经理人的「任期报告」
// 卸任后自动打开：它创造了多少价值、钱都去哪了、为什么得这个分、做了哪些关键决定
import Cocoa

extension WealthView {
    func drawAIReport(_ g: Game, _ r: NSRect) {
        let mgr = AIManager.shared
        let list = mgr.reportIds.compactMap { id in mgr.runs.first { $0.id == id } }
        guard !list.isEmpty else { mgr.reportIds = []; return }
        let idx = min(max(0, mgr.reportIndex), list.count - 1)
        let rec = list[idx]
        let green = rgb(0.55, 0.95, 0.45), red = rgb(1, 0.58, 0.48), dim = NSColor(white: 1, alpha: 0.6), white = NSColor(white: 1, alpha: 0.9)
        func signed(_ v: Int) -> String { (v >= 0 ? "+" : "") + fmt(v) }
        func pct(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

        // ① 顶部：多份报告时可以切换（一批评测 = 按得分排名；历史 = 按时间）
        var top = r.maxY
        if list.count > 1 {
            let n = min(list.count, 8)
            let gap: CGFloat = 6
            let cw = (r.width - gap * CGFloat(n - 1)) / CGFloat(n)
            let df = DateFormatter()
            df.dateFormat = "M/d HH:mm"
            for (k, x) in list.prefix(n).enumerated() {
                let cr = NSRect(x: r.minX + CGFloat(k) * (cw + gap), y: r.maxY - 24, width: cw, height: 24)
                let label = mgr.reportBatch
                    ? (k < 3 ? ["🥇", "🥈", "🥉"][k] : "\(k + 1).") + " " + x.icon + " " + x.model + " · " + String(format: "%.0f", x.score)
                    : df.string(from: Date(timeIntervalSince1970: x.ended)) + " · " + String(format: "%.0f", x.score) + " " + x.grade
                aiChip(cr, label, on: k == idx, act: "rep:\(k)")
            }
            top -= 32
        }

        let card = NSRect(x: r.minX, y: r.minY, width: r.width, height: top - r.minY)
        self.card(card, lz("📋 任期报告 · {0} {1} · {2}", rec.icon, rec.vendor, rec.model))
        let back = NSRect(x: card.maxX - 96, y: card.maxY - 30, width: 84, height: 22)
        bizButton(back, lz("↩ 返回"), enabled: true, style: 1)
        aiHits.append((back, "rep:close"))
        let x0 = card.minX + 14, x1 = card.maxX - 14
        let df = DateFormatter()
        df.dateFormat = "M/d HH:mm"
        let sub = (rec.mode == 0 ? lz("🧪 沙盘评测 · {0}", rec.scenarioName) : lz("🏡 托管我的农场"))
            + lz(" · 任期 {0} 年 · {1} 岁 → {2} 岁 · {3}", String(format: "%.1f", rec.years), rec.a.age, rec.b.age, rec.endReason)
            + " · " + df.string(from: Date(timeIntervalSince1970: rec.ended))
        hudText(sub, x: x0, y: card.maxY - 46, maxW: back.minX - x0 - 10, size: 10.5, color: dim) { gameFont($0, .semibold) }

        // ② 价值：净资产变化（大字）· 比躺平多赚 · 得分
        let a = rec.a, b = rec.b
        let dw = b.wealth - a.wealth
        let band = NSRect(x: x0, y: card.maxY - 122, width: x1 - x0, height: 66)
        NSColor(white: 1, alpha: 0.06).setFill()
        NSBezierPath(roundedRect: band, xRadius: 10, yRadius: 10).fill()
        let thirdW = band.width / 3
        hudText(lz("💰 创造的价值（净资产变化）"), x: band.minX + 14, y: band.maxY - 20, maxW: thirdW - 20, size: 10.5, color: dim) { gameFont($0, .bold) }
        hudText(signed(dw) + "💰", x: band.minX + 14, y: band.minY + 22, maxW: thirdW - 20, size: 26, color: dw >= 0 ? green : red) { gameMono($0, .heavy) }
        hudText(lz("{0} → {1} · 年化 {2}%", fmt(a.wealth), fmt(b.wealth), String(format: "%+.0f", (rec.parts["annual"] ?? 0) * 100)),
                x: band.minX + 14, y: band.minY + 6, maxW: thirdW - 20, size: 10, color: white) { gameFont($0, .semibold) }
        let va = Int(rec.valueAdded.rounded())
        let mx = band.minX + thirdW
        hudText(lz("📐 比「原样躺平」多创造"), x: mx + 10, y: band.maxY - 20, maxW: thirdW - 20, size: 10.5, color: dim) { gameFont($0, .bold) }
        hudText(signed(va) + "💰", x: mx + 10, y: band.minY + 22, maxW: thirdW - 20, size: 22, color: va >= 0 ? green : red) { gameMono($0, .heavy) }
        hudText(lz("躺平基准 = 上任时现金流 {0}/年 × {1} 年", (a.passive - a.expense >= 0 ? "+" : "") + rateStr(a.passive - a.expense), String(format: "%.1f", rec.years)),
                x: mx + 10, y: band.minY + 6, maxW: thirdW - 20, size: 9.5, color: dim) { gameFont($0, .semibold) }
        let sx = band.maxX - 14
        hudText(lz("综合得分"), x: sx, y: band.maxY - 20, maxW: thirdW - 20, size: 10.5, color: dim, right: true) { gameFont($0, .bold) }
        let gw = hudText(rec.grade, x: sx, y: band.minY + 14, maxW: 60, size: 34, color: gold, right: true) { handFont($0) }
        hudText(String(format: "%.1f", rec.score), x: sx - gw - 10, y: band.minY + 18, maxW: thirdW - gw - 30, size: 28, color: gold, right: true) { gameMono($0, .heavy) }
        if !rec.complete { hudText(lz("（未跑完任期）"), x: sx, y: band.minY + 4, maxW: thirdW, size: 9.5, color: rgb(1, 0.72, 0.35), right: true) { gameFont($0, .bold) } }

        // ③ 下半部分三栏
        let gap: CGFloat = 16
        let colTop = band.minY - 12, colBot = card.minY + 12
        let cw = (x1 - x0 - 2 * gap) / 3
        let c1 = NSRect(x: x0, y: colBot, width: cw, height: colTop - colBot)
        let c2 = NSRect(x: x0 + cw + gap, y: colBot, width: cw, height: colTop - colBot)
        let c3 = NSRect(x: x0 + 2 * (cw + gap), y: colBot, width: cw, height: colTop - colBot)

        // 第一栏：钱去哪了
        var y = c1.maxY - 14
        let rowH: CGFloat = max(15, min(18, c1.height / 17))
        func head(_ s: String, _ c: NSRect) {
            hudText(s, x: c.minX, y: y, maxW: c.width, size: 11.5, color: gold) { gameFont($0, .heavy) }
            y -= rowH + 2
        }
        func row(_ name: String, _ v0: Int?, _ v1: Int?, minus: Bool = false, bold: Bool = false) {
            guard y > c1.minY else { return }
            hudText(name, x: c1.minX, y: y, maxW: c1.width * 0.38, size: 10.5, color: bold ? .white : white) { gameFont($0, bold ? .heavy : .semibold) }
            guard let p = v0, let q = v1 else {
                hudText("—", x: c1.maxX, y: y, maxW: 40, size: 10.5, color: dim, right: true) { gameMono($0, .semibold) }
                y -= rowH
                return
            }
            let d = q - p
            let good = minus ? d <= 0 : d >= 0
            let dw = hudText((minus && d != 0 ? (d > 0 ? "-" : "+") + fmt(abs(d)) : signed(d)), x: c1.maxX, y: y, maxW: c1.width * 0.26, size: 10.5,
                             color: d == 0 ? dim : (good ? green : red), right: true) { gameMono($0, .bold) }
            hudText(fmt(p) + " → " + fmt(q), x: c1.maxX - dw - 8, y: y, maxW: c1.width * 0.62 - dw - 8, size: 10, color: dim, right: true) { gameMono($0, .semibold) }
            y -= rowH
        }
        head(lz("📊 资产变化（上任 → 卸任）"), c1)
        row(lz("💵 现金"), a.coins, b.coins)
        row(lz("🐑 羊群身价"), a.herd, b.herd)
        row(lz("🏪 产业 + 股票"), a.bizVal, b.bizVal)
        row(lz("🏠 房子和车"), a.prop, b.prop)
        row(lz("🏦 负债"), a.debt, b.debt, minus: true)
        row(lz("⚖️ 净资产"), a.wealth, b.wealth, bold: true)
        y -= 6
        head(lz("📈 经营指标"), c1)
        func pair(_ name: String, _ s0: String, _ s1: String, _ good: Bool?) {
            guard y > c1.minY else { return }
            hudText(name, x: c1.minX, y: y, maxW: c1.width * 0.42, size: 10.5, color: white) { gameFont($0, .semibold) }
            hudText(s0 + " → " + s1, x: c1.maxX, y: y, maxW: c1.width * 0.58, size: 10.5, color: good == nil ? dim : (good! ? green : red), right: true) { gameMono($0, .bold) }
            y -= rowH
        }
        pair(lz("被动收入 /时"), rateStr(a.passive), rateStr(b.passive), b.passive >= a.passive)
        pair(lz("总支出 /时"), rateStr(a.expense), rateStr(b.expense), nil)
        pair(lz("🏝 财务自由"), pct(a.freedom), pct(b.freedom), b.freedom >= a.freedom)
        pair(lz("📉 衰退时自由"), pct(a.stress), pct(b.stress), b.stress >= a.stress)
        pair(lz("🐑 羊"), "\(a.sheep)", "\(b.sheep)", b.sheep >= a.sheep)
        pair(lz("🏪 产业"), lz("{0} 个", a.biz), lz("{0} 个", b.biz), b.biz >= a.biz)
        pair(lz("❤️ 幸福 · ⭐ 声望"), "\(Int(a.happy))·\(Int(a.rep))", "\(Int(b.happy))·\(Int(b.rep))", b.happy + b.rep >= a.happy + a.rep)
        if let e0 = a.earned, let e1 = b.earned, let l0 = a.lost, let l1 = b.lost {
            pair(lz("任期里赚了 · 亏了"), "+" + fmt(e1 - e0), "-" + fmt(l1 - l0), nil)
        }

        // 第二栏：净资产走势 + 得分拆解
        let chartH = c2.height * 0.5
        y = c2.maxY - 14
        hudText(lz("📈 净资产走势（虚线 = 躺平基准）"), x: c2.minX, y: y, maxW: c2.width, size: 11.5, color: gold) { gameFont($0, .heavy) }
        let ch = NSRect(x: c2.minX, y: c2.maxY - chartH - 4, width: c2.width, height: chartH - 18)
        NSColor(white: 1, alpha: 0.05).setFill()
        NSBezierPath(roundedRect: ch, xRadius: 8, yRadius: 8).fill()
        let pts = (rec.curve ?? [a.wealth, b.wealth]).map { Double($0) }
        let base1 = rec.baseline
        let lo = min(pts.min() ?? 0, base1, Double(a.wealth)), hi = max(pts.max() ?? 1, base1, Double(a.wealth) + 1)
        let span = max(1, hi - lo)
        let inner = ch.insetBy(dx: 8, dy: 10)
        func py(_ v: Double) -> CGFloat { inner.minY + inner.height * CGFloat((v - lo) / span) }
        let dash = NSBezierPath()
        dash.move(to: NSPoint(x: inner.minX, y: py(Double(a.wealth))))
        dash.line(to: NSPoint(x: inner.maxX, y: py(base1)))
        dash.setLineDash([5, 4], count: 2, phase: 0)
        dash.lineWidth = 1.3
        NSColor(white: 1, alpha: 0.45).setStroke()
        dash.stroke()
        if pts.count >= 2 {
            let path = NSBezierPath()
            for (i, v) in pts.enumerated() {
                let p = NSPoint(x: inner.minX + inner.width * CGFloat(i) / CGFloat(pts.count - 1), y: py(v))
                if i == 0 { path.move(to: p) } else { path.line(to: p) }
            }
            (dw >= 0 ? green : red).setStroke()
            path.lineWidth = 2
            path.lineJoinStyle = .round
            path.stroke()
        }
        hudText(fmt(Int(hi)), x: ch.minX + 6, y: ch.maxY - 14, maxW: 80, size: 9, color: dim) { gameMono($0, .semibold) }
        hudText(fmt(Int(lo)), x: ch.minX + 6, y: ch.minY + 3, maxW: 80, size: 9, color: dim) { gameMono($0, .semibold) }

        y = ch.minY - 18
        hudText(lz("🏅 得分拆解"), x: c2.minX, y: y, maxW: c2.width, size: 11.5, color: gold) { gameFont($0, .heavy) }
        y -= 20
        let parts: [(String, String, Double)] = [(lz("财富增长"), "growth", 35), (lz("财务自由"), "freedom", 20), (lz("风险控制"), "risk", 15),
                                                 (lz("人生"), "life", 10), (lz("执行力"), "exec", 20)]
        let barRow = max(16, min(22, (y - c2.minY) / 5))
        for (name, k, mxv) in parts {
            guard y > c2.minY else { break }
            let v = rec.parts[k] ?? 0
            let lw = hudText(name, x: c2.minX, y: y, maxW: c2.width * 0.3, size: 10.5, color: white) { gameFont($0, .semibold) }
            let tw = hudText(String(format: "%.1f / %.0f", v, mxv), x: c2.maxX, y: y, maxW: 70, size: 10, color: white, right: true) { gameMono($0, .bold) }
            let bx = c2.minX + max(lw, c2.width * 0.26) + 6
            let br = NSRect(x: bx, y: y + 3, width: max(10, c2.maxX - tw - 8 - bx), height: 8)
            NSColor(white: 0, alpha: 0.45).setFill()
            NSBezierPath(roundedRect: br, xRadius: 4, yRadius: 4).fill()
            let f = CGFloat(min(1, max(0, v / mxv)))
            if f > 0 {
                NSGradient(colors: [rgb(1, 0.9, 0.45), rgb(0.95, 0.6, 0.15)])?
                    .draw(in: NSBezierPath(roundedRect: NSRect(x: br.minX, y: br.minY, width: max(8, br.width * f), height: br.height), xRadius: 4, yRadius: 4), angle: 0)
            }
            y -= barRow
        }

        // 第三栏：关键决定、任期大事、运行情况
        y = c3.maxY - 14
        func line3(_ s: String, _ c: NSColor, _ size: CGFloat = 10.5, _ w: NSFont.Weight = .semibold) {
            guard y > c3.minY + 2 else { return }
            hudText(s, x: c3.minX, y: y, maxW: c3.width, size: size, color: c, minScale: 0.85) { gameFont($0, w) }
            y -= 16
        }
        hudText(lz("🧭 关键决定"), x: c3.minX, y: y, maxW: c3.width, size: 11.5, color: gold) { gameFont($0, .heavy) }
        y -= 20
        let hl = rec.highlights ?? []
        if hl.isEmpty { line3(lz("（没有买卖产业、借钱或回答抉择卡）"), dim) }
        for h in hl.suffix(7) { line3("• " + h, white) }
        let ev = rec.events ?? []
        if !ev.isEmpty && y > c3.minY + 60 {
            y -= 4
            hudText(lz("⚡ 任期里的大事"), x: c3.minX, y: y, maxW: c3.width, size: 11.5, color: gold) { gameFont($0, .heavy) }
            y -= 20
            for e in ev.suffix(4) { line3("• " + e, e.contains("💥") || e.contains("😱") ? red : white) }
        }
        y -= 4
        if y > c3.minY + 40 {
            hudText(lz("⚙️ 运行情况"), x: c3.minX, y: y, maxW: c3.width, size: 11.5, color: gold) { gameFont($0, .heavy) }
            y -= 20
            let ops = (rec.ops ?? [:]).sorted { $0.value > $1.value }.prefix(5)
                .map { AIManager.label($0.key, [:]).trimmingCharacters(in: .whitespaces) + " ×\($0.value)" }.joined(separator: " · ")
            if !ops.isEmpty { line3(ops, white) }
            line3(lz("{0} 回合 · 无效操作 {1}/{2} · 狼 {3}（晚 {4}）· 抉择 {5}/{6}", rec.turns, rec.invalid, rec.actions, rec.wolves, rec.wolfLate,
                     rec.choicesMade, rec.choicesOffered), dim)
            line3(lz("Token {0} / {1} · 平均 {2} 秒 · 出错 {3}", fmt(rec.tin), fmt(rec.tout), String(format: "%.1f", rec.avgLatency),
                     rec.errors + rec.formatErrors), dim)
        }
        if !rec.lastThought.isEmpty && y > c3.minY + 20 {
            para("💭 " + rec.lastThought, NSRect(x: c3.minX, y: c3.minY, width: c3.width, height: y + 12 - c3.minY), 10, rgb(0.85, 0.78, 1))
        }
    }
}
