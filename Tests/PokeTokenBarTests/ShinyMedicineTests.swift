import XCTest
@testable import PokeTokenBar

@MainActor
final class ShinyMedicineTests: XCTestCase {
    private func fixture(graduatedCount: Int, stock: Int = 0, tokens: Int = 3_000_000_000) throws
        -> (store: CompanionStore, file: URL, defaults: UserDefaults) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("state.json")
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: suite)
        }
        defaults.set(0.1, forKey: "shopDifficulty")
        var state = CompanionState()
        state.installBaselineSet = true
        state.usedSinceInstall = tokens
        state.inventory["shinyMedicine"] = stock
        state.dex = (0..<graduatedCount).map { index in
            DexEntry(id: "owned-\(index)", baseID: 25, finalID: 26, chainOrder: [25, 26],
                     rarity: .common, caughtAt: Date(timeIntervalSince1970: Double(index)),
                     isShiny: index == 1, nature: .adamant)
        }
        state.dex.append(DexEntry(id: "released", baseID: 25, finalID: 25, chainOrder: [25],
                                  rarity: .common, caughtAt: nil, releasedAt: Date()))
        state.active = MonState(baseID: 25, pathIDs: [25], stageIndex: 0, usedAtStage: 0,
                                rarity: .common, totalForms: 2)
        try JSONEncoder().encode(state).write(to: file)
        return (CompanionStore(fileURL: file, defaults: defaults), file, defaults)
    }

    func testPurchasingRequires150GraduatesAndUsesShopDifficulty() throws {
        let belowThreshold = try fixture(graduatedCount: 149).store
        XCTAssertFalse(belowThreshold.canBuy(.shinyMedicine))
        XCTAssertFalse(belowThreshold.buy(.shinyMedicine))
        XCTAssertEqual(belowThreshold.availableTokens, 3_000_000_000)
        let insufficient = try fixture(graduatedCount: 150, tokens: 599_999_999).store
        XCTAssertFalse(insufficient.buy(.shinyMedicine))

        let (store, file, defaults) = try fixture(graduatedCount: 150, tokens: 1_200_000_000)
        for (difficulty, expectedPrice) in [(0.1, 600_000_000), (1.0, 6_000_000_000), (2.0, 12_000_000_000)] {
            store.setShopDifficulty(difficulty)
            XCTAssertEqual(store.price(of: ItemKind.shinyMedicine), expectedPrice)
            XCTAssertEqual(store.price(of: ShopEntry.item(.shinyMedicine)), expectedPrice)
        }
        XCTAssertFalse(store.buy(.shinyMedicine))
        store.setShopDifficulty(0.1)
        XCTAssertTrue(store.shopEntries.contains(.item(.shinyMedicine)))
        XCTAssertEqual(TokenFormatter.compact(try XCTUnwrap(store.price(of: .shinyMedicine))), "600M")
        XCTAssertEqual(L(.ko).itemName(.shinyMedicine), "반짝이는 이슬")
        XCTAssertEqual(L(.ko).itemDescription(.shinyMedicine), "이걸 먹은 포켓몬의 색깔이..?!")
        XCTAssertEqual(store.maxBuyCount(.shinyMedicine), 2)
        XCTAssertTrue(store.buy(.shinyMedicine, count: 2))
        XCTAssertEqual(store.availableTokens, 0)
        let reloaded = CompanionStore(fileURL: file, defaults: defaults)
        XCTAssertEqual(reloaded.itemCount(.shinyMedicine), 2)
        XCTAssertEqual(reloaded.availableTokens, 0)
    }

    func testSafariCatchCountsAsThe150thGraduatedPokemon() throws {
        let (store, file, defaults) = try fixture(graduatedCount: 149)
        var state = store.state
        state.inventory[ItemKind.safariTicket.rawValue] = 1
        try JSONEncoder().encode(state).write(to: file)
        let safariStore = CompanionStore(fileURL: file, defaults: defaults)
        try safariStore.startSafari(area: .forest, catalog: SafariCatalog.load())
        state = safariStore.state
        var session = try XCTUnwrap(state.safariSession)
        session.carried = try XCTUnwrap(session.wild)
        state.safariSession = session
        try JSONEncoder().encode(state).write(to: file)

        let resumed = CompanionStore(fileURL: file, defaults: defaults)
        XCTAssertFalse(resumed.canBuy(.shinyMedicine))
        try resumed.safariExit()
        XCTAssertEqual(resumed.shinyMedicineGraduationCount, 150)
        XCTAssertTrue(resumed.buy(.shinyMedicine))
    }

    func testUseChangesOnlyTheSelectedPokemonAndConsumesOneMedicine() throws {
        let (store, file, defaults) = try fixture(graduatedCount: 3, stock: 2)
        let original = try XCTUnwrap(store.shinyMedicineTargets.first { $0.id == "owned-0" })
        let activeID = try XCTUnwrap(store.state.active?.profile?.instanceID)
        XCTAssertEqual(Set(store.shinyMedicineTargets.map(\.id)), ["owned-0", "owned-2"])
        for invalid in ["missing", "released", "owned-1", activeID] {
            XCTAssertFalse(store.useShinyMedicine(entryID: invalid))
        }
        XCTAssertEqual(store.itemCount(.shinyMedicine), 2)
        XCTAssertTrue(store.useShinyMedicine(entryID: original.id))
        XCTAssertEqual(store.itemCount(.shinyMedicine), 1)
        XCTAssertFalse(store.useShinyMedicine(entryID: original.id))
        XCTAssertFalse(store.useShinyMedicine(entryID: activeID))

        let reloaded = CompanionStore(fileURL: file, defaults: defaults)
        let converted = try XCTUnwrap(reloaded.state.dex.first { $0.id == original.id })
        XCTAssertTrue(converted.isShiny)
        var expectedProfile = try XCTUnwrap(original.profile)
        expectedProfile.adjustFriendship(by: -15)
        XCTAssertEqual(converted.profile, expectedProfile)
        XCTAssertEqual(converted.caughtAt, original.caughtAt)
        XCTAssertEqual(converted.nature, original.nature)
        XCTAssertEqual(converted.chainOrder, original.chainOrder)
        XCTAssertFalse(reloaded.state.dex.first { $0.id == "owned-2" }?.isShiny ?? true)
        XCTAssertFalse(reloaded.currentIsShiny)
        XCTAssertEqual(reloaded.itemCount(.shinyMedicine), 1)
        XCTAssertTrue(reloaded.useShinyMedicine(entryID: "owned-2"))
        XCTAssertEqual(reloaded.itemCount(.shinyMedicine), 0)
        XCTAssertFalse(reloaded.useShinyMedicine(entryID: "owned-2"))
    }

    func testFailedSaveLeavesWalletStockAndPokemonIntact() throws {
        let (store, file, _) = try fixture(graduatedCount: 150, stock: 1)
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        XCTAssertFalse(store.buy(.shinyMedicine))
        XCTAssertFalse(store.useShinyMedicine(entryID: "owned-0"))
        XCTAssertEqual(store.availableTokens, 3_000_000_000)
        XCTAssertEqual(store.itemCount(.shinyMedicine), 1)
        XCTAssertFalse(store.state.dex.first?.isShiny ?? true)
    }
}
