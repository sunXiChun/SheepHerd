// 放羊 · 游戏内设置页：点牧场右上角 ⚙️ 打开
// 分 5 页：牧场 · 玩法 · 季节 · 语言与存档 · 测试
import Cocoa

enum SetCtl {
    case toggle(Bool, () -> Void)
    case seg([String], Int, (Int) -> Void)
    case button(String, Bool, () -> Void)      // 文字, 是否是危险操作
    case info(String)                          // 只显示文字（比如版本号）
    case buttons([(String, Int, () -> Void)])  // 一排按钮：文字, 样式（0 普通 · 1 危险 · 2 浅色）
}

struct SetRow {
    let label: String
    let sub: String
    let ctl: SetCtl
}

/// 一行放不下时截断成「…」
func fitLine(_ s: String, _ font: NSFont, _ maxW: CGFloat) -> String {
    let a: [NSAttributedString.Key: Any] = [.font: font]
    if maxW <= 8 { return "" }
    if (s as NSString).size(withAttributes: a).width <= maxW { return s }
    var c = Array(s)
    while c.count > 1 {
        c.removeLast()
        let t = String(c).trimmingCharacters(in: .whitespaces) + "…"
        if (t as NSString).size(withAttributes: a).width <= maxW { return t }
    }
    return "…"
}

extension Game {
    var settingsTabs: [String] {
        var a = [lz("🖥 牧场"), lz("🎮 玩法"), lz("🌗 季节"), lz("🌐 语言与存档"), lz("ℹ️ 关于与隐私"), lz("💾 存档")]
        #if DEBUG
        a.append(lz("🧪 测试"))   // 只在开发版里有
        #endif
        return a
    }

    func openSettings(tab: Int? = nil) {
        guard !(aiControl && AIManager.shared.acting) else { return }
        rulesOpen = false
        mainOpen = false
        awayOpen = false
        settingsOpen = true
        if let t = tab { settingsTab = t }
        sfx("Tink", 0.2)
        onLevelChange?()
    }

    func closeSettings() {
        guard settingsOpen else { return }
        settingsOpen = false
        save()
        onLevelChange?()
    }

    func appSetting(_ a: String, _ v: Int = 0) { onSettingAction?(a, v) }

