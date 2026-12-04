// 放羊 · Dock 图标和 Mac 菜单栏
// • Dock 里有图标：点一下把牧场叫出来（藏起来了就显示，没藏就浮到最前 30 秒）
// • 右键 Dock 图标：显示 / 隐藏牧场、打开财富庄园、设置、分享……
// • 狼来了、有待抉择的卡时，Dock 图标上有角标
// • 应用激活时，屏幕顶部有标准的 Mac 菜单（关于、设置 ⌘,、退出 ⌘Q……）
// • 设置里可以关掉 Dock 图标，回到只在菜单栏显示
import Cocoa

func gameMenuItem(_ title: String, action: Selector?, keyEquivalent: String = "") -> NSMenuItem {
    var label = title
    var icon: NSImage?
    if let first = title.first, title.count > 1, let image = GameIcons.image(String(first), size: 17) {
        icon = image
        label = title.dropFirst().trimmingCharacters(in: .whitespaces)
    }
    let item = NSMenuItem(title: label, action: action, keyEquivalent: keyEquivalent)
    item.image = icon
    if label.contains(where: { GameIcons.hasVector(String($0)) }) {
        item.attributedTitle = gameAttributedText(label, attributes: [.font: NSFont.menuFont(ofSize: 0)])
    }
    return item
}

extension AppDelegate {
    // MARK: Dock 显示与否
    func applyDockPolicy() {
        let want: NSApplication.ActivationPolicy = g.s.showDock ? .regular : .accessory
        if NSApp.activationPolicy() != want {
            NSApp.setActivationPolicy(want)
            if want == .regular { NSApp.activate(ignoringOtherApps: false) }
        }
        if !g.s.showDock { NSApp.dockTile.badgeLabel = nil }
        // 切换之后窗口层级要重新摆一下
        DispatchQueue.main.async { [weak self] in self?.applyLevel() }
    }

    func toggleDock() {
        g.s.showDock.toggle()
        g.save()
        applyDockPolicy()
        g.say(g.s.showDock ? lz("🐑 Dock 里有图标了：点它就能叫出牧场") : lz("🐑 Dock 图标收起来了：从屏幕顶部菜单栏的 🐑 打开游戏"), 5)
    }

    /// Dock 图标角标：狼来了 > 待抉择 > 快车道告急 > 有没看到的坏消息
    func updateDockBadge() {
        guard g.s.showDock else { return }
        let b: String?
        if g.aiControl { b = "AI" }
        else if g.wolfActive { b = "!" }
        else if g.choice != nil { b = "1" }
        else if g.s.fastTrack && g.s.ftGrace > 0 { b = "!" }
        else if g.feedUnseenBad { b = String(max(1, g.feedUnseen)) }
        else { b = nil }
        if NSApp.dockTile.badgeLabel != b { NSApp.dockTile.badgeLabel = b }
    }

    // MARK: 隐藏 / 显示牧场
    func hidePasture() {
        if g.settingsOpen { g.closeSettings() }
        if g.rulesOpen { g.closeRules() }
        if g.mainOpen { g.closeMain() }
        pastureHidden = true
        AutoCollapse.auto = false
        pastureWindow?.orderOut(nil)
        g.sfx("Pop", 0.25)
        // 前 3 次告诉玩家怎么找回来
        if g.s.hideTips < 3 {
            g.s.hideTips += 1
            g.onNotify?(lz("🙈 牧场藏起来了"), g.s.hideBadge ? lz("点屏幕右上角的小羊图标就能回来") : g.s.showDock ? lz("点 Dock 里的放羊图标，或菜单栏的 🐑 →「显示牧场」就能回来")
                                                     : lz("点菜单栏的 🐑 →「显示牧场」就能回来"))
        }
        g.save()
    }

    func showPastureAgain() {
        pastureHidden = false
        AutoCollapse.auto = false
        AutoCollapse.coveredSince = nil
        AutoCollapse.graceUntil = Date().addingTimeInterval(3)   // 刚回来先别急着判断被挡住
        applyLevel()
        pastureView?.needsDisplay = true
    }

    @objc func togglePastureMenu() { pastureHidden ? showPastureAgain() : hidePasture() }

