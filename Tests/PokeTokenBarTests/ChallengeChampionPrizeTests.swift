import XCTest
@testable import PokeTokenBar

private struct ChampionPrizeProvider: PokeProviding {
    func line(baseSpeciesID: Int) async throws -> EvoLine {
        guard let line = ChallengePrizeCatalog.line(for: baseSpeciesID) else { throw ChallengeFailure.invalidReward }
        return line
    }
    func baseSpeciesIndex() async throws -> [BaseSpecies] { [] }
    func baseSpecies(id: Int) async throws -> BaseSpecies? { nil }
}

@MainActor
final class ChallengeChampionPrizeTests: XCTestCase {
    func testCatalogIncludesUnownedBaseSpeciesLegendariesAndMythicals() throws {
        let ids = ChallengePrizeCatalog.baseSpeciesIDs
        XCTAssertEqual(ids.count, 329)
        XCTAssertEqual(ids, ids.sorted())
        for speciesID in [1, 132, 151, 172, 493, 643, 649] { XCTAssertTrue(ids.contains(speciesID)) }
        for speciesID in [5, 6, 25, 650] { XCTAssertFalse(ids.contains(speciesID)) }
        XCTAssertEqual(ChallengePrizeCatalog.line(for: 151)?.rarity, .legendary)
        XCTAssertEqual(ChallengePrizeCatalog.line(for: 643)?.rarity, .legendary)
        XCTAssertEqual(ChallengePrizeCatalog.line(for: 172)?.tree.finalIDs, [26])
    }

    func testPrizeWaitsForGraduationThenStartsAtLevelOneAndPersists() async throws {
        let helper = ChallengeRunTests(), save = try helper.store()
        try save.start(team: helper.team(), catalogVersion: "prize", encounterCount: 1)
        try helper.victory(save)
        try save.offerChampionReward()
        let file = save.url.deletingLastPathComponent().appendingPathComponent("companion.json")
        let suite = "ChampionPrize.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: save.url.deletingLastPathComponent()) }
        let store = CompanionStore(provider: ChampionPrizeProvider(), fileURL: file,
                                   dittoDisguiseRollingEnabled: false, defaults: defaults)
        await store.hatch(baseID: 132)
        let activeID = try XCTUnwrap(store.state.active?.profile?.instanceID)
        let choice = ChallengePrizeChoice(speciesID: 4, isShiny: true)
        XCTAssertThrowsError(try save.prepareChampionPrize(.init(speciesID: 6, isShiny: true)))
        try save.prepareChampionPrize(choice)
        let run = try XCTUnwrap(save.run)
        try store.claimChallengeChampionPrize(run)
        try store.claimChallengeChampionPrize(run)
        XCTAssertEqual(store.availableTokens, 5_000_000_000)
        XCTAssertEqual(store.state.usedSinceInstall, 0)
        XCTAssertEqual(store.itemCount(.shinyMedicine), 3)
        XCTAssertEqual(store.state.active?.profile?.instanceID, activeID)
        XCTAssertEqual(store.state.pendingChampionPokemon, [choice])
        try save.finishChampionReward()
        store.applyUsage(try XCTUnwrap(store.state.active?.phaseThreshold))
        XCTAssertTrue(store.state.dex.contains { $0.id == activeID })
        XCTAssertEqual(store.state.active?.currentID, 4)
        XCTAssertEqual(store.state.active?.profile?.level, 1)
        XCTAssertEqual(store.state.active?.profile?.growthTokens, 0)
        XCTAssertEqual(store.state.active?.isShiny, true)
        XCTAssertEqual(store.state.pendingChampionPokemon, [])
        let reloaded = CompanionStore(provider: ChampionPrizeProvider(), fileURL: file, defaults: defaults)
        XCTAssertEqual(reloaded.state.active?.profile?.level, 1)
        XCTAssertEqual(reloaded.availableTokens, 5_000_000_000)
        XCTAssertEqual(reloaded.itemCount(.shinyMedicine), 3)
    }

    func testSinglesAndDoublesPrizesQueueInOrderAndPreservePurchasedEgg() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let suite = "ChampionQueue.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let collection = directory.appendingPathComponent("companion.json")
        var initial = CompanionState()
        initial.eggTier = .rare
        initial.eggUsage = 100
        try JSONEncoder().encode(initial).write(to: collection)
        let first = ChallengePrizeChoice(speciesID: 151, isShiny: true)
        let second = ChallengePrizeChoice(speciesID: 643, isShiny: false)
        do {
            let store = CompanionStore(provider: ChampionPrizeProvider(), fileURL: collection, defaults: defaults)
            let helper = ChallengeRunTests()
            for (mode, choice) in [(BattleMode.singles, first), (.doubles, second)] {
                let save = ChallengeRunStore(url: directory.appendingPathComponent(mode.rawValue), mode: mode)
                try save.start(team: helper.team(), catalogVersion: "prize", encounterCount: 1)
                try helper.victory(save)
                try save.offerChampionReward()
                try save.prepareChampionPrize(choice)
                try store.claimChallengeChampionPrize(try XCTUnwrap(save.run))
                try save.finishChampionReward()
            }
            XCTAssertNil(store.state.active)
            XCTAssertEqual(store.state.eggTier, .rare)
            XCTAssertEqual(store.state.eggUsage, 100)
        }