    func settingsRows(_ tab: Int) -> [SetRow] {
        switch tab {
        case 0:
            let alphas = [100, 80, 60, 40]
            let ai = alphas.firstIndex(of: Int((s.fieldAlpha * 100).rounded())) ?? -1
            return [
                SetRow(label: lz("被别的应用盖住就收起来"), sub: s.hideBadge ? lz("盖住 15% 以上就收成右上角的小图标；点小图标回来") : lz("要先打开下面的「右上角小图标」"),
                       ctl: .toggle(s.autoCollapse, { [weak self] in
                           guard let self = self else { return }
                           self.s.autoCollapse.toggle()
                           if self.s.autoCollapse { self.s.hideBadge = true }
                           self.save()
                       })),
                SetRow(label: lz("藏起来时显示右上角小图标"), sub: lz("点它叫回牧场；狼来了、有危险时会闪感叹号"),
                       ctl: .toggle(s.hideBadge, { [weak self] in
                           self?.s.hideBadge.toggle()
                           self?.save()
                       })),
                SetRow(label: lz("小图标闪的时候响一声"), sub: s.soundOn ? lz("新出现危险时响一次；狼一直没赶走，每 30 秒再提醒") : lz("游戏音效关着，要先在「玩法」里打开音效"),
                       ctl: .toggle(s.badgeSound, { [weak self] in
                           self?.s.badgeSound.toggle()
                           self?.save()
                           self?.sfx("Ping", 0.4)
                       })),
                SetRow(label: lz("在 Dock 里显示图标"), sub: lz("点 Dock 图标叫出牧场；关掉就只在菜单栏显示 🐑"),
                       ctl: .toggle(s.showDock, { [weak self] in self?.appSetting("dock") })),
                SetRow(label: lz("始终置顶"), sub: lz("牧场不会被其他窗口挡住"),
                       ctl: .toggle(s.pinnedOnTop, { [weak self] in self?.appSetting("pin") })),
                SetRow(label: lz("鼠标穿透"), sub: lz("鼠标会穿过牧场点到后面的窗口，但点不到羊、也拖不动；之后从菜单栏 🐑 打开设置"),
                       ctl: .toggle(s.clickThrough, { [weak self] in self?.appSetting("click") })),
                SetRow(label: lz("草原浓度"), sub: lz("草原背景有多不透明"),
                       ctl: .seg(alphas.map { "\($0)%" }, ai, { [weak self] i in
                           self?.s.fieldAlpha = Double(alphas[i]) / 100
                           self?.save()
                       })),
                SetRow(label: lz("牧场位置"), sub: lz("在屏幕上重新框一块地方放羊"),
                       ctl: .button(lz("重新圈地"), false, { [weak self] in self?.appSetting("select") })),
                SetRow(label: lz("放回原位"), sub: lz("回到屏幕底部的默认位置"),
                       ctl: .button(lz("放回底部"), false, { [weak self] in self?.appSetting("resetPos") })),
                SetRow(label: lz("隐藏牧场"), sub: lz("点牧场上的 🙈 也行；从 Dock 图标或菜单栏 🐑 叫回来"),
                       ctl: .button(lz("暂时隐藏"), false, { [weak self] in self?.appSetting("hide") })),
            ]
        case 1:
            let wolves = [1, 10, 15, 25, 45, 60]
            let markets = [2, 30, 45, 60, 90, 120]
            return [
                SetRow(label: lz("音效"), sub: lz("剪毛、卖羊、狼叫的声音"),
                       ctl: .toggle(s.soundOn, { [weak self] in
                           self?.s.soundOn.toggle()
                           self?.save()
                       })),
                SetRow(label: lz("狼来的间隔（分钟）"), sub: lz("季节还会再调整"),
                       ctl: .seg(wolves.map { "\($0)" }, wolves.firstIndex(of: Int(s.watchInterval / 60)) ?? -1, { [weak self] i in
                           self?.s.watchInterval = Double(wolves[i] * 60)
                           self?.s.watchElapsed = 0
                           self?.save()
                       })),
                SetRow(label: lz("集市间隔（分钟）"), sub: lz("集市营业时卖价 ×1.5"),
                       ctl: .seg(markets.map { "\($0)" }, markets.firstIndex(of: Int(s.marketInterval / 60)) ?? -1, { [weak self] i in
                           self?.s.marketInterval = Double(markets[i] * 60)
                           self?.s.marketElapsed = 0
                           self?.save()
                       })),
                SetRow(label: lz("暂停放羊"), sub: lz("开会时用：狼不来，时间不走"),
                       ctl: .toggle(paused, { [weak self] in self?.appSetting("pause") })),
            ]
        case 2:
            let seasons: [Season] = [.spring, .summer, .autumn, .winter]
            let si = demoStart != nil ? -1 : (seasonOverride.map { $0.rawValue + 1 } ?? 0)
            let hours = [63, 120, 181, 220]
            let hi = demoStart != nil ? -1 : (hourOverride.map { h in (hours.firstIndex { Double($0) / 10 == h } ?? -2) + 1 } ?? 0)
            return [
                SetRow(label: lz("季节跟随人生年份"), sub: lz("每年春夏秋冬各 15 分钟；关掉就跟真实日历走"),
                       ctl: .toggle(!s.calendarSeasons, { [weak self] in
                           self?.s.calendarSeasons.toggle()
                           self?.lastSeason = nil
                           self?.save()
                       })),
                SetRow(label: lz("预览季节"), sub: lz("只是看看，不影响玩法"),
                       ctl: .seg([lz("自动")] + seasons.map { $0.icon }, si, { [weak self] i in
                           self?.demoStart = nil
                           self?.seasonOverride = i == 0 ? nil : seasons[i - 1]
                       })),
                SetRow(label: lz("预览时间"), sub: lz("清晨 · 白天 · 黄昏 · 夜晚"),
                       ctl: .seg([lz("自动"), "🌅", "☀️", "🌇", "🌙"], hi, { [weak self] i in
                           self?.demoStart = nil
                           self?.hourOverride = i == 0 ? nil : Double(hours[i - 1]) / 10
                       })),
                SetRow(label: lz("快进演示"), sub: lz("48 秒过一天，每天换一季"),
                       ctl: .toggle(demoStart != nil, { [weak self] in
                           guard let self = self else { return }
                           self.demoStart = self.demoStart == nil ? Date() : nil
                       })),
            ]
        case 3:
            return [
                SetRow(label: "🌐 " + lz("语言") + " · Language · Langue", sub: Lang.current.restartNote,
                       ctl: .seg(Lang.allCases.map { $0.displayName }, Lang.allCases.firstIndex(of: Lang.current) ?? 0, { [weak self] i in
                           self?.appSetting("lang", i)
                       })),
                SetRow(label: lz("新手引导"), sub: lz("从头再看一遍怎么玩"),
                       ctl: .button(lz("重看"), false, { [weak self] in
                           self?.closeSettings()
                           self?.startTutorial()
                       })),
                SetRow(label: lz("游戏规则"), sub: lz("赚钱、损失、季节、产业……都写在这里"),
                       ctl: .button(lz("打开"), false, { [weak self] in
                           self?.closeSettings()
                           self?.openRules()
                       })),
                SetRow(label: lz("💾 存档"), sub: lz("像游戏机一样存几份人生：新建、读取、改名"),
                       ctl: .button(lz("打开"), false, { [weak self] in self?.settingsTab = 5 })),
                SetRow(label: lz("重新开始"), sub: lz("只清空当前存档；想保留现在的进度，先去「💾 存档」新建"),
                       ctl: .button(lz("重新开始…"), true, { [weak self] in self?.appSetting("restart") })),
                SetRow(label: lz("退出游戏"), sub: lz("进度会自动保存"),
                       ctl: .button(lz("退出"), true, { [weak self] in self?.appSetting("quit") })),
            ]
        case 4:
            return [
                SetRow(label: "🐑 " + AppInfo.name + " SheepHerd", sub: AppInfo.copyright.isEmpty ? lz("一款在 Mac 桌面上放羊、经营人生的游戏。") : AppInfo.copyright,
                       ctl: .info(lz("版本 {0}（{1}）", AppInfo.version, AppInfo.build))),
                SetRow(label: lz("🔒 隐私政策"), sub: lz("不收集任何个人数据，存档只保存在这台 Mac 上"),
                       ctl: .button(lz("查看"), false, { [weak self] in self?.appSetting("privacy") })),
                SetRow(label: lz("💬 技术支持与反馈"), sub: lz("遇到问题或有建议，联系我们"),
                       ctl: .button(lz("联系"), false, { [weak self] in self?.appSetting("support") })),
                SetRow(label: lz("🔔 通知"), sub: lz("狼来了、年终结算会发通知；可以在「系统设置 → 通知」里关掉"),
                       ctl: .info(Notifier.shared.useSystem ? lz("已开启") : lz("未开启"))),
            ]
        case 5:
            return slotRows()
        default:
            #if DEBUG
            return [
                SetRow(label: lz("🎴 抽一张抉择卡"), sub: lz("测试用"),
                       ctl: .button(lz("抽卡"), false, { [weak self] in
                           self?.closeSettings()
                           self?.drawCard(force: true)
                           self?.save()
                       })),
                SetRow(label: lz("🌪 本季天灾预警"), sub: lz("测试用"),
                       ctl: .button(lz("来一次"), false, { [weak self] in self?.appSetting("testDisaster") })),
                SetRow(label: lz("⚡ 人生大劫"), sub: lz("测试用"),
                       ctl: .button(lz("来一场"), false, { [weak self] in
                           self?.closeSettings()
                           self?.forceCatastrophe()
                       })),
                SetRow(label: lz("⏩ 快进 10 岁"), sub: lz("测试用"),
                       ctl: .button(lz("快进"), false, { [weak self] in self?.appSetting("skip10") })),
                SetRow(label: lz("🧾 今日账单"), sub: lz("测试用"),
                       ctl: .button(lz("出账单"), false, { [weak self] in
                           self?.closeSettings()
                           self?.showDailySummary(late: false)
                       })),
                SetRow(label: lz("📸 App Store 截图"), sub: lz("用游戏真实画面合成 5 张 2880×1800 截图（当前语言）"),
                       ctl: .button(lz("生成"), false, { [weak self] in self?.appSetting("storeShots") })),
            ]
            #else
            return []
            #endif
        }
    }
}

