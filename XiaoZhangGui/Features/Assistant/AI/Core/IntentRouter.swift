import Foundation

// MARK: - V3.3 Lite · 意图分类（纯规则、0 Token、可单测）
//
// Foundation 阶段先用本地规则做意图分流，这也是 Free First 的第一道闸：
// - worldChat：普通世界知识，BusinessContext 必须为空（0 经营数据外发）；
// - businessQuery：本地聚合能回答的经营问答（FINAL 走 searchRecords + 隐私裁剪）；
// - businessAction：结构化 CREATE，进入 ActionCard 确认；
// 真正的语义解析在 FINAL 由 Provider 完成；此处只做分类与路由，不做最终字段抽取。

enum IntentKind: Equatable, Sendable {
    /// 本地可直接处理（Lite 预留，0 Token）
    case localZeroToken
    /// 经营写动作（CREATE，必须确认）
    case businessAction(ToolName)
    /// 经营读问答（READ，结果经隐私裁剪）
    case businessQuery(BusinessRecordKind)
    /// 普通聊天 / 世界知识（不带经营数据）
    case worldChat
    /// 店内商品 READ，不生成 ActionCard
    case goodsQuery(String)
    /// AI 2.0 店铺经营分析。除 advice 外均本地 0-token 回答。
    case businessInsight(BusinessInsightKind)
    /// V3.9.3 · 全局自然语言搜索（只读、本地优先；原文为触发句全文）。
    case globalSearch(String)
}

