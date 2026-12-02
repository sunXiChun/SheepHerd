// 放羊 · 第 10 轮：打磨与传承
// 新玩法分批解锁（新玩家）· 🧭 一生攻略 · 🏮 家训传承 · 卡牌扩到 40 张
import Cocoa

enum Intro {
    static let gap: Double = 480                 // 新玩家每 8 分钟解锁一个新玩法
}

enum Legacy {
    static let names = ["thrift": lz("🪙 勤俭持家"), "honest": lz("🤝 诚信为本"), "study": lz("📚 耕读传家")]
}

extension Game {
    /// 老存档：所有玩法立刻开放；新开局：按顺序每 8 分钟解锁一个
    func introReady(_ k: Int) -> Bool { !s.staged || lifeNow >= Double(k) * Intro.gap || mainUnlocks(k) }

    var droughtBites: Bool { droughtActive && !s.perks.contains("well") }

    var unlockNote: String {
        s.staged ? lz("新玩法会一个一个解锁（大约每 8 分钟一个），不用一次记住。") : lz("所有玩法都已经开放了。")
    }

    // MARK: 🏮 家训传承
    func offerLegacy() {
        queueChoice(legacyCard(), after: 0.5)
        onPeek?()
        say(lz("🏮 去牧场给下一世留一条家训"), 6)
    }

    func legacyCard() -> Choice {
        let last = s.lives.last
        var body = ""
        if let l = last {
            body = lz("上一世：{0} {1}，{2} 岁退休，净资产 {3}💰。\n", l.icon, lzShow(l.title), l.age, fmt(l.wealth))
        }
        body += lz("给下一世留一条家训吧，它会成为新一生的开局。上一世收集的 {0} 条感悟都会带过去。", s.insights.count)
        if !s.legacies.isEmpty {
            body += lz("\n祖上留下的家训：") + s.legacies.compactMap { Legacy.names[$0] }.joined(separator: lz("、"))
        }
        return Choice(icon: "🏮", title: lzk("留一条家训给下一世"), body: body, options: [
            opt(lzk("🪙 勤俭持家"), lz("开局多 300💰 应急金"), lz("🔄 新的一生开始了 · 家训：勤俭持家"), lz("手里有粮，心里不慌。")) { [weak self] in
                self?.restartLife(legacy: "thrift")
            },
            opt(lzk("🤝 诚信为本"), lz("声望从 50 开始"), lz("🔄 新的一生开始了 · 家训：诚信为本"), lz("信用是最慢攒、最快花的东西。")) { [weak self] in
                self?.restartLife(legacy: "honest")
            },
            opt(lzk("📚 耕读传家"), lz("开局就懂经营：产业收益 +10%"), lz("🔄 新的一生开始了 · 家训：耕读传家"), lz("学到的本事，谁也拿不走。")) { [weak self] in
                self?.restartLife(legacy: "study")
            },
        ])
    }

    func applyLegacy(_ legacy: String) {
        switch legacy {
        case "thrift": s.coins += 300
        case "honest": s.rep = max(s.rep, 50)
        case "study": if !s.perks.contains("study") { s.perks.append("study") }
        default: return
        }
        s.legacies.append(legacy)
        if s.legacies.count > 20 { s.legacies.removeFirst(s.legacies.count - 20) }
        diary(lz("🏮 家训：") + (Legacy.names[legacy] ?? legacy))
    }

    // MARK: 卡牌工具
    /// 把最值钱的 n 只大羊按市价 × mult 卖掉
    @discardableResult
    func sellAdultsAt(_ n: Int, _ mult: Double) -> (Int, Int) {
        let list = Array(adults.sorted { value($0) > value($1) }.prefix(n))
        var total = 0
        for sh in list {
            total += Int(Double(priceAt(sh, s.priceIndex)) * mult)
            s.sheep.removeAll { $0.id == sh.id }
            noteGone(lz("🤝 按约定卖掉"))
            motion[sh.id] = nil
            let (x, y) = pos(sh)
            leavers.append(Leaver(x: x, y: y, vx: (x < W / 2 ? -1 : 1) * 140, vy: 0, size: sheepSize(sh), emoji: "🐑",
                                  hop: true, life: 4))
        }
        s.sold += list.count
        if total > 0 {
            s.coins += total
            s.totalEarned += total
            recordIncome(total, Cat.sell)
            let (tx, ty) = coinTarget
            float("+\(fmt(total))💰", tx, ty - 30, gold, 14)
            coinsFly(from: W / 2, H / 2, n: min(10, 3 + total / 50))
        }
        return (list.count, total)
    }