// MARK: - 牧场里的 ⚙️ 按钮和设置面板
extension PastureView {
    func drawSettingsButton(_ g: Game, t: CGFloat) {
        let base = guideBtnRect
        guard base.width > 0 else { return }
        let r = bounds.width < 460
            ? NSRect(x: base.minX, y: base.minY - base.height - 4, width: base.width, height: base.height)
            : NSRect(x: base.minX - base.width - 4, y: base.minY, width: base.width, height: base.height)
        settingsBtnRect = r
        let c = r.insetBy(dx: 4, dy: 4)
        rgb(0.4, 0.3, 0.2).setFill()
        NSBezierPath(ovalIn: c.offsetBy(dx: 0, dy: -2)).fill()
        let face = NSBezierPath(ovalIn: c)
        NSGradient(colors: [rgb(0.85, 0.88, 0.9), rgb(0.6, 0.65, 0.7)])?.draw(in: face, angle: -90)
        inkStroke(face, inkBrown, 1.8)
        drawEmoji("⚙️", at: NSPoint(x: c.midX, y: c.midY), size: 14, flip: false)
    }

    func settingsHoverTip(_ g: Game, _ hp: NSPoint) -> Bool {
        if settingsBtnRect.contains(hp) {
            pill(lz("⚙️ 设置"), fontSize: 10.5, anchor: NSPoint(x: settingsBtnRect.midX, y: settingsBtnRect.minY - 22), centered: true)
            return true
        }
        return false
    }