    // MARK: 点 Dock 图标
    @objc func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if pastureHidden {
            let urgent = g.hideAlerts.contains(where: { $0.urgent })
            showPastureAgain()
            if urgent { showUrgentAlerts() } else { g.say(lz("👋 牧场回来了"), 3) }
        } else {
            peekFor(seconds: 30)
        }
        return false
    }

    // MARK: 右键 Dock 图标
    @objc func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let m = NSMenu()
        m.autoenablesItems = false
        func item(_ t: String, _ sel: Selector, enabled: Bool = true) {
            let it = gameMenuItem(t, action: sel)
            it.target = self
            it.isEnabled = enabled
            m.addItem(it)
        }
        if g.wolfActive { item(lz("🐕 赶狼！"), #selector(patrol)) }
        item(pastureHidden ? lz("👀 显示牧场") : lz("🙈 隐藏牧场"), #selector(togglePastureMenu))
        item(lz("👀 看一眼牧场（浮到最前 30 秒）"), #selector(peek), enabled: !pastureHidden)
        item(lz("🗺 重新圈地"), #selector(startSelectionMenu))
        item(g.feedUnseen > 0 ? lz("📮 你不在的时候（{0} 条新动态）", g.feedUnseen) : lz("📮 你不在的时候"), #selector(openAwayMenu))
        m.addItem(.separator())
        item(lz("🏆 财富庄园"), #selector(openWealth))
        item(lz("🏪 产业"), #selector(openBiz))
        item(lz("🌟 梦想与人生阶段"), #selector(openDream))
        item(lz("🎯 人生主线"), #selector(openMainQuest))
        item(g.aiControl ? lz("🤖 AI 经理人在经营（点开看）") : lz("🤖 AI 经理人 · 大模型评测"), #selector(openAITab))
        let share = gameMenuItem(lzk("📤 分享我的草原人生"), action: nil)
        share.submenu = makeShareMenu(target: self, action: #selector(shareTagged(_:)))
        m.addItem(share)
        m.addItem(.separator())
        item(g.paused ? lz("▶️ 继续放羊") : lz("⏸ 暂停（开会时）"), #selector(togglePause))
        item(lz("⚙️ 设置…"), #selector(openSettingsMenu))
        return m
    }

    // MARK: 屏幕顶部的 Mac 菜单
    func buildMainMenu() {
        let main = NSMenu()
        func sub(_ title: String, _ build: (NSMenu) -> Void) {
            let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title)
            build(m)
            it.submenu = m
            main.addItem(it)
        }
        /// chain = true：交给当前窗口处理（比如 ⌘W 关闭窗口）
        func add(_ m: NSMenu, _ t: String, _ sel: Selector?, _ key: String = "", mods: NSEvent.ModifierFlags = [.command],
                 target: AnyObject? = nil, chain: Bool = false) {
            let it = gameMenuItem(t, action: sel, keyEquivalent: key)
            it.keyEquivalentModifierMask = mods
            it.target = chain ? nil : (target ?? self)
            m.addItem(it)
        }
        let name = AppInfo.name
        sub(name) { m in
            add(m, lz("关于{0}", name), #selector(showAbout))
            m.addItem(.separator())
            add(m, lz("设置…"), #selector(openSettingsMenu), ",")
            m.addItem(.separator())
            add(m, lz("🙈 隐藏 / 👀 显示牧场"), #selector(togglePastureMenu), "j")
            add(m, lz("隐藏{0}", name), #selector(NSApplication.hide(_:)), "h", target: NSApp)
            add(m, lz("隐藏其他"), #selector(NSApplication.hideOtherApplications(_:)), "h", mods: [.command, .option], target: NSApp)
            add(m, lz("全部显示"), #selector(NSApplication.unhideAllApplications(_:)), target: NSApp)
            m.addItem(.separator())
            add(m, lz("退出{0}", name), #selector(quit), "q")
        }
        sub(lz("游戏")) { m in
            add(m, lz("🏆 财富庄园"), #selector(openWealth), "1")
            add(m, lz("📒 账本"), #selector(openLedger), "2")
            add(m, lz("📈 行情"), #selector(openMarket), "3")
            add(m, lz("🏪 产业"), #selector(openBiz), "4")
            add(m, lz("🏦 银行"), #selector(openBank), "5")
            add(m, lz("🛡 风险与保险"), #selector(openRisk), "6")
            add(m, lz("❤️ 人生"), #selector(openLife), "7")
            add(m, lz("🌟 梦想与人生阶段"), #selector(openDream), "8")
            add(m, lz("📖 日记与感悟"), #selector(openJournal), "9")
            add(m, lz("🤖 AI 经理人"), #selector(openAITab), "0")
            m.addItem(.separator())
            add(m, lz("🎯 人生主线"), #selector(openMainQuest), "l")
            add(m, lz("📮 你不在的时候"), #selector(openAwayMenu), "e")
            let share = gameMenuItem(lzk("📤 分享我的草原人生"), action: nil)
            share.submenu = makeShareMenu(target: self, action: #selector(shareTagged(_:)))
            m.addItem(share)
            m.addItem(.separator())
            add(m, lz("⏸ 暂停 / ▶️ 继续"), #selector(togglePause), "p")
        }
        sub(lz("窗口")) { m in
            add(m, lz("关闭窗口"), #selector(NSWindow.performClose(_:)), "w", chain: true)
            add(m, lz("👀 看一眼牧场（浮到最前 30 秒）"), #selector(peek), "k")
            add(m, lz("🗺 重新圈地"), #selector(startSelectionMenu), "r", mods: [.command, .shift])
        }
        sub(lz("帮助")) { m in
            add(m, lz("📜 游戏规则"), #selector(openRules))
            add(m, lz("📖 新手引导"), #selector(showTutorial))
            m.addItem(.separator())
            add(m, lz("🔒 隐私政策"), #selector(showPrivacy))
            add(m, lz("💬 技术支持与反馈"), #selector(showSupport))
        }
        NSApp.mainMenu = main
    }
}

// MARK: - 牧场上的 🙈 隐藏按钮（在 ⚙️ 旁边）
extension PastureView {
    func drawHideButton(_ g: Game, t: CGFloat) {
        let base = settingsBtnRect
        guard base.width > 0 else { hideBtnRect = .zero; return }
        let r = bounds.width < 460
            ? NSRect(x: base.minX, y: base.minY - base.height - 4, width: base.width, height: base.height)
            : NSRect(x: base.minX - base.width - 4, y: base.minY, width: base.width, height: base.height)
        hideBtnRect = r
        let hover = g.hoverPoint.map { r.contains($0) } ?? false
        iconButton("🙈", in: r, accent: PastureUI.sage, hover: hover)
    }

    func hideHoverTip(_ g: Game, _ hp: NSPoint) -> Bool {
        guard hideBtnRect.contains(hp) else { return false }
        pill(g.s.showDock ? lz("🙈 隐藏牧场 · 点 Dock 图标就能回来") : lz("🙈 隐藏牧场 · 从菜单栏 🐑 就能回来"), fontSize: 10.5,
             anchor: NSPoint(x: hideBtnRect.midX, y: hideBtnRect.minY - 22), centered: true)
        return true
    }
}