    // MARK: 第 10 轮新增的 15 张卡
    func buildExtraCard(_ id: String) -> Choice? {
        let k = lvK
        switch id {
        case "neighborsell":
            let n = min(4, roomLeft)
            let unit = max(20, Int(Rule.baseSheepPrice * s.priceIndex))
            guard n >= 2, s.coins >= n * unit / 2 else { return nil }
            var o = [opt(lzk("💸 压价收下"), lz("-{0}💰 · +{1} 只大羊 · ⭐-4", fmt(n * unit / 2), n), lz("💸 你半价收下了 {0} 只大羊", n),
                         lz("别人的危机，可能是你的机会，但也会被人记住。")) { [weak self] in
                guard let self = self else { return }
                self.payOut(n * unit / 2, lz("🎴 买卖"))
                self.addAdults(n)
                self.adjRep(-4)
            }]
            if s.coins >= n * unit {
                o.append(opt(lzk("🤝 按市价收"), "-\(fmt(n * unit))💰 · ⭐+6", lz("🤝 你按市价收下了羊，老邻居红了眼眶"),
                             lz("帮人一把的价钱，比压价更值。")) { [weak self] in
                    guard let self = self else { return }
                    self.payOut(n * unit, lz("🎴 买卖"))
                    self.addAdults(n)
                    self.adjRep(6)
                    self.adjHappy(2)
                })
            }
            o.append(opt(lzk("🙅 不收"), lz("不趁人之危"), lz("🙅 你没有收"), lz("不是每个便宜都该占。")))
            return mk(lz("🎴 小买卖"), "🏚", lz("邻居破产甩卖羊群"),
                      lz("邻居欠了老马的高利贷，急着把 {0} 只大羊卖掉还债。市价一只大约 {1}💰，他说半价也行，只要今天给钱。", n, fmt(unit)), o)
        case "scamcall":
            let amt = 50 * k
            guard s.coins >= amt else { return nil }
            return mk(lz("🎴 骗局"), "📞", lz("一个陌生电话"),
                      lz("电话那头说是信用社的：「你的账户涉嫌违规，已经被冻结。马上把 {0}💰 转到安全账户，核实完就退给你。」\n他报出了你的名字，说得很急。", fmt(amt)),
                      [opt(lzk("📲 照他说的转"), "-\(fmt(amt))💰", lz("📲 钱转过去了，对方说「稍等」"), "") { [weak self] in
                          self?.payOut(amt, lz("📞 转账"))
                          self?.later("scamcall", 300, amt)
                      },
                       opt(lzk("📞 挂了，打给信用社"), lz("先核实"), lz("📞 信用社说：我们从不打电话让人转钱"), lz("遇到催你转钱的，先挂电话再核实。"))])
        case "lottery":
            let one = 10 * k
            guard s.coins >= one else { return nil }
            var o = [opt(lzk("🎟 买 1 张"), "-\(fmt(one))💰", lz("🎟 买了一张，十五分钟后开奖"), "") { [weak self] in
                self?.payOut(one, lz("🎟 彩票"))
                self?.later("lottery", 900, one, 1)
            }]
            if s.coins >= one * 10 {
                o.append(opt(lzk("🎟 买 10 张"), "-\(fmt(one * 10))💰", lz("🎟 买了十张，十五分钟后开奖"), "") { [weak self] in
                    self?.payOut(one * 10, lz("🎟 彩票"))
                    self?.later("lottery", 900, one, 10)
                })
            }
            o.append(opt(lzk("🙅 不买"), lz("钱留着买羊"), lz("🙅 你笑了笑走开了"), lz("买彩票买的是希望，不是收入。")))
            return mk(lz("🎴 诱惑"), "🎟", lz("镇上的彩票站"),
                      lz("彩票站门口挂着横幅：「头奖 {0}💰！」一张 {1}💰。\n老板说上周有人中了，可没人见过是谁。", fmt(one * 60), fmt(one)), o)
        case "well":
            let cost = 150 * k
            guard !s.perks.contains("well"), s.coins >= cost else { return nil }
            return mk(lz("🎴 大机会"), "💧", lz("打一口深井"),
                      lz("打井队路过草原，说能在你家草场打一口深井：{0}💰。\n有了深井，旱灾来了羊照常长、照常长毛，也不用吃草料。平时它就在那儿，什么也不干。", fmt(cost)),
                      [opt(lzk("💧 打井"), lz("-{0}💰 · 永久防旱", fmt(cost)), lz("💧 井打好了，水清得能照见人"), lz("基础设施不起眼，关键时刻救命。")) { [weak self] in
                          guard let self = self else { return }
                          self.payOut(cost, lz("💧 打井"))
                          self.s.perks.append("well")
                          self.diary(lz("打了一口深井：旱灾不再影响羊群"))
                      },
                       opt(lzk("🙅 不打"), lz("旱灾不一定来"), lz("🙅 你说再看看"), "")])
        case "tourist":
            let fee = 25 * k
            return mk(lz("🎴 人情"), "📸", lz("城里来的游客"),
                      lz("一车城里游客停在你的草场边，举着手机要拍你的羊，还想抱抱小羊。\n有人说可以收费，有人说让他们拍拍又不掉块肉。"),
                      [opt(lzk("💰 收费拍照"), "+\(fmt(fee))💰", lz("💰 你收了拍照费，游客们拍得很开心"), lz("草原的风景，也能变成收入。")) { [weak self] in
                          self?.payIn(fee)
                      },
                       opt(lzk("🤗 免费让他们拍"), "⭐+4 · ❤️+2", lz("🤗 你还给他们煮了奶茶"), "") { [weak self] in
                          guard let self = self else { return }
                          self.adjRep(4)
                          self.adjHappy(2)
                          self.later("tourist", 1800, fee)
                      },
                       opt(lzk("🙅 赶走"), lz("别吓着羊"), lz("🙅 你把他们请走了"), lz("清净也是一种选择。")) { [weak self] in
                          self?.adjHappy(-1)
                      }])
        case "coop":
            let fee = 100 * k
            guard levelIndex >= 1, !s.perks.contains("coop"), s.coins >= fee else { return nil }
            return mk(lz("🎴 大机会"), "🤝", lz("牧民合作社"),
                      lz("附近几户牧民要成立合作社：一起和收购商谈价，卖羊能多卖 8%。入社费 {0}💰。\n社长是隔壁的达来，人很能干，就是账目从来不公开。", fmt(fee)),
                      [opt(lzk("🤝 入社"), lz("-{0}💰 · 卖羊 +8%", fmt(fee)), lz("🤝 你成了合作社的一员"), "") { [weak self] in
                          guard let self = self else { return }
                          self.payOut(fee, lz("🤝 入社费"))
                          self.s.perks.append("coop")
                          self.adjRep(2)
                          self.later("coop", 2 * Finance.yearLength, fee)
                          self.diary(lz("加入了牧民合作社：卖羊 +8%"))
                      },
                       opt(lzk("🙅 单干"), lz("自己卖自己的"), lz("🙅 你决定单干"), lz("一个人走得快，一群人走得远，但要看是谁带路。"))])
        case "inherit":
            let amt = 150 * k
            return mk(lz("🎴 意外之财"), "📜", lz("远房亲戚的遗产"),
                      lz("一位你几乎记不得的远房舅舅过世了，律师说他把 {0}💰 留给了你。\n舅舅家还有几个表兄弟，听说他们日子过得紧。", fmt(amt)),
                      [opt(lzk("📜 全部收下"), "+\(fmt(amt))💰", lz("📜 遗产到账了"), "") { [weak self] in
                          self?.payIn(amt)
                          self?.later("inherit", 1800, amt)
                      },
                       opt(lzk("🤝 和表兄弟平分"), "+\(fmt(amt / 2))💰 · ⭐+6 · ❤️+3", lz("🤝 你把一半分给了表兄弟"), lz("钱分出去，亲情留下来。")) { [weak self] in
                          guard let self = self else { return }
                          self.payIn(amt / 2)
                          self.adjRep(6)
                          self.adjHappy(3)
                      }])
        case "bigorder":
            guard adults.count >= 2 else { return nil }
            return mk(lz("🎴 大机会"), "🏨", lz("饭店的长期订单"),
                      lz("城里一家饭店想长期订你的羊：现在先要 2 只大羊，半小时后再要 2 只，都按市价 1.3 倍算。\n第二批交不出来，要赔违约金。"),
                      [opt(lzk("🤝 签下订单"), lz("现在卖 2 只 × 1.3"), lz("🤝 第一批羊拉走了，半小时后交第二批"), "") { [weak self] in
                          guard let self = self else { return }
                          self.sellAdultsAt(2, 1.3)
                          self.later("bigorder", 1800, 40 * k)
                      },
                       opt(lzk("🙅 不签"), lz("不想被订单绑住"), lz("🙅 你说羊不够，不签了"), lz("接单之前，先算算自己的产能。"))])
        case "contest":
            let fee = 20 * k
            guard s.sheep.count >= 8, s.coins >= fee else { return nil }
            return mk(lz("🎴 大机会"), "🏆", lz("草原最佳牧场评比"),
                      lz("旗里要评今年的最佳牧场，报名费 {0}💰。评委看羊群，也打听牧场主的为人。\n头奖 {1}💰，还能上报纸。", fmt(fee), fmt(150 * k)),
                      [opt(lzk("🏆 报名"), lz("-{0}💰 · 半小时后公布", fmt(fee)), lz("🏆 你报了名，把羊刷得干干净净"), "") { [weak self] in
                          self?.payOut(fee, lz("🏆 报名费"))
                          self?.later("contest", 1800, 150 * k)
                      },
                       opt(lzk("🙅 不参加"), lz("比来比去没意思"), lz("🙅 你没有报名"), lz("不和别人比，日子也一样过。"))])
        case "guarantee":
            let amt = 300 * k
            return mk(lz("🎴 人情"), "✍️", lz("朋友找你做担保"),
                      lz("老同学要找信用社贷款开超市，需要一个担保人：「你签个字就行，钱我肯定按时还。」\n他要是还不上，这 {0}💰 就得你来还。", fmt(amt)),
                      [opt(lzk("✍️ 签字担保"), lz("⭐+3 · 一年后见分晓"), lz("✍️ 你在担保书上签了字"), "") { [weak self] in
                          self?.adjRep(3)
                          self?.later("guarantee", Finance.yearLength, amt)
                      },
                       opt(lzk("🙅 不签"), "⭐-2", lz("🙅 你说家里有规矩，不给人担保"), lz("不签担保，不是不讲义气。")) { [weak self] in
                          self?.adjRep(-2)
                      }])
        case "livestream":
            let cost = 60 * k
            guard levelIndex >= 1, !s.perks.contains("live"), s.coins >= cost else { return nil }
            return mk(lz("🎴 大机会"), "📱", lz("侄子教你直播卖羊毛"),
                      lz("侄子说现在都在网上卖东西：买个补光灯和手机支架（{0}💰），每天直播剪羊毛，城里人抢着买。\n羊毛能多卖 15%，只是每天都得对着手机说话。", fmt(cost)),
                      [opt(lzk("📱 试试"), lz("-{0}💰 · 羊毛 +15% · ❤️-3", fmt(cost)), lz("📱 第一次直播，你紧张得说不出话"), lz("时代变了，卖东西的方式也会变。")) { [weak self] in
                          guard let self = self else { return }
                          self.payOut(cost, lz("📱 直播设备"))
                          self.s.perks.append("live")
                          self.adjHappy(-3)
                          self.diary(lz("开始直播卖羊毛：羊毛 +15%"))
                      },
                       opt(lzk("🙅 不弄"), lz("老老实实放羊"), lz("🙅 你说这把年纪学不来"), lz("不追每一个风口，也没关系。"))])
        case "festival":
            let big = 60 * k, small = 20 * k
            var o: [ChoiceOption] = []
            if s.coins >= big {
                o.append(opt(lzk("🎁 带厚礼回去"), "-\(fmt(big))💰 · ❤️+10 · ⭐+4", lz("🎁 爸妈收到礼物，嘴上说乱花钱，脸上全是笑"),
                             lz("家是不管多远都要回去的地方。")) { [weak self] in
                    guard let self = self else { return }
                    self.payOut(big, lz("🧧 过年"))
                    self.adjHappy(10)
                    self.adjRep(4)
                })
            }
            if s.coins >= small {
                o.append(opt(lzk("🧧 简单带点"), "-\(fmt(small))💰 · ❤️+6", lz("🧧 一家人围着火锅守岁"), lz("心意不在礼多少。")) { [weak self] in
                    self?.payOut(small, lz("🧧 过年"))
                    self?.adjHappy(6)
                })
            }
            o.append(opt(lzk("💼 不回去，过年羊价高"), "+\(fmt(30 * k))💰 · ❤️-10", lz("💼 你在集市上忙了一整个春节"), lz("过年的钱好赚，过年的饭难得。")) { [weak self] in
                self?.payIn(30 * k)
                self?.adjHappy(-10)
                self?.s.workLoad += 10
            })
            return mk(lz("🎴 人生"), "🧧", lz("春节回家"),
                      lz("快过年了，阿妈打电话问你哪天回家。集市上的羊价也正高，收购商天天来问货。"), o)
        case "collector":
            let debt = sharkDebt
            guard debt > 0 else { return nil }
            let pay = Int(Double(debt) * 1.1)
            var o: [ChoiceOption] = []
            if s.coins >= pay {
                o.append(opt(lzk("💰 马上还清"), lz("-{0}💰（含一成「辛苦费」）", fmt(pay)), lz("💰 你把钱拍在桌上，两个人数了数走了"), lz("早还早安心。")) { [weak self] in
                    guard let self = self else { return }
                    self.s.loans.removeAll { $0.kind == 1 }
                    self.payOut(pay, lz("💀 还老马"))
                    self.adjHappy(3)
                    self.diary(lz("还清了老马的高利贷"))
                })
            }
            o.append(opt(lzk("🙏 求宽限几天"), lz("可能被拉走羊"), lz("🙏 你求他们再宽限几天"), "") { [weak self] in
                self?.later("collector", 600)
            })
            return mk(lz("🎴 意外开销"), "💀", lz("老马的人来催债"),
                      lz("两个壮汉推开了羊圈门：「老马说了，{0}💰 加一成辛苦费，今天能还就还。」\n他们看着你的羊，没有要走的意思。", fmt(debt)), o)
        case "rescue":
            return mk(lz("🎴 人情"), "🔦", lz("暴风雪夜"),
                      lz("半夜，邻居敲门：他家的羊被暴风雪冲散了，想请你帮忙一起找。\n你要是走了，自家羊圈就没人看着。"),
                      [opt(lzk("🔦 去帮忙找"), lz("⭐+8 · ❤️-2 · 有风险"), lz("🔦 你们找了一整夜，羊找回了大半"), "") { [weak self] in
                          guard let self = self else { return }
                          self.adjRep(8)
                          self.adjHappy(-2)
                          self.later("rescue", 600)
                      },
                       opt(lzk("🚪 关好门"), "⭐-3", lz("🚪 你说自家羊圈离不开人"), lz("自保不是错，但邻居会记得。")) { [weak self] in
                          self?.adjRep(-3)
                      }])
        case "apprentice":
            return mk(lz("🎴 人生"), "👦", lz("邻居孩子想学放羊"),
                      lz("邻居家的孩子天天蹲在你的羊圈边看，说想跟你学放羊、学剪毛。\n教他要花工夫，他也帮不上什么忙。"),
                      [opt(lzk("👦 收下他"), "❤️+4 · ⭐+4", lz("👦 他成了你的小徒弟"), "") { [weak self] in
                          guard let self = self else { return }
                          self.adjHappy(4)
                          self.adjRep(4)
                          self.later("apprentice", 2 * Finance.yearLength)
                      },
                       opt(lzk("🙅 没空"), lz("放羊要紧"), lz("🙅 你摆摆手让他回家"), lz("忙的时候，也别忘了身边的人。"))])
        default:
            return nil
        }
    }