    /// 返回 true 表示点击已被处理
    func handleSettingsClick(_ g: Game, _ p: NSPoint) -> Bool {
        if g.settingsOpen {
            if let h = settingsHits.first(where: { $0.0.contains(p) }) {
                g.sfx("Tink", 0.2)
                h.1()
            } else if let i = settingsTabRects.firstIndex(where: { $0.contains(p) }) {
                g.settingsTab = i
                g.sfx("Tink", 0.2)
            } else if settingsCloseRect.contains(p) || !settingsCardRect.contains(p) {
                g.closeSettings()
            }
            return true
        }
        if hideBtnRect.contains(p) && g.tutorialStep == nil {
            g.appSetting("hide")
            return true
        }
        if settingsBtnRect.contains(p) && g.tutorialStep == nil && !g.rulesOpen && !g.mainOpen {
            g.openSettings()
            return true
        }
        return false
    }

    func drawSettings(_ g: Game, t: CGFloat) {
        let W = bounds.width, H = bounds.height
        NSColor(white: 0, alpha: 0.35).setFill()
        bounds.fill(using: .sourceOver)
        let cw = min(780, W - 20), ch = H - 14
        let card = NSRect(x: (W - cw) / 2, y: 7, width: cw, height: ch)
        settingsCardRect = card
        parchment(card, radius: 14)
        let brown = rgb(0.35, 0.2, 0.05)

        // 标题 + 分页
        let tabs = g.settingsTabs
        let sel = min(max(0, g.settingsTab), tabs.count - 1)
        let ty = card.maxY - 8 - 22
        var x = card.minX + 12
        if cw >= 560 {
            let title = lz("⚙️ 设置")
            let tf = handFont(14.5)
            (title as NSString).draw(at: NSPoint(x: x, y: ty + 3), withAttributes: [.font: tf, .foregroundColor: brown])
            x += (title as NSString).size(withAttributes: [.font: tf]).width + 16
        }
        let tabFont = gameFont(11.5, .bold)
        let full = tabs.reduce(CGFloat(0)) { $0 + ($1 as NSString).size(withAttributes: [.font: tabFont]).width + 24 }
        let short = x + full > card.maxX - 40
        settingsTabRects = []
        for (i, tab) in tabs.enumerated() {
            let label = short ? String(tab.split(separator: " ").first ?? "") : tab
            let w = (label as NSString).size(withAttributes: [.font: tabFont]).width + 18
            let r = NSRect(x: x, y: ty, width: w, height: 22)
            settingsTabRects.append(r)
            let tp = wobblyPath(r, radius: 11, amp: 0.45, seed: i * 17 + 5)
            if i == sel {
                NSGradient(colors: [rgb(1, 0.75, 0.3), rgb(0.9, 0.5, 0.1)])?.draw(in: tp, angle: -90)
                inkStroke(tp, inkBrown, 1.6)
                inkText(label, center: NSPoint(x: r.midX, y: r.midY), font: gameFont(11.5, .heavy), color: .white, outline: rgb(0.45, 0.22, 0.02))
            } else {
                rgb(0.95, 0.85, 0.65).setFill()
                tp.fill()
                inkStroke(tp, inkBrown.withAlphaComponent(0.6), 1.1)
                centered(label, in: r, size: 11.5, color: rgb(0.45, 0.28, 0.08), weight: .bold)
            }
            x += w + 6
        }
        settingsCloseRect = NSRect(x: card.maxX - 32, y: ty, width: 22, height: 22)
        let cbp = wobblyPath(settingsCloseRect, radius: 11, amp: 0.4, seed: 9)
        rgb(0.85, 0.55, 0.2).setFill()
        cbp.fill()
        inkStroke(cbp, inkBrown, 1.6)
        centered("✕", in: settingsCloseRect, size: 12, color: .white)

        // 设置项：宽的时候分两栏
        settingsHits = []
        let rows = g.settingsRows(sel)
        let area = NSRect(x: card.minX + 16, y: card.minY + 10, width: cw - 32, height: ty - 10 - (card.minY + 10))
        let cols = cw >= 620 && rows.count > 2 ? 2 : 1
        let perCol = (rows.count + cols - 1) / cols
        let colGap: CGFloat = 22
        let colW = (area.width - colGap * CGFloat(cols - 1)) / CGFloat(cols)
        let rowH = min(46, area.height / CGFloat(max(1, perCol)))
        let showSub = rowH >= 34
        for (k, row) in rows.enumerated() {
            let c = k / perCol, rI = k % perCol
            let rr = NSRect(x: area.minX + CGFloat(c) * (colW + colGap), y: area.maxY - CGFloat(rI + 1) * rowH, width: colW, height: rowH)
            // 隔行底色
            if rI % 2 == 0 {
                rgb(0.55, 0.38, 0.15, 0.07).setFill()
                NSBezierPath(roundedRect: rr.insetBy(dx: -6, dy: 1), xRadius: 8, yRadius: 8).fill()
            }
            let ctlW = drawControl(row.ctl, in: rr, t: t, measureOnly: true)
            let lw = rr.width - ctlW - 12
            let lf = gameFont(12.5, .heavy), sf = gameFont(10.5, .medium)
            if showSub {
                (fitLine(row.label, lf, lw) as NSString).draw(at: NSPoint(x: rr.minX + 4, y: rr.midY + 1), withAttributes: [.font: lf, .foregroundColor: brown])
                (fitLine(row.sub, sf, lw) as NSString).draw(at: NSPoint(x: rr.minX + 4, y: rr.midY - 15),
                                                           withAttributes: [.font: sf, .foregroundColor: rgb(0.45, 0.32, 0.18)])
            } else {
                let h = (row.label as NSString).size(withAttributes: [.font: lf]).height
                (fitLine(row.label, lf, lw) as NSString).draw(at: NSPoint(x: rr.minX + 4, y: rr.midY - h / 2), withAttributes: [.font: lf, .foregroundColor: brown])
            }
            _ = drawControl(row.ctl, in: rr, t: t, measureOnly: false)
        }
        if g.s.clickThrough {
            let note = lz("💡 鼠标穿透开着：关掉设置后就点不到牧场了，从菜单栏 🐑 →「⚙️ 设置…」再打开")
            let nf = gameFont(10, .semibold)
            (fitLine(note, nf, area.width) as NSString).draw(at: NSPoint(x: area.minX, y: card.minY + 4),
                                                            withAttributes: [.font: nf, .foregroundColor: rgb(0.7, 0.35, 0.1)])
        }
    }

