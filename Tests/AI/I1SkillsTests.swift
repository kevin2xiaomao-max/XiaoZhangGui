import XCTest
@testable import XiaoZhangGui

final class I1SkillsTests: XCTestCase {
    func testGoodsLookupReturnsLocalPriceAndMarginWithoutActionCard() {
        let goods = [GoodsSummary(name: "百威", purchasePrice: 8, salePrice: 12, stock: 9, minStock: 3)]
        let result = GoodsLookupSkill.lookup("百威多少钱一箱", in: goods)
        XCTAssertEqual(result, .reply("百威：售价 ¥12，进价 ¥8，单品毛利 ¥4，单品毛利率 33.3%。"))
    }

    func testGoodsLookupMatchesExactProductNameInsideQuestion() {
        let goods = [GoodsSummary(name: "百威啤酒", purchasePrice: 8, salePrice: 12, stock: 9, minStock: 3)]
        let result = GoodsLookupSkill.lookup("百威啤酒多少钱", in: goods)
        XCTAssertEqual(result, .reply("百威啤酒：售价 ¥12，进价 ¥8，单品毛利 ¥4，单品毛利率 33.3%。"))
    }

    func testGoodsLookupMatchesShortPrefixAgainstRelatedProducts() {
        let goods = [
            GoodsSummary(name: "百威啤酒", purchasePrice: 8, salePrice: 12, stock: 9, minStock: 3),
            GoodsSummary(name: "百威纯生", purchasePrice: 10, salePrice: 15, stock: 4, minStock: 3)
        ]
        let result = GoodsLookupSkill.lookup("百威进价多少", in: goods)
        guard case .clarify(let names) = result else { return XCTFail("简称应形成多个候选") }
        XCTAssertEqual(names, ["百威啤酒", "百威纯生"])
    }

    func testGoodsLookupReturnsNotFoundForUnrelatedProduct() {
        let goods = [GoodsSummary(name: "百威啤酒", purchasePrice: 8, salePrice: 12, stock: 9, minStock: 3)]
        guard case .notFound = GoodsLookupSkill.lookup("可口可乐多少钱", in: goods) else {
            return XCTFail("无关商品必须返回未找到")
        }
    }

    func testGoodsLookupReturnsStockAndMarginForLocalProduct() {
        let goods = [GoodsSummary(name: "百威啤酒", purchasePrice: 8, salePrice: 12, stock: 2, minStock: 3)]
        XCTAssertEqual(GoodsLookupSkill.lookup("百威啤酒还有多少库存", in: goods), .reply("百威啤酒：库存 2，库存偏低。"))
        XCTAssertEqual(GoodsLookupSkill.lookup("百威啤酒毛利多少", in: goods), .reply("百威啤酒：单品毛利 ¥4，单品毛利率 33.3%。"))
    }

    func testGoodsLookupRequiresChoiceForMultipleMatches() {
        let goods = [
            GoodsSummary(name: "百威啤酒", purchasePrice: 8, salePrice: 12, stock: 9, minStock: 3),
            GoodsSummary(name: "百威纯生", purchasePrice: 10, salePrice: 15, stock: 4, minStock: 3)
        ]
        let result = GoodsLookupSkill.lookup("百威多少钱", in: goods)
        guard case .clarify(let names) = result else { return XCTFail("同名商品必须澄清") }
        XCTAssertEqual(names, ["百威啤酒", "百威纯生"])
    }

    func testGoodsLookupDoesNotInventPurchasePrice() {
        let goods = [GoodsSummary(name: "百威", purchasePrice: 0, salePrice: 12, stock: 9, minStock: 3)]
        let result = GoodsLookupSkill.lookup("百威进价多少", in: goods)
        XCTAssertEqual(result, .reply("百威：暂未填写进价。"))
    }

    func testKnowledgeQuestionIsWorldChat() {
        if case .worldChat = IntentRouter().classify("什么是毛利率") { } else {
            XCTFail("知识问答必须进入 worldChat")
        }
    }

    func testBusinessAdviceIsWorldChatAndHasNoActionCardIntent() {
        if case .worldChat = IntentRouter().classify("便利店怎么提高客单价") { } else {
            XCTFail("经营建议必须进入 worldChat")
        }
    }

    @MainActor
    func testMetaReplyDoesNotCallProvider() async {
        XCTAssertNotNil(MetaReply.reply(for: "那我还要AI干嘛"))
        XCTAssertNotNil(MetaReply.reply(for: "你能做什么"))
        XCTAssertNotNil(MetaReply.reply(for: "小掌柜有什么用"))
        let provider = ScriptedAIProvider(id: "counted", [])
        let harness = AITestFactory.live(provider: provider)
        let result = await harness.agent.send("那我还要AI干嘛")
        XCTAssertNil(result.proposal)
        let calls = await provider.callCount
        XCTAssertEqual(calls, 0)
    }

    func testTomorrowGoodsQuestionIsGoodsReadNotTodo() {
        guard case .goodsQuery = IntentRouter().classify("明天有没有百威") else {
            return XCTFail("明天有没有百威必须进入 Goods READ")
        }
    }

    func testOriginalV33CreateIntentsRemainActionCards() {
        let router = IntentRouter()
        guard case .businessAction(.recordRevenue) = router.classify("今天美团680") else { return XCTFail("营业额路由回归") }
        guard case .businessAction(.createTodo) = router.classify("提醒我明天下午3点进货") else { return XCTFail("待办路由回归") }
        guard case .businessAction(.createMemo) = router.classify("记一下供应商周五来") else { return XCTFail("备忘路由回归") }
        guard case .businessAction(.createDelivery) = router.classify("今晚8点给302送水") else { return XCTFail("配送路由回归") }
    }
}
