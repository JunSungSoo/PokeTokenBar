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