    /// 画控件（靠右），返回控件宽度
    @discardableResult
    func drawControl(_ ctl: SetCtl, in rr: NSRect, t: CGFloat, measureOnly: Bool) -> CGFloat {
        let hp = game?.hoverPoint
        switch ctl {
        case .toggle(let on, let f):
            let w: CGFloat = 42, h: CGFloat = 22
            if measureOnly { return w }
            let r = NSRect(x: rr.maxX - w - 4, y: rr.midY - h / 2, width: w, height: h)
            let p = wobblyPath(r, radius: h / 2, amp: 0.4, seed: Int(r.minY))
            if on {
                NSGradient(colors: [rgb(0.5, 0.85, 0.35), rgb(0.25, 0.6, 0.18)])?.draw(in: p, angle: -90)
            } else {
                rgb(0.8, 0.74, 0.64).setFill()
                p.fill()
            }
            inkStroke(p, inkBrown, 1.5)
            let kd = h - 6
            let kx = on ? r.maxX - 3 - kd : r.minX + 3
            let knob = NSBezierPath(ovalIn: NSRect(x: kx, y: r.minY + 3, width: kd, height: kd))
            NSColor.white.setFill()
            knob.fill()
            inkStroke(knob, inkBrown.withAlphaComponent(0.7), 1.2)
            settingsHits.append((r.insetBy(dx: -6, dy: -4), f))
            return w
        case .seg(let opts, let cur, let f):
            let font = gameFont(11, .heavy)
            let ws = opts.map { max(30, ($0 as NSString).size(withAttributes: [.font: font]).width + 16) }
            let gap: CGFloat = 4
            let total = ws.reduce(0, +) + gap * CGFloat(max(0, opts.count - 1))
            if measureOnly { return total }
            var x = rr.maxX - total - 4
            let h: CGFloat = 22
            for (i, o) in opts.enumerated() {
                let r = NSRect(x: x, y: rr.midY - h / 2, width: ws[i], height: h)
                let p = wobblyPath(r, radius: 8, amp: 0.4, seed: i * 7 + Int(r.minY))
                let hover = hp.map { r.contains($0) } ?? false
                if i == cur {
                    NSGradient(colors: [rgb(1, 0.78, 0.3), rgb(0.9, 0.5, 0.1)])?.draw(in: p, angle: -90)
                    inkStroke(p, inkBrown, 1.5)
                    inkText(o, center: NSPoint(x: r.midX, y: r.midY), font: font, color: .white, outline: rgb(0.45, 0.22, 0.02))
                } else {
                    (hover ? rgb(1, 0.93, 0.75) : rgb(0.96, 0.88, 0.7)).setFill()
                    p.fill()
                    inkStroke(p, inkBrown.withAlphaComponent(0.55), 1.1)
                    centered(o, in: r, size: 11, color: rgb(0.45, 0.28, 0.08), weight: .heavy)
                }
                settingsHits.append((r, { f(i) }))
                x += ws[i] + gap
            }
            return total
        case .info(let s):
            let font = gameFont(11.5, .heavy)
            let w = (s as NSString).size(withAttributes: [.font: font]).width + 8
            if measureOnly { return w }
            let sz = (s as NSString).size(withAttributes: [.font: font])
            (s as NSString).draw(at: NSPoint(x: rr.maxX - w, y: rr.midY - sz.height / 2),
                                 withAttributes: [.font: font, .foregroundColor: rgb(0.45, 0.28, 0.08)])
            return w
        case .buttons(let list):
            let font = gameFont(11.5, .heavy)
            let ws = list.map { max(34, ($0.0 as NSString).size(withAttributes: [.font: font]).width + 20) }
            let gap: CGFloat = 6
            let total = ws.reduce(0, +) + gap * CGFloat(max(0, list.count - 1))
            if measureOnly { return total }
            var x = rr.maxX - total - 4
            for (k, b) in list.enumerated() {
                let r = NSRect(x: x, y: rr.midY - 13, width: ws[k], height: 26)
                let hover = hp.map { r.contains($0) } ?? false
                let pal: (NSColor, NSColor, NSColor) = b.1 == 1 ? (rgb(1, 0.6, 0.5), rgb(0.85, 0.3, 0.25), rgb(0.5, 0.12, 0.08))
                    : (b.1 == 2 ? (rgb(0.99, 0.94, 0.82), rgb(0.87, 0.77, 0.58), rgb(0.5, 0.33, 0.15))
                                : (rgb(1, 0.85, 0.45), rgb(0.92, 0.58, 0.16), rgb(0.45, 0.24, 0.04)))
                let face = inkButton(r, top: pal.0, bottom: pal.1, edge: pal.2, hover: hover, seed: Int(r.minX) * 3 + Int(r.minY))
                if b.1 == 2 {
                    inkText(b.0, center: NSPoint(x: face.midX, y: face.midY), font: font, color: rgb(0.32, 0.18, 0.06), outline: nil)
                } else {
                    inkText(b.0, center: NSPoint(x: face.midX, y: face.midY), font: font, color: .white, outline: pal.2)
                }
                settingsHits.append((r, b.2))
                x += ws[k] + gap
            }
            return total
        case .button(let title, let danger, let f):
            let font = gameFont(11.5, .heavy)
            let w = max(64, (title as NSString).size(withAttributes: [.font: font]).width + 24)
            if measureOnly { return w }
            let r = NSRect(x: rr.maxX - w - 4, y: rr.midY - 13, width: w, height: 26)
            let hover = hp.map { r.contains($0) } ?? false
            let face = danger
                ? inkButton(r, top: rgb(1, 0.6, 0.5), bottom: rgb(0.85, 0.3, 0.25), edge: rgb(0.5, 0.12, 0.08), hover: hover, seed: Int(r.minY))
                : inkButton(r, top: rgb(1, 0.85, 0.45), bottom: rgb(0.92, 0.58, 0.16), edge: rgb(0.45, 0.24, 0.04), hover: hover, seed: Int(r.minY))
            inkText(title, center: NSPoint(x: face.midX, y: face.midY), font: font, color: .white,
                    outline: danger ? rgb(0.5, 0.12, 0.08) : rgb(0.45, 0.24, 0.04))
            settingsHits.append((r, f))
            return w
        }
    }
}

