// 放羊 · 💾 多存档（像 Switch 一样）
// • 现在玩的这一份叫「当前存档」；新建存档时，当前这份原样保留，开始新的一生；后悔了随时读回来
// • 没在玩的存档时间是停住的：读回来时，羊、钱、年龄都和离开时一样
// • 牧场位置、音效、Dock 图标这些「这台 Mac 上的设置」不跟着存档走，切换存档也不会变
// • 最多 6 个存档；AI 经理人在经营 / 评测时不能切换
import Cocoa

struct SlotMeta: Codable {
    var id: String
    var num: Int
    var name: String          // 空 = 用默认名「存档 N」
    var created: Double
    var updated: Double
    var age: Int
    var wealth: Int
    var level: Int
    var lives: Int
    var retired: Bool

    var displayName: String { name.isEmpty ? lz("存档 {0}", num) : name }
}

enum Slots {
    static let metaKey = "SheepHerdSlots.v1"
    static let activeKey = "SheepHerdSlots.active"
    static let counterKey = "SheepHerdSlots.counter"
    static let maxCount = 6
    static func dataKey(_ id: String) -> String { "SheepHerdSlot." + id }

    static var metas: [SlotMeta] = {
        guard let d = UserDefaults.standard.data(forKey: metaKey),
              let m = try? JSONDecoder().decode([SlotMeta].self, from: d) else { return [] }
        return m
    }()
    static var activeId: String = UserDefaults.standard.string(forKey: activeKey) ?? ""

    static func nextNum() -> Int {
        let n = max(UserDefaults.standard.integer(forKey: counterKey), metas.map { $0.num }.max() ?? 0) + 1
        UserDefaults.standard.set(n, forKey: counterKey)
        return n
    }

    static func persist() {
        if let d = try? JSONEncoder().encode(metas) { UserDefaults.standard.set(d, forKey: metaKey) }
        UserDefaults.standard.set(activeId, forKey: activeKey)
    }

    static let dateFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M/d HH:mm"
        return f
    }()
}

extension Game {
    var activeSlotIndex: Int? { Slots.metas.firstIndex { $0.id == Slots.activeId } }

    /// AI 经理人在经营、AI 沙盘评测还没恢复你的农场时，不能动存档
    var canSwitchSlots: Bool {
        !aiControl && UserDefaults.standard.data(forKey: AIManager.K.backup) == nil
    }

    func makeSlotMeta(id: String, num: Int, name: String, created: Double) -> SlotMeta {
        SlotMeta(id: id, num: num, name: name, created: created, updated: Date().timeIntervalSince1970,
                 age: age, wealth: wealth, level: levelIndex, lives: s.lives.count + (s.retired ? 0 : 1), retired: s.retired)
    }

    /// 启动时：第一次用存档功能，把现在这一份登记成「存档 1」
    func ensureSlots() {
        guard activeSlotIndex == nil else { return }
        let id = UUID().uuidString
        Slots.metas.append(makeSlotMeta(id: id, num: Slots.nextNum(), name: "", created: Date().timeIntervalSince1970))
        Slots.activeId = id
        Slots.persist()
    }

    /// 更新当前存档的概要（年龄、净资产……）
    func refreshActiveMeta(persist: Bool) {
        guard let i = activeSlotIndex else { return }
        let m = Slots.metas[i]
        Slots.metas[i] = makeSlotMeta(id: m.id, num: m.num, name: m.name, created: m.created)
        if persist { Slots.persist() }
    }

    /// 把当前这一份收进它自己的存档格子
    func stashActiveSlot() {
        save()
        if let d = UserDefaults.standard.data(forKey: Game.key) { UserDefaults.standard.set(d, forKey: Slots.dataKey(Slots.activeId)) }
        refreshActiveMeta(persist: true)
    }