        let restored = CompanionStore(provider: ChampionPrizeProvider(), fileURL: collection,
                                      dittoDisguiseRollingEnabled: false, defaults: defaults)
        XCTAssertEqual(restored.state.pendingChampionPokemon, [first, second])
        XCTAssertEqual(restored.availableTokens, 10_000_000_000)
        XCTAssertEqual(restored.itemCount(.shinyMedicine), 6)
        let candyPrice = try XCTUnwrap(restored.price(of: .rareCandy))
        XCTAssertTrue(restored.buyRareCandy())
        XCTAssertEqual(restored.availableTokens, 10_000_000_000 - candyPrice)
        XCTAssertEqual(restored.state.usedSinceInstall, 0)
        await restored.hatch(baseID: 132)
        XCTAssertEqual(restored.state.active?.currentID, 132)
        for choice in [first, second] {
            restored.applyUsage(try XCTUnwrap(restored.state.active?.phaseThreshold))
            XCTAssertEqual(restored.state.active?.currentID, choice.speciesID)
            XCTAssertEqual(restored.state.active?.isShiny, choice.isShiny)
            XCTAssertEqual(restored.state.active?.profile?.level, 1)
        }
        XCTAssertEqual(restored.state.pendingChampionPokemon, [])
    }

    func testRestoringBeforeAClaimRollsBackTheWholeChampionPrize() throws {
        let helper = ChallengeRunTests(), save = try helper.store()
        try save.start(team: helper.team(), catalogVersion: "prize", encounterCount: 1)
        try helper.victory(save)
        try save.offerChampionReward()
        let choice = ChallengePrizeChoice(speciesID: 151, isShiny: true)
        try save.prepareChampionPrize(choice)
        let run = try XCTUnwrap(save.run)
        let directory = save.url.deletingLastPathComponent()
        let suite = "ChampionRestore.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        var before = CompanionState()
        before.eggTier = .rare
        let collection = directory.appendingPathComponent("companion.json")
        try JSONEncoder().encode(before).write(to: collection)
        let store = CompanionStore(provider: ChampionPrizeProvider(), fileURL: collection, defaults: defaults)
        try store.claimChallengeChampionPrize(run)
        XCTAssertEqual(store.availableTokens, 5_000_000_000)
        XCTAssertEqual(store.state.pendingChampionPokemon, [choice])
        try JSONEncoder().encode(store.state)
            .write(to: directory.appendingPathComponent(SaveTransfer.backupFilePrefix + "test.json"))

        let imported = SaveTransfer.rebasedForThisDevice(before, current: store.state,
                                                        todayTokensByProvider: [:], todayDate: "2026-12-28", hasUsageData: false)
        try JSONEncoder().encode(imported).write(to: collection)
        let restored = CompanionStore(provider: ChampionPrizeProvider(), fileURL: collection, defaults: defaults)
        XCTAssertEqual(restored.availableTokens, 0)
        XCTAssertEqual(restored.itemCount(.shinyMedicine), 0)
        XCTAssertNil(restored.state.pendingChampionPokemon)
        try restored.claimChallengeChampionPrize(run)
        XCTAssertEqual(restored.availableTokens, 5_000_000_000)
        XCTAssertEqual(restored.itemCount(.shinyMedicine), 3)
        XCTAssertEqual(restored.state.pendingChampionPokemon, [choice])
    }

    func testClaimDoesNotReplaceAnUnstartedPurchasedRegularEgg() throws {
        let helper = ChallengeRunTests(), save = try helper.store()
        try save.start(team: helper.team(), catalogVersion: "prize", encounterCount: 1)
        try helper.victory(save)
        try save.offerChampionReward()
        let choice = ChallengePrizeChoice(speciesID: 151, isShiny: false)
        try save.prepareChampionPrize(choice)
        let directory = save.url.deletingLastPathComponent()
        let suite = "ChampionRegularEgg.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: directory) }
        let collection = directory.appendingPathComponent("companion.json")
        var initial = CompanionState()
        initial.usedSinceInstall = 10_000_000_000
        initial.active = MonState(baseID: 132, pathIDs: [132], stageIndex: 0, usedAtStage: 0,
                                  rarity: .rare, totalForms: 1, profile: .generate(seed: 42))
        try JSONEncoder().encode(initial).write(to: collection)
        let store = CompanionStore(provider: ChampionPrizeProvider(), fileURL: collection, defaults: defaults)
        XCTAssertTrue(store.buyEgg(nil))
        XCTAssertGreaterThan(store.state.spentTokens, 0)
        XCTAssertNil(store.state.eggTier)
        XCTAssertEqual(store.state.eggUsage, 0)
        try store.claimChallengeChampionPrize(try XCTUnwrap(save.run))
        XCTAssertNil(store.state.active)
        XCTAssertEqual(store.state.pendingChampionPokemon, [choice])
    }
}
