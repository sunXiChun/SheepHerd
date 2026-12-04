// 放羊 · 游戏内设置页：点牧场右上角 ⚙️ 打开
// 分 5 页：牧场 · 玩法 · 季节 · 语言与存档 · 测试
import Cocoa

enum SetCtl {
    case toggle(Bool, () -> Void)
    case seg([String], Int, (Int) -> Void)
    case button(String, Bool, () -> Void)      // 文字, 是否是危险操作
    case info(String)                          // 只显示文字（比如版本号）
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
    if GameIcons.textSize(s, with: a).width <= maxW { return s }
    var c = Array(s)
    while c.count > 1 {
        c.removeLast()
        let t = String(c).trimmingCharacters(in: .whitespaces) + "…"
        if GameIcons.textSize(t, with: a).width <= maxW { return t }
    }
    return "…"
}

func overlayTab(_ label: String, in r: NSRect, selected: Bool = false, hover: Bool = false,
                enabled: Bool = true, onPaper: Bool = true, size: CGFloat = 11) {
    let path = NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7)
    let line: NSColor
    let color: NSColor
    if selected {
        (hover ? PastureUI.cream : PastureUI.honey).setFill()
        line = PastureUI.ink.withAlphaComponent(0.76)
        color = PastureUI.ink
    } else if onPaper {
        (hover && enabled ? PastureUI.paper : PastureUI.paperShadow.withAlphaComponent(0.60)).setFill()
        line = PastureUI.mutedInk.withAlphaComponent(enabled ? 0.34 : 0.16)
        color = PastureUI.mutedInk.withAlphaComponent(enabled ? 1 : 0.55)
    } else {
        PastureUI.cream.withAlphaComponent(hover && enabled ? 0.16 : 0.07).setFill()
        line = PastureUI.cream.withAlphaComponent(enabled ? 0.24 : 0.12)
        color = PastureUI.cream.withAlphaComponent(enabled ? 1 : 0.48)
    }
    path.fill()
    line.setStroke()
    path.lineWidth = 1
    path.stroke()
    let font = gameFont(size, selected ? .heavy : .semibold)
    let title = fitLine(label, font, max(0, r.width - 10))
    inkText(title, center: NSPoint(x: r.midX, y: r.midY), font: font, color: color, outline: nil)
}

func overlayDivider(_ r: NSRect, y: CGFloat) {
    PastureUI.mutedInk.withAlphaComponent(0.25).setFill()
    NSRect(x: r.minX + 12, y: y, width: max(0, r.width - 24), height: 1).fill()
}