struct IntentRouter {
    /// 金额正则：阿拉伯数字或中文数字 + 可选 元/块
    private static let amountRegex = try? NSRegularExpression(
        pattern: #"(?:\d+(?:\.\d+)?|[一二两三四五六七八九十百千万零]+)\s*(?:元|块|块钱|圆)?"#)

    /// 房号 / 客户号：2~5 位数字，或 “302室/房/号”
    private static let roomRegex = try? NSRegularExpression(
        pattern: #"\d{2,5}\s*(?:室|房|号|栋|单元)?"#)

    private static let revenueKeywords = [
        "营业额", "营收", "收入", "卖了", "收款", "入账", "营业额",
        "美团", "饿了么", "微信", "支付宝", "现金", "扫呗", "抖音", "快手", "团购", "到账"
    ]
    private static let deliveryKeywords = ["配送", "送货", "送到", "送水", "跑腿"]
    private static let memoKeywords = ["记一下", "记录一下", "备忘", "备注", "供应商", "记一笔"]
    private static let queryKeywords = [
        "多少", "几单", "几件", "几条", "几个", "有什么", "还有", "？", "?",
        // P0-1 / P0-4：先判「问」再判「记」——出现疑问词时不能仅因时间词就落 CREATE
        "什么", "怎么", "为什么", "哪", "吗", "呢", "查"
    ]

    func classify(_ raw: String, now: Date = Date()) -> IntentKind {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return .worldChat }

        // V3.9.3 F · 全局搜索触发句（「搜索…」「查找…」）优先于经营洞察与查询聚合；
        // 触发句本身不含写动作词时才进搜索。
        if GlobalSearchEngine.isGlobalSearch(text) { return .globalSearch(text) }

        if let insight = classifyBusinessInsight(text) { return .businessInsight(insight) }

        if isGoodsQuery(text) { return .goodsQuery(text) }

        // 1) 经营读问答优先（避免“今天还有几单配送”被当成新建配送）
        if let query = classifyQuery(text) { return query }

        // 2) 营业额：含来源 / 收款语义，且（有金额 或 有明确收款动作词）
        //    只有来源词没有金额（如“美团怎么开店”）不当成记账，交给后续分类 / worldChat
        let revenueActionCues = ["营业额", "营收", "收入", "卖了", "收款", "入账", "到账"]
        if Self.revenueKeywords.contains(where: { text.contains($0) }),
           hasAmount(text) || revenueActionCues.contains(where: { text.contains($0) }) {
            return .businessAction(.recordRevenue)
        }

        // 3) 配送：含“送”语义且能找到房号 / 客户号
        if isDelivery(text) {
            return .businessAction(.createDelivery)
        }

        // 4) 备忘（“记一下供应商周五来”）先于待办
        if Self.memoKeywords.contains(where: { text.contains($0) }) {
            return .businessAction(.createMemo)
        }

        // 5) 待办：未来时间 / 动作词
        if isTodo(text) {
            return .businessAction(.createTodo)
        }

        // 6) 兜底：普通聊天（不携带任何经营数据）
        return .worldChat
    }

    // MARK: 分类依据（纯函数，亦可被解析层复用）

    func hasAmount(_ text: String) -> Bool {
        guard let regex = Self.amountRegex else { return false }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let r = Range(match.range, in: text) else { return false }
        let token = String(text[r])
        // 纯中文日期词（如“周五”）不算金额
        let stripped = token.replacingOccurrences(
            of: "[元块圆\\s]", with: "", options: .regularExpression)
        if let value = Double(stripped) { return value > 0 }
        if let cn = ChineseNumber.parse(stripped) { return cn > 0 }
        return false
    }

    /// 街道式地址：「到幸福路9号」「送至解放大道128号3栋」等（必须有 到/送至/地址 引导，
    /// 与纯数字房号、时间、金额区分）
    private static let streetAddressRegex = try? NSRegularExpression(
        pattern: #"(?:到|去|送至|送到|送往|地址是|地址为|地址[:：]?)\s*([一-龥A-Za-z][一-龥A-Za-z0-9]{0,15}?(?:路|街|巷|大道|村|小区|花园|大厦|广场|苑|城)\s*\d{0,4}\s*(?:号|幢|栋)?(?:\s*\d{1,4}\s*(?:室|房|单元|楼))?)"#)

    func isDelivery(_ text: String) -> Bool {
        let hasVerb = text.contains("送") || Self.deliveryKeywords.contains(where: { text.contains($0) })
        guard hasVerb else { return false }
        // 「送…到幸福路9号」：出现街道式地址即配送
        if streetAddress(in: text) != nil { return true }
        if roomAfterDeliveryVerb(in: text) != nil { return true }
        // 「给阿东送…」：中文人名 + 送（无房号也是配送）
        if text.range(of: #"给\s*[一-龥]{2,4}\s*送"#, options: .regularExpression) != nil { return true }
        // “给302送…” / “送…到302” / 含 室|房|号
        if text.contains("给"), let _ = firstRoomNumber(in: text) { return true }
        if firstRoomNumber(in: text) != nil,
           text.range(of: #"\d{2,5}\s*(室|房|号|栋|单元)"#, options: .regularExpression) != nil {
            return true
        }
        if Self.deliveryKeywords.contains(where: { text.contains($0) }) { return true }
        return false
    }

    /// 提取街道式地址（无则 nil）。仅供配送判定 / 解析层复用。
    func streetAddress(in text: String) -> String? {
        guard let regex = Self.streetAddressRegex else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let r = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 明确跟在配送动词后的裸房号，不把金额、钟点或电话号码当成房号。
    func roomAfterDeliveryVerb(in text: String) -> String? {
        let pattern = #"(?:送给|送货给|送)\s*(\d{2,5}(?!\d)(?!\s*(?:元|块|点|时|分|:|：|箱|瓶|件|包|桶|袋|个|盒|提|罐|杯|份|斤|公斤|千克|克|升|毫升|%|[.．]\d))\s*(?:室|房|号|栋|单元)?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func firstRoomNumber(in text: String) -> String? {
        guard let regex = Self.roomRegex else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let r = Range(match.range, in: text) else { return nil }
        return String(text[r])
    }

    private func isTodo(_ text: String) -> Bool {
        let timeMarkers = ["今天", "明天", "后天", "下周", "周一", "周二", "周三", "周四",
                           "周五", "周六", "周日", "周末", "月底", "早上", "晚上", "下午", "上午"]
        let actionMarkers = ["记得", "提醒", "下货", "下单", "进货", "补货", "买", "带",
                             "联系", "打电话", "收拾", "整理", "安排", "要做", "跟进"]
        let hasAction = actionMarkers.contains(where: { text.contains($0) })
        let timeOnly = ["今天", "明天", "后天", "下午3点", "上午3点", "晚上8点"].contains(text.trimmingCharacters(in: .whitespacesAndNewlines))
        // 时间词本身不是写入意图；但“明天下两箱可乐”仍有明确事项内容。
        if timeOnly { return false }
        // 描述/评价类闲聊（如「今天风景不错」）不是待办：无动作词且带
        // 评价性收尾时不生成待办草稿（PR #8 验证发现的真实误判）。
        let descriptiveMarkers = ["不错", "很好", "真好", "挺好", "很热", "很冷",
                                  "真美", "好看", "舒服", "开心"]
        if !hasAction && descriptiveMarkers.contains(where: { text.contains($0) }) {
            return false
        }
        return hasAction || (timeMarkers.contains(where: { text.contains($0) }) && text.count > 2)
    }

    private func isGoodsQuery(_ text: String) -> Bool {
        // 解释 / 定义类问题讨论经营概念，不是在查询店内某个商品。
        // 先排除这些知识问法，避免“什么是毛利率”等问题被“毛利” marker 截走。
        let explanationPhrases = ["什么是", "是什么", "是什么意思", "怎么计算", "如何计算", "怎么提高", "如何提高"]
        guard !explanationPhrases.contains(where: { text.contains($0) }) else { return false }

        let markers = ["多少钱", "进价", "售价", "库存", "毛利", "有没有", "还有多少"]
        guard markers.contains(where: { text.contains($0) }) else { return false }
        let nonGoodsPhrases = ["配送", "送货", "待办", "备忘", "临期", "过期", "明显下降", "什么问题"]
        return !nonGoodsPhrases.contains(where: { text.contains($0) })
    }

    private func classifyQuery(_ text: String) -> IntentKind? {
        let asks = Self.queryKeywords.contains(where: { text.contains($0) })
        let looksQuestion = asks || text.hasSuffix("吗")
        guard looksQuestion else { return nil }
        if text.contains("营业额") || text.contains("卖了") || text.contains("收入") || text.contains("营收") {
            return .businessQuery(.revenueToday)
        }
        if text.contains("配送") || text.contains("送货") || text.contains("送水") || text.contains("几单") {
            return .businessQuery(.delivery)
        }
        if text.contains("临期") || text.contains("过期") || text.contains("到期")
            || text.contains("保质期") || text.contains("退货") {
            return .businessQuery(.expiringGoods)
        }
        if text.contains("待办") || text.contains("事项") || text.contains("要做") || text.contains("任务") {
            return .businessQuery(.todoToday)
        }
        if text.contains("备忘") || text.contains("记过") || text.contains("笔记") {
            return .businessQuery(.recentMemo)
        }
        // 是问句但不属于店内经营实体：交云端正常回答。
        // 关键：此时即便句中含「明天」等时间词，也绝不能继续落入 CREATE（P0-1 / P0-4）。
        return .worldChat
    }

    private func classifyBusinessInsight(_ text: String) -> BusinessInsightKind? {
        // V6 毛利 B 案：店铺毛利分流。带时段/店铺词或裸问 → 店铺毛利；
        // 含具体商品名（无时段/店铺词）维持单品查询；解释类维持 worldChat。
        if text.contains("毛利"),
           !["什么是", "是什么", "是什么意思", "怎么计算", "如何计算", "怎么提高", "如何提高"]
               .contains(where: { text.contains($0) }) {
            let shopWords = ["本月", "这个月", "上月", "最近", "近30天", "本年", "今年",
                             "店里", "经营", "整体", "店铺", "生意"]
            let bareAsk = ["毛利多少", "毛利率多少", "毛利怎么样", "毛利率怎么样"]
                .contains(where: { text.contains($0) })
            if shopWords.contains(where: { text.contains($0) }) || bareAsk {
                return .grossMargin
            }
        }
        // V3.9.3 · 极值 / 占比问法优先于时段解析，避免「本周最高营业日」被时段吞掉。
        if (text.contains("最高") || text.contains("最低")),
           ["营业", "生意", "收入", "营收"].contains(where: { text.contains($0) }) {
            return .extremes
        }
        if (text.contains("占比") || text.contains("来源")),
           ["营业", "生意", "收入", "营收", "本月"].contains(where: { text.contains($0) }) {
            return .sourceShare
        }
        if let period = BusinessPeriodParser().parse(text),
           period != .today, period != .yesterday,
           (period != .lastSevenDays || ["生意", "业绩", "经营"].contains(where: { text.contains($0) })) ,
           ( ["生意", "业绩", "营业额", "营收", "经营"].contains(where: { text.contains($0) })
             || period == .thisMonthComparedWithLastMonth
             || period == .lastThreeMonthsComparedWithThisMonth ) {
            return .period(period)
        }
        // 明确的跨日比较本身就是经营分析信号；不能要求用户重复说“营业额”。
        if text.contains("今天"), text.contains("昨天"),
           ["比", "对比", "相比", "较"].contains(where: { text.contains($0) }) {
            return .comparison
        }
        let businessWords = ["生意", "经营", "店里", "店铺", "我的店", "库存", "营业额", "营收"]
        guard businessWords.contains(where: { text.contains($0) }) else { return nil }
        if text.contains("多少") || text.contains("几笔") || text.contains("几单") { return nil }
        if text.contains("结合") && ["建议", "分析", "怎么办"].contains(where: { text.contains($0) }) {
            return .advice
        }
        if text.contains("库存") && ["注意", "怎么样", "哪些", "风险", "低库存"].contains(where: { text.contains($0) }) {
            return .inventory
        }
        if text.contains("7天") || text.contains("七天") || text.contains("一周") || text.contains("最近生意") || text.contains("趋势") {
            return .sevenDayTrend
        }
        if text.contains("比昨天") || text.contains("昨天比") || text.contains("较昨天") {
            return .comparison
        }
        if text.contains("今天") && ["怎么样", "如何", "情况", "好不好"].contains(where: { text.contains($0) }) {
            return .overview
        }
        return nil
    }
}
