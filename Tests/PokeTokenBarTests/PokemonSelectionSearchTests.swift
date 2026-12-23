import XCTest
@testable import PokeTokenBar

final class PokemonSelectionSearchTests: XCTestCase {
    func testNamesAndNumbersFindIndividualsWithoutSavedNamesInOriginalOrder() {
        let entries = [
            DexEntry(id: "first", baseID: 25, finalID: 25, chainOrder: [25], rarity: .common, caughtAt: nil),
            DexEntry(id: "other", baseID: 6, finalID: 6, chainOrder: [6], rarity: .common, caughtAt: nil),
            DexEntry(id: "second", baseID: 25, finalID: 25, chainOrder: [25], rarity: .common, caughtAt: nil),
        ]
        for query in [" 피카츄 ", "PIKA", "ピカチュウ", "#25"] {
            XCTAssertEqual(PokemonSelectionSearch.entries(entries, query: query).map(\.id), ["first", "second"])
        }
        XCTAssertEqual(PokemonSelectionSearch.entries(entries, query: "  ").map(\.id), ["first", "other", "second"])
        XCTAssertTrue(PokemonSelectionSearch.entries(entries, query: "missing").isEmpty)
    }

    func testRosterNameAndNumberOnlyFilterMatchingMembers() {
        let roster = [25, 6, 9]
        XCTAssertEqual(PokemonSelectionSearch.roster(roster, query: "리자몽", speciesID: \.self), [6])
        XCTAssertEqual(PokemonSelectionSearch.roster(roster, query: "#9", speciesID: \.self), [9])
        XCTAssertEqual(PokemonSelectionSearch.roster(roster, query: "", speciesID: \.self), roster)
    }
}

extension PokemonSelectionSearchTests {
    func testSortUsesGraduationDateAndBaseStatsWhileKeepingSameSpeciesDistinct() throws {
        var state = try JSONDecoder().decode(CompanionState.self, from: Data("{}".utf8))
        state.dex = [
            DexEntry(id: "first", baseID: 25, finalID: 25, chainOrder: [25], rarity: .common,
                     caughtAt: Date(timeIntervalSince1970: 1)),
            DexEntry(id: "third", baseID: 25, finalID: 25, chainOrder: [25], rarity: .common,
                     caughtAt: Date(timeIntervalSince1970: 3)),
            DexEntry(id: "second", baseID: 4, finalID: 6, chainOrder: [4, 5, 6], rarity: .common,
                     caughtAt: Date(timeIntervalSince1970: 2))
        ]
        var filter = PokemonSelectionSearch()
        func ids() -> [String] { filter.entries(state.dex, in: state).map(\.id) }
        XCTAssertEqual(ids(), ["third", "second", "first"])
        filter.sort = .statsDescending
        XCTAssertEqual(ids(), ["second", "third", "first"])
        filter.sort = .statsAscending
        XCTAssertEqual(ids(), ["third", "first", "second"])
        filter.sort = .recentlyUsed
        XCTAssertEqual(ids(), ["third", "second", "first"])
        state.recordPokemonUse(["first", "second"])
        XCTAssertEqual(ids(), ["first", "second", "third"])
        filter.query = "피카츄"
        XCTAssertEqual(ids(), ["first", "third"])
        XCTAssertEqual(state.dex.map(\.id), ["first", "third", "second"])
    }

    func testOfflineTotalsCoverAllSpeciesAndDifferentForms() {
        for speciesID in 1...649 {
            XCTAssertGreaterThan(PokemonSelectionSearch.baseStatTotal(speciesID, form: nil), 0)
        }
        XCTAssertEqual(PokemonSelectionSearch.baseStatTotal(479, form: nil), 440)
        XCTAssertEqual(PokemonSelectionSearch.baseStatTotal(479, form: PokemonForm("wash")), 520)
        XCTAssertEqual(PokemonSelectionSearch.baseStatTotal(493, form: PokemonForm("fairy")), 720)
    }

    @MainActor
    func testRecentUseSurvivesReloadAndIgnoresFailedItemsAndRepeatedBattleEvents() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        var state = CompanionState()
        state.dex = ["first", "second", "third"].map { id in
            DexEntry(id: id, baseID: 25, finalID: 25, chainOrder: [25], rarity: .common,
                     caughtAt: nil, profile: .generate(seed: 1, instanceID: id))
        }
        state.inventory = ["redMaple": 1, "shinyMedicine": 1]
        try JSONEncoder().encode(state).write(to: file)
        let store = CompanionStore(fileURL: file)
        store.recordPokemonUse(["second", "first"])
        XCTAssertTrue(store.recordFriendshipBattle(.lineup, match: "round", lineup: ["third", "second"]))
        XCTAssertEqual(store.state.recentPokemonIDs, ["third", "second", "first"])
        XCTAssertTrue(store.useRedMaple(entryID: "first"))
        XCTAssertFalse(store.useRedMaple(entryID: "second"))
        XCTAssertTrue(store.recordFriendshipBattle(.lineup, match: "round", lineup: ["third", "second"]))
        XCTAssertTrue(store.recordFriendshipBattle(.defeat, match: "round", lineup: ["third", "second"]))
        XCTAssertEqual(store.state.recentPokemonIDs, ["first", "third", "second"])
        XCTAssertTrue(store.useShinyMedicine(entryID: "second"))
        XCTAssertFalse(store.useShinyMedicine(entryID: "third"))
        XCTAssertEqual(CompanionStore(fileURL: file).state.recentPokemonIDs, ["second", "first", "third"])
    }
}