    /// 这台 Mac 上的设置：不跟着存档走
    func carryDeviceSettings(from o: GameState, into n: inout GameState) {
        n.pasture = o.pasture
        n.pinnedOnTop = o.pinnedOnTop
        n.clickThrough = o.clickThrough
        n.fieldAlpha = o.fieldAlpha
        n.soundOn = o.soundOn
        n.wolfPopUp = o.wolfPopUp
        n.showDock = o.showDock
        n.hideBadge = o.hideBadge
        n.badgeSound = o.badgeSound
        n.badgePos = o.badgePos
        n.winVersion = o.winVersion
        n.hideTips = o.hideTips
        n.tutorialDone = o.tutorialDone
        n.tutorialVersion = o.tutorialVersion
    }

    func slotBlockedSay() {
        say(lz("🤖 AI 经理人在经营或评测中，结束后才能切换存档"), 5)
        sfx("Funk", 0.25)
    }

    // MARK: 新建 / 读取 / 删除 / 改名
    func slotNew() {
        guard canSwitchSlots else { slotBlockedSay(); return }
        guard Slots.metas.count < Slots.maxCount else {
            say(lz("💾 最多 {0} 个存档，先删掉一个不要的", Slots.maxCount), 5)
            sfx("Funk", 0.25)
            return
        }
        ensureSlots()
        let oldName = Slots.metas[activeSlotIndex ?? 0].displayName
        stashActiveSlot()
        let old = s
        newGame(keepSettings: true)
        var st = s
        carryDeviceSettings(from: old, into: &st)
        let id = UUID().uuidString
        Slots.activeId = id
        aiLoadState(st)
        let num = Slots.nextNum()
        Slots.metas.append(makeSlotMeta(id: id, num: num, name: "", created: Date().timeIntervalSince1970))
        Slots.persist()
        banner(lz("💾 新存档「{0}」开张了！\n「{1}」原样保留，在 ⚙️ 设置 → 💾 存档里随时能读回来", lz("存档 {0}", num), oldName), 7)
        sfx("Hero", 0.4)
    }

    func slotLoad(_ i: Int) {
        guard canSwitchSlots else { slotBlockedSay(); return }
        guard Slots.metas.indices.contains(i), Slots.metas[i].id != Slots.activeId else { return }
        let target = Slots.metas[i]
        guard let d = UserDefaults.standard.data(forKey: Slots.dataKey(target.id)),
              var st = try? JSONDecoder().decode(GameState.self, from: d) else {
            say(lz("💾 这个存档读不出来了"), 5)
            sfx("Funk", 0.25)
            return
        }
        let oldName = Slots.metas[activeSlotIndex ?? 0].displayName
        stashActiveSlot()
        carryDeviceSettings(from: s, into: &st)
        Slots.activeId = target.id
        aiLoadState(st)
        refreshActiveMeta(persist: true)
        banner(lz("💾 读取了「{0}」：{1} 岁 · 净资产 {2}\n「{3}」已经存好", target.displayName, age, fmt(wealth), oldName), 6)
        sfx("Glass", 0.4)
    }

    func slotDelete(_ i: Int) {
        guard Slots.metas.indices.contains(i), Slots.metas[i].id != Slots.activeId else { return }
        let m = Slots.metas.remove(at: i)
        UserDefaults.standard.removeObject(forKey: Slots.dataKey(m.id))
        Slots.persist()
        say(lz("🗑 删掉了「{0}」", m.displayName), 4)
    }

    func slotRename(_ i: Int, _ name: String) {
        guard Slots.metas.indices.contains(i) else { return }
        Slots.metas[i].name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
        Slots.persist()
    }