    func resolveExtra(_ p: Pending) {
        let r = Double.random(in: 0...1)
        let k = lvK
        switch p.kind {
        case "scamcall":
            s.totalLost += p.a
            reveal(lz("「安全账户」再也打不通了，{0}💰 被骗走了", fmt(p.a)), lz("急着让你转钱的，多半是骗子。"), good: false)
        case "lottery":
            let wins = (0..<max(1, p.b)).filter { _ in Double.random(in: 0...1) < 0.015 }.count
            if wins > 0 {
                payIn(p.a * 60 * wins)
                reveal(lz("中奖了！你拿回 {0}💰", fmt(p.a * 60 * wins)), lz("运气来了，别当成本事。"), good: true)
            } else {
                s.totalLost += p.a * p.b
                reveal(lz("一张都没中"), lz("买彩票买的是希望，不是收入。"), good: false)
            }
        case "tourist":
            if r < 0.5 {
                payIn(p.a * 2)
                reveal(lz("游客把你的羊发到了网上，有人专程来买羊毛，多赚了 {0}💰", fmt(p.a * 2)), lz("善意是最好的广告。"), good: true)
            } else {
                reveal(lz("游客们回城了，偶尔寄来一张照片"), lz("给出去的，不一定回来，但会让你成为你想成为的人。"), good: true)
            }
        case "coop":
            if r < 0.25 {
                s.perks.removeAll { $0 == "coop" }
                s.totalLost += p.a
                reveal(lz("合作社的账一直不公开，达来卷着大家的钱跑了，合作社散伙"), lz("合作的价值，看带头的人。"), good: false)
            } else {
                reveal(lz("合作社越办越好，收购商都来找你们谈价"), lz("一个人走得快，一群人走得远。"), good: true)
            }
        case "inherit":
            if r < 0.5 {
                payOut(p.a / 2, lz("📜 遗产纠纷"))
                adjRep(-3)
                reveal(lz("表兄弟们找上门打官司，你分出去一半遗产，还伤了和气"), lz("不劳而获的钱，往往带着麻烦。"), good: false)
            } else {
                reveal(lz("表兄弟们没来闹，这笔钱安安稳稳是你的了"), lz("意外之财，用在正处才不意外。"), good: true)
            }
        case "bigorder":
            if adults.count >= 2 {
                let (_, total) = sellAdultsAt(2, 1.3)
                adjRep(3)
                reveal(lz("饭店来拉第二批羊，你按时交了货，收到 {0}💰", fmt(total)), lz("守约的人，订单会越来越多。"), good: true)
            } else {
                payOut(p.a, lz("🏨 违约金"))
                adjRep(-5)
                reveal(lz("饭店来拉第二批羊，你的大羊不够，赔了 {0}💰 违约金", fmt(p.a)), lz("接单之前，先算算自己的产能。"), good: false)
            }
        case "contest":
            let chance = 0.15 + 0.35 * s.rep / 100 + 0.15 * min(1, Double(s.sheep.count) / 30)
            if r < chance {
                payIn(p.a)
                adjRep(8)
                reveal(lz("你的牧场评上了最佳牧场！奖金 {0}💰，还上了报纸", fmt(p.a)), lz("认真做事，迟早会被看见。"), good: true)
            } else {
                reveal(lz("评比结果出来了，你没拿奖"), lz("没拿奖，羊还是好羊。"), good: false)
            }
        case "guarantee":
            if r < 0.35 {
                payOut(p.a, lz("✍️ 担保代偿"))
                reveal(lz("老同学的超市倒闭了，信用社找到你，代还了 {0}💰", fmt(p.a)), lz("担保就是把别人的债背在自己身上。"), good: false)
            } else {
                adjHappy(2)
                reveal(lz("老同学按时还清了贷款，还请你吃了顿饭"), lz("信得过的朋友，是最好的担保。"), good: true)
            }
        case "collector":
            if r < 0.5 {
                let n = loseSheep(2, "💀")
                adjHappy(-6)
                reveal(lz("老马的人又来了，二话不说拉走了 {0} 只羊", n), lz("借高利贷的人，迟早要面对催债的人。"), good: false)
            } else {
                reveal(lz("老马这次给了面子，让你月底再还"), lz("宽限的是时间，不是债。"), good: true)
            }
        case "rescue":
            if r < 0.3 {
                let n = loseSheep(1, "🐺")
                reveal(lz("你出门那一夜，狼摸进了自家羊圈，叼走了 {0} 只羊", n), lz("帮人要付出代价，但你会被记住。"), good: false)
            } else {
                let n = addLambs(1)
                reveal(n > 0 ? lz("邻居牵来一只小羊谢你：「那天晚上多亏了你」") : lz("邻居提着奶茶来道谢：「那天晚上多亏了你」"),
                       lz("雪中送炭的情分，比锦上添花深。"), good: true)
            }
        case "apprentice":
            if r < 0.6 {
                let n = addLambs(2)
                payIn(50 * k)
                reveal(lz("小徒弟长大了，自己办了牧场，带着 {0} 只小羊和 {1}💰 来谢师", n, fmt(50 * k)), lz("教会别人，也是一种传承。"), good: true)
            } else {
                adjHappy(3)
                reveal(lz("小徒弟去城里念书了，偶尔寄来一张明信片"), lz("种下的善意，不一定在你眼前开花。"), good: true)
            }
        default:
            resolveCat(p)
        }
    }