extension Game {
    var settingsTabs: [String] {
        var a = [lz("🖥 牧场"), lz("🎮 玩法"), lz("🌗 季节"), lz("🌐 语言与存档"), lz("ℹ️ 关于与隐私")]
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
                SetRow(label: lz("在 Dock 里显示图标"), sub: lz("点 Dock 图标叫出牧场；关掉就只在菜单栏显示 🐑"),
                       ctl: .toggle(s.showDock, { [weak self] in self?.appSetting("dock") })),
                SetRow(label: lz("始终置顶"), sub: lz("牧场不会被其他窗口挡住"),
                       ctl: .toggle(s.pinnedOnTop, { [weak self] in self?.appSetting("pin") })),
                SetRow(label: lz("鼠标穿透"), sub: lz("不挡桌面图标，但点不到羊；之后从菜单栏 🐑 打开设置"),
                       ctl: .toggle(s.clickThrough, { [weak self] in self?.appSetting("click") })),
                SetRow(label: lz("草原浓度"), sub: lz("草原背景有多不透明"),
                       ctl: .seg(alphas.map { "\($0)%" }, ai, { [weak self] i in
                           self?.s.fieldAlpha = Double(alphas[i]) / 100
                           self?.save()
                       })),
                SetRow(label: lz("牧场位置"), sub: lz("右下角「🗺 圈地」也行；平时按住空白处就能拖动"),
                       ctl: .button(lz("重新圈地"), false, { [weak self] in self?.appSetting("select") })),
                SetRow(label: lz("放回原位"), sub: lz("回到屏幕底部，推荐的大小"),
                       ctl: .button(lz("放回底部"), false, { [weak self] in self?.appSetting("resetPos") })),
                SetRow(label: lz("隐藏牧场"), sub: lz("点牧场上的 🙈 也行；从 Dock 图标或菜单栏 🐑 叫回来"),
                       ctl: .button(lz("暂时隐藏"), false, { [weak self] in self?.appSetting("hide") })),
                SetRow(label: lz("藏起来时显示小图标"), sub: lz("屏幕右上角一只小羊，点一下牧场就回来；出事了会闪"),
                       ctl: .toggle(s.hideBadge, { [weak self] in self?.appSetting("badge") })),
                SetRow(label: lz("被挡住时自动收起"), sub: lz("别的应用窗口挡住牧场时，自动收成右上角的小羊图标"),
                       ctl: .toggle(s.autoCollapse, { [weak self] in self?.appSetting("autoCollapse") })),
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
                SetRow(label: lz("狼来时浮上来"), sub: lz("狼来了，牧场浮到最前面提醒 10 秒"),
                       ctl: .toggle(s.wolfPopUp, { [weak self] in
                           self?.s.wolfPopUp.toggle()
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
                SetRow(label: lz("暂停放羊"), sub: lz("右下角「⏸ 暂停」也行：狼不来、账单不涨、人生时钟停住"),
                       ctl: .toggle(paused, { [weak self] in self?.appSetting("pause") })),
                SetRow(label: lz("😴 走开 10 分钟自动暂停"), sub: lz("合上电脑、锁屏、睡眠、退出游戏时总会自动暂停；羊照常长大（最多按 8 小时算）"),
                       ctl: .toggle(s.autoPauseIdle, { [weak self] in
                           self?.s.autoPauseIdle.toggle()
                           self?.save()
                       })),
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
                SetRow(label: lz("重新开始"), sub: lz("羊群、金币、称号清空，设置保留"),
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
        iconButton("⚙️", in: r.insetBy(dx: 4, dy: 4), accent: rgb(0.59, 0.73, 0.69),
                   hover: g.hoverPoint.map(r.contains) ?? false, active: g.settingsOpen)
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
        let brown = PastureUI.ink
        let hovered = g.hoverPoint

        // 标题 + 分页
        let tabs = g.settingsTabs
        let sel = min(max(0, g.settingsTab), tabs.count - 1)
        let ty = card.maxY - 8 - 22
        var x = card.minX + 12
        let tabFont = gameFont(11.5, .heavy)
        let tabAttrs: [NSAttributedString.Key: Any] = [.font: tabFont]
        let full = tabs.reduce(CGFloat(0)) { $0 + max(26, GameIcons.textSize($1, with: tabAttrs).width + 16) + 6 }
        let title = lz("⚙️ 设置")
        let titleAttrs: [NSAttributedString.Key: Any] = [.font: handFont(14.5), .foregroundColor: brown]
        let titleWidth = GameIcons.textSize(title, with: titleAttrs).width + 16
        if x + titleWidth + full <= card.maxX - 42 {
            GameIcons.drawText(title, at: NSPoint(x: x, y: ty + 3), with: titleAttrs)
            x += titleWidth
        }
        let short = x + full > card.maxX - 42
        settingsTabRects = []
        for (i, tab) in tabs.enumerated() {
            let label = short ? String(tab.split(separator: " ").first ?? "") : tab
            let w = max(26, GameIcons.textSize(label, with: tabAttrs).width + 16)
            let r = NSRect(x: x, y: ty, width: w, height: 22)
            settingsTabRects.append(r)
            overlayTab(label, in: r, selected: i == sel, hover: hovered.map(r.contains) ?? false, size: 11.5)
            x += w + 6
        }
        settingsCloseRect = NSRect(x: card.maxX - 32, y: ty, width: 22, height: 22)
        overlayTab("✕", in: settingsCloseRect, hover: hovered.map(settingsCloseRect.contains) ?? false, size: 12)
        overlayDivider(card, y: ty - 5)

        // 设置项：宽的时候分两栏
        settingsHits = []
        let rows = g.settingsRows(sel)
        let footer: CGFloat = g.s.clickThrough ? 24 : 10
        let area = NSRect(x: card.minX + 16, y: card.minY + footer, width: cw - 32,
                          height: ty - 10 - (card.minY + footer))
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
                PastureUI.paperShadow.withAlphaComponent(0.42).setFill()
                NSBezierPath(roundedRect: rr.insetBy(dx: -6, dy: 2), xRadius: 7, yRadius: 7).fill()
            }
            let ctlW = drawControl(row.ctl, in: rr, t: t, measureOnly: true)
            let lw = rr.width - ctlW - 12
            let lf = gameFont(12.5, .heavy), sf = gameFont(10.5, .medium)
            let label = fitLine(row.label, lf, lw)
            let labelAttrs: [NSAttributedString.Key: Any] = [.font: lf, .foregroundColor: brown]
            let labelY = showSub ? rr.midY + 1 : rr.midY - GameIcons.textSize(label, with: labelAttrs).height / 2
            GameIcons.drawText(label, at: NSPoint(x: rr.minX + 4, y: labelY), with: labelAttrs)
            if showSub {
                GameIcons.drawText(fitLine(row.sub, sf, lw), at: NSPoint(x: rr.minX + 4, y: rr.midY - 15),
                                   with: [.font: sf, .foregroundColor: PastureUI.mutedInk])
            }
            _ = drawControl(row.ctl, in: rr, t: t, measureOnly: false)
        }
        if g.s.clickThrough {
            let note = lz("💡 鼠标穿透开着：关掉设置后就点不到牧场了，从菜单栏 🐑 →「⚙️ 设置…」再打开")
            let nf = gameFont(10, .semibold)
            GameIcons.drawText(fitLine(note, nf, area.width), at: NSPoint(x: area.minX, y: card.minY + 5),
                               with: [.font: nf, .foregroundColor: rgb(0.61, 0.31, 0.11)])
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
            let p = NSBezierPath(roundedRect: r, xRadius: h / 2, yRadius: h / 2)
            (on ? PastureUI.fieldShadow : PastureUI.paperShadow).setFill()
            p.fill()
            PastureUI.mutedInk.withAlphaComponent(on ? 0.75 : 0.48).setStroke()
            p.lineWidth = 1
            p.stroke()
            let kd = h - 6
            let kx = on ? r.maxX - 3 - kd : r.minX + 3
            let knob = NSBezierPath(ovalIn: NSRect(x: kx, y: r.minY + 3, width: kd, height: kd))
            PastureUI.cream.setFill()
            knob.fill()
            PastureUI.ink.withAlphaComponent(0.52).setStroke()
            knob.lineWidth = 0.75
            knob.stroke()
            settingsHits.append((r.insetBy(dx: -6, dy: -4), f))
            return w
        case .seg(let opts, let cur, let f):
            let font = gameFont(11, .heavy)
            let ws = opts.map { max(30, GameIcons.textSize($0, with: [.font: font]).width + 16) }
            let gap: CGFloat = 4
            let total = ws.reduce(0, +) + gap * CGFloat(max(0, opts.count - 1))
            if measureOnly { return total }
            var x = rr.maxX - total - 4
            let h: CGFloat = 22
            for (i, o) in opts.enumerated() {
                let r = NSRect(x: x, y: rr.midY - h / 2, width: ws[i], height: h)
                let hover = hp.map { r.contains($0) } ?? false
                overlayTab(o, in: r, selected: i == cur, hover: hover)
                settingsHits.append((r, { f(i) }))
                x += ws[i] + gap
            }
            return total
        case .info(let s):
            let font = gameFont(11.5, .heavy)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: PastureUI.mutedInk]
            let sz = GameIcons.textSize(s, with: attrs)
            let w = sz.width + 8
            if measureOnly { return w }
            GameIcons.drawText(s, at: NSPoint(x: rr.maxX - w, y: rr.midY - sz.height / 2), with: attrs)
            return w
        case .button(let title, let danger, let f):
            let font = gameFont(11.5, .heavy)
            let w = max(64, GameIcons.textSize(title, with: [.font: font]).width + 24)
            if measureOnly { return w }
            let r = NSRect(x: rr.maxX - w - 4, y: rr.midY - 13, width: w, height: 26)
            let hover = hp.map { r.contains($0) } ?? false
            let face = danger
                ? inkButton(r, top: rgb(0.77, 0.34, 0.25), bottom: rgb(0.60, 0.23, 0.16), edge: rgb(0.43, 0.19, 0.13), hover: hover, seed: Int(r.minY))
                : inkButton(r, top: PastureUI.cream, bottom: PastureUI.honey, edge: PastureUI.mutedInk, hover: hover, seed: Int(r.minY))
            inkText(title, center: NSPoint(x: face.midX, y: face.midY), font: font,
                    color: danger ? PastureUI.cream : PastureUI.ink, outline: nil)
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
            guard !(g.aiControl && AIManager.shared.acting) else { return }
            g.closeSettings()
            startSelection(firstRun: false)
        case "resetPos":
            resetPosition()
        case "hide":
            hidePasture()
        case "badge":
            toggleHideBadge()
        case "autoCollapse":
            toggleAutoCollapse()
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
        case "quit":
            quit()
        case "privacy":
            g.closeSettings()
            showPrivacy()
        case "support":
            showSupport()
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