    // MARK: 设置页里的「💾 存档」
    func slotRows() -> [SetRow] {
        if activeSlotIndex == nil { ensureSlots() }
        refreshActiveMeta(persist: false)
        var rows: [SetRow] = []
        let blocked = !canSwitchSlots
        if blocked {
            rows.append(SetRow(label: lz("🤖 AI 经理人在经营或评测中"), sub: lz("结束后才能新建、读取存档"), ctl: .info("")))
        }
        for (i, m) in Slots.metas.enumerated() {
            let active = m.id == Slots.activeId
            let lvName = levels[min(max(0, m.level), levels.count - 1)].name
            let when = active ? lz("正在玩") : Slots.dateFmt.string(from: Date(timeIntervalSince1970: m.updated))
            let sub = lz("Lv{0} {1} · {2} 岁 · 净资产 {3} · 第 {4} 世", m.level + 1, lvName, m.age, fmt(m.wealth), m.lives)
                + (m.retired ? lz(" · 已退休") : "") + " · " + when
            var btns: [(String, Int, () -> Void)] = []
            if !active && !blocked { btns.append((lz("读取"), 0, { [weak self] in self?.appSetting("slotLoad", i) })) }
            btns.append(("✏️", 2, { [weak self] in self?.appSetting("slotRename", i) }))
            if !active { btns.append(("🗑", 1, { [weak self] in self?.appSetting("slotDel", i) })) }
            rows.append(SetRow(label: (active ? "▶ " : "💾 ") + m.displayName, sub: sub, ctl: .buttons(btns)))
        }
        if Slots.metas.count < Slots.maxCount {
            if !blocked {
                rows.append(SetRow(label: lz("＋ 新存档"), sub: lz("开始新的一生；现在的存档原样保留，随时能读回来"),
                                   ctl: .button(lz("新建"), false, { [weak self] in self?.appSetting("slotNew") })))
            }
        } else {
            rows.append(SetRow(label: lz("存档满了（最多 {0} 个）", Slots.maxCount), sub: lz("删掉一个不要的，才能再新建"), ctl: .info("")))
        }
        return rows
    }
}

extension AppDelegate {
    @objc func openSlotsMenu() {
        pastureHidden = false
        g.openSettings(tab: 5)
        applyLevel()
        NSApp.activate(ignoringOtherApps: true)
    }

    func handleSlotSetting(_ a: String, _ i: Int) {
        switch a {
        case "slotNew":
            NSApp.activate(ignoringOtherApps: true)
            let al = NSAlert()
            al.messageText = lz("💾 新建一个存档？")
            al.informativeText = lz("现在这一份会原样保留，在「💾 存档」里随时能读回来。新存档从 18 岁、两大一小三只羊开始。")
            al.addButton(withTitle: lz("新建"))
            al.addButton(withTitle: lz("取消"))
            guard al.runModal() == .alertFirstButtonReturn else { return }
            g.closeSettings()
            g.slotNew()
            updateTitle()
        case "slotLoad":
            g.closeSettings()
            g.slotLoad(i)
            updateTitle()
        case "slotDel":
            guard Slots.metas.indices.contains(i) else { return }
            NSApp.activate(ignoringOtherApps: true)
            let al = NSAlert()
            al.messageText = lz("删除「{0}」？", Slots.metas[i].displayName)
            al.informativeText = lz("删除后找不回来了。")
            al.alertStyle = .warning
            al.addButton(withTitle: lz("删除"))
            al.addButton(withTitle: lz("取消"))
            guard al.runModal() == .alertFirstButtonReturn else { return }
            g.slotDelete(i)
        case "slotRename":
            guard Slots.metas.indices.contains(i) else { return }
            NSApp.activate(ignoringOtherApps: true)
            let al = NSAlert()
            al.messageText = lz("给存档起个名字")
            let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
            f.stringValue = Slots.metas[i].displayName
            f.placeholderString = lz("存档 {0}", Slots.metas[i].num)
            al.accessoryView = f
            al.addButton(withTitle: lz("保存"))
            al.addButton(withTitle: lz("取消"))
            al.window.initialFirstResponder = f
            guard al.runModal() == .alertFirstButtonReturn else { return }
            let name = f.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            g.slotRename(i, name == lz("存档 {0}", Slots.metas[i].num) ? "" : name)
        default:
            break
        }
    }
}