    // MARK: 🧭 一生攻略
    var guideRulesText: String {
        [
            lz("参考打法，不是标准答案。人生没有唯一的正确路线。"),
            lz("• 18–25 岁：先剪毛卖羊攒第一桶金；留够一年开销当应急金（账本里的 🛟）；冬天前囤好草料"),
            lz("• 第一个产业：🧶 羊毛作坊（{0}💰）最快见效；Lv2 后的 🧀 奶酪坊要先有 4 只大羊", Biz.all[0].price),
            lz("• 羊价 <80% 时买小羊，>130% 时卖大羊；集市赶上牛市能卖出天价。日报 7 成准，别全信"),
            lz("• 要借钱就找信用社，借来买回报高于利息的产业；负债率别超过 30%，给到期本金留好现金"),
            lz("• 好房子买下来租出去，自己先住便宜的；车基本是负债，买之前想清楚"),
            lz("• 保险在风平浪静时买；收到天灾预警，先看看是哪种灾、你有没有防"),
            lz("• 被动收入 ≥ 支出就走上 🚀 快车道：这时再定一个梦想，攒钱去实现"),
            lz("• 幸福别低于 30，每年度一次假；声望靠守信用、帮人慢慢攒，一次骗保就能全毁掉"),
            lz("• 最好的结局：在快车道上实现梦想，同时幸福 ≥60。退休后可以留一条 🏮 家训，带着感悟开始新的一生"),
        ].joined(separator: "\n")
    }
}
