import SwiftUI
import XCTest
@testable import PokeTokenBar

@MainActor
final class BattleSwitchPickerTests: XCTestCase {
    private func member(_ species: Int, active: Bool = false, hp: Int = 85, moves: [String]? = nil,
                        item: String? = nil, types: [String]? = nil) -> BattleCombatant {
        BattleCombatant(id: String(species), speciesID: species, name: "", level: 100, shiny: false,
                        active: active, form: nil, fainted: hp == 0, hp: hp, maxHP: 150, status: "",
                        stats: nil, item: item, moveIDs: moves, visibleTypes: types)
    }
    private var party: [BattleCombatant] {
        [member(6, active: true, moves: ["fly", "protect"]), member(9, active: true, moves: ["surf"]),
         member(26, moves: ["thunderbolt", "thunderwave", "protect", "voltswitch"], item: "leftovers"),
         member(130, hp: 0, moves: ["waterfall", "icefang", "crunch", "dragondance"]),
         member(143, hp: 29, moves: ["surf"]), member(94, hp: 65, moves: ["hypnosis"])]
    }
    private var opponents: [BattleCombatant] {
        [member(130, active: true), member(260, active: true)]
    }
    private func slot(forced: Bool = false, trapped: Bool = false) -> BattleSlot {
        BattleSlot(slot: 0, mustSwitch: forced, canPass: false, trapped: trapped, moves: [])
    }

    func testCurrentMovesAndLiveOpponentTypesDriveEachSideIndependently() {
        let candidate = BattleSwitchOption(pokemon: party[4], registered: nil, opponents: opponents)
        XCTAssertEqual(candidate.matchups.map(\.multiplier), [0.5, 1])
        let soaked = member(6, active: true, types: ["Water"])
        let changed = BattleSwitchOption(pokemon: party[4], registered: nil, opponents: [soaked])
        XCTAssertEqual(changed.matchups.first?.multiplier, 0.5)
        let remaining = BattleSwitchOption(pokemon: party[2], registered: nil,
                                         opponents: [member(130, active: true, hp: 0), opponents[1]])
        XCTAssertEqual(remaining.matchups.map(\.multiplier), [nil, 0])
        let leftOnly = BattleSwitchOption(pokemon: party[2], registered: nil,
                                          opponents: [opponents[0], member(260, active: true, hp: 0)])
        XCTAssertEqual(leftOnly.matchups.map(\.multiplier), [4, nil])
        let status = BattleSwitchOption(pokemon: party[5], registered: nil, opponents: opponents)
        XCTAssertEqual(status.matchups.map(\.advantage), [.neutral, .neutral])
    }

    func testSwitchUsesFrameOrderAndRejectsActiveFaintedReservedAndTrapped() {
        let reserved = [1: BattleAction(kind: "switch", index: 3, target: 0)]
        func action(_ id: String, _ slot: BattleSlot) -> BattleAction? {
            BattleSwitchOption.action(for: id, in: party, slot: slot, choices: reserved)
        }
        XCTAssertNil(action("6", slot()))
        XCTAssertNil(action("130", slot()))
        XCTAssertNil(action("26", slot()))
        XCTAssertNil(action("143", slot(trapped: true)))
        XCTAssertEqual(action("143", slot(forced: true, trapped: true)),
                       BattleAction(kind: "switch", index: 5, target: 0))
    }

    func testCurrentItemAndMovesOverrideOriginalRegistration() {
        let stored = BattlePokemon(id: "26", speciesID: 26, species: "raichu", displayName: "", level: 100,
            ability: "static", nature: "hardy", gender: "", shiny: false, form: nil, ivs: [:],
            stats: [:], moves: ["thunderbolt"], item: "leftovers")
        let current = BattleSwitchOption(pokemon: member(26, moves: ["surf"], item: ""),
                                         registered: stored, opponents: opponents)
        XCTAssertEqual(current.moves, ["surf"])
        XCTAssertEqual(current.matchups.first?.multiplier, 0.5)
        XCTAssertEqual(current.itemName(.ko), L(.ko).battleNoItem)
        let legacy = BattleSwitchOption(pokemon: member(26), registered: stored, opponents: opponents)
        XCTAssertEqual(legacy.moves, ["thunderbolt"])
        XCTAssertEqual(legacy.matchups.map(\.multiplier), [4, 0])
    }

    func testDoublesBorderMatchesLeftAndRightOpponents() throws {
        func colors(_ targets: [BattleCombatant], moves: [String] = ["thunderbolt"]) throws -> (NSColor, NSColor) {
            let option = BattleSwitchOption(pokemon: member(26, moves: moves), registered: nil, opponents: targets)
            let border = BattleSwitchBorder(matchups: option.matchups).frame(width: 200, height: 80)
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(ImageRenderer(content: border).cgImage))
            return (try XCTUnwrap(bitmap.colorAt(x: 1, y: 40)?.usingColorSpace(.deviceRGB)),
                    try XCTUnwrap(bitmap.colorAt(x: 198, y: 40)?.usingColorSpace(.deviceRGB)))
        }
        let (left, right) = try colors(opponents)
        XCTAssertGreaterThan(left.greenComponent, left.redComponent)
        XCTAssertGreaterThan(right.redComponent, right.greenComponent)
        let rightOnly = try colors([member(130, active: true, hp: 0), opponents[1]])
        XCTAssertEqual(rightOnly.0.alphaComponent, 0)
        XCTAssertGreaterThan(rightOnly.1.redComponent, rightOnly.1.greenComponent)
        let leftOnly = try colors([opponents[0], member(260, active: true, hp: 0)])
        XCTAssertGreaterThan(leftOnly.0.greenComponent, leftOnly.0.redComponent)
        XCTAssertEqual(leftOnly.1.alphaComponent, 0)
        let mixed = try colors(opponents, moves: ["thunderbolt", "quick-attack"])
        XCTAssertEqual(mixed.1.alphaComponent, 0)
        let status = try colors(opponents, moves: ["thunder-wave", "protect"])
        XCTAssertEqual(status.0.alphaComponent, 0)
        XCTAssertEqual(status.1.alphaComponent, 0)
        let single = try colors([opponents[0]])
        XCTAssertGreaterThan(single.0.greenComponent, single.0.redComponent)
        XCTAssertGreaterThan(single.1.greenComponent, single.1.redComponent)
    }

    func testItemTakenFromTrainerIsNotReportedAsEmpty() {
        let current = member(26, moves: ["trick"], item: "eviolite")
        let option = BattleSwitchOption(pokemon: current, registered: nil, opponents: opponents)
        XCTAssertEqual(option.itemName(.ko), "진화의휘석")
        XCTAssertTrue(L(.ko).battleSwitchSummary(current).contains("진화의휘석"))
        XCTAssertEqual(option.itemName(.en), "Eviolite")
        XCTAssertTrue(L(.en).battleSwitchSummary(current).contains("Eviolite"))
    }

    func testFullPartyFitsTheBattleWindow() throws {
        for language in AppLanguage.allCases {
            let picker = BattleSwitchPicker(party: party, opponents: opponents, registeredTeam: [],
                slot: slot(), choices: [:], language: language, onSelect: { _ in }, onCancel: {})
            let image = try XCTUnwrap(ImageRenderer(content: picker).cgImage)
            XCTAssertLessThanOrEqual(image.width, 660)
            XCTAssertLessThanOrEqual(image.height, 600)
        }
    }
}