// MARK: - 设置页里需要 App 来做的事
extension AppDelegate {
    func handleSetting(_ a: String, _ v: Int) {
        switch a {
        case "pin":
            togglePin()
        case "click":
            g.s.clickThrough.toggle()
            g.save()
            applyLevel()
        case "select":
            g.closeSettings()
            startSelection()
        case "resetPos":
            resetPosition()
        case "hide":
            hidePasture()
        case "dock":
            toggleDock()
        case "pause":
            togglePause()
        case "lang":
            let it = NSMenuItem()
            it.tag = v
            chooseLanguage(it)
        case "restart":
            g.closeSettings()
            resetGame()
        case "slotNew", "slotLoad", "slotDel", "slotRename":
            handleSlotSetting(a, v)
        case "quit":
            quit()
        case "privacy":
            g.closeSettings()
            showPrivacy()
        case "support":
            showSupport()
        #if DEBUG
        case "storeShots":
            g.closeSettings()
            makeStoreShots()
        #endif
        case "testDisaster":
            g.closeSettings()
            testDisaster()
        case "skip10":
            g.closeSettings()
            skipTenYears()
        default:
            break
        }
    }

    @objc func openSettingsMenu() {
        pastureHidden = false
        g.openSettings()
        applyLevel()
        NSApp.activate(ignoringOtherApps: true)
    }
}
