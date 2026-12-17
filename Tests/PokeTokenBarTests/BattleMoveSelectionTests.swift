import XCTest
@testable import PokeTokenBar

final class BattleMoveSelectionTests: XCTestCase {
    private func member(_ id: String) -> BattleCombatant {
        .init(id: id, speciesID: 25, name: id, level: 100, shiny: false, active: true,
              form: nil, fainted: false, hp: 100, maxHP: 100, status: "", stats: nil)
    }

    private func move(_ name: String, index: Int, pp: Int = 10, disabled: Bool = false,
                      targetRequired: Bool = false, targets: [BattleTarget] = []) -> BattleMove {
        .init(index: index, name: name, apiName: nil, pp: pp, maxPP: 10, disabled: disabled,
              type: "Normal", power: 40, category: "Physical", description: nil,
              matchups: nil, targetRequired: targetRequired, targets: targets)
    }

    private func slot(_ number: Int, moves: [BattleMove] = [], mustSwitch: Bool = false,
                      canPass: Bool = false) -> BattleSlot {
        .init(slot: number, mustSwitch: mustSwitch, canPass: canPass, trapped: false, moves: moves)
    }

    private func frame(_ turn: Int, own: [BattleCombatant], slots: [BattleSlot]) -> BattleFrame {
        .init(revision: "test", turn: turn, decisionID: "\(turn)", preview: false, waiting: false,
              own: own, foe: [], slots: slots, log: [], ended: false, winner: nil)
    }

    func testRestoresEachSubmittedMoveWithCurrentIndexAndTarget() {
        let first = member("first")
        let second = member("second")
        var selection = BattleMoveSelection()
        selection.record([0: .init(kind: "move", index: 2, target: 1, mega: true),
                          1: .init(kind: "move", index: 1, target: 0)],
                         in: frame(1, own: [first, second], slots: [
                            slot(0, moves: [move("Tackle", index: 2)]),
                            slot(1, moves: [move("Growl", index: 1)]),
                         ]))
        let next = frame(2, own: [first, second], slots: [
            slot(0, moves: [move("Tackle", index: 1, targetRequired: true, targets: [.init(location: 2, name: "Foe")])]),
            slot(1, moves: [move("Growl", index: 3)]),
        ])
        XCTAssertEqual(selection.defaults(in: next), [
            0: .init(kind: "move", index: 1, target: 2),
            1: .init(kind: "move", index: 3, target: 0),
        ])
    }

    func testSkipsUnavailableMovesAndReplacementPokemon() {
        let first = member("first")
        var selection = BattleMoveSelection()
        selection.record([0: .init(kind: "move", index: 1, target: 0)],
                         in: frame(1, own: [first], slots: [slot(0, moves: [move("Tackle", index: 1)])]))
        for unavailable in [move("Tackle", index: 1, pp: 0), move("Tackle", index: 1, disabled: true),
                            move("Growl", index: 1), move("Tackle", index: 1, targetRequired: true)] {
            XCTAssertTrue(selection.defaults(in: frame(2, own: [first], slots: [slot(0, moves: [unavailable])])).isEmpty)
        }
        let available = slot(0, moves: [move("Tackle", index: 1)])
        XCTAssertTrue(selection.defaults(in: frame(2, own: [member("replacement")], slots: [available])).isEmpty)
        XCTAssertTrue(selection.defaults(in: frame(3, own: [first], slots: [available])).isEmpty)
    }

    func testForcedReplacementKeepsSurvivingPartnersPreviousMove() {
        let first = member("first")
        let second = member("second")
        let moveSlot = slot(1, moves: [move("Growl", index: 1)])
        var selection = BattleMoveSelection()
        let growl = BattleAction(kind: "move", index: 1, target: 0)
        selection.record([1: growl], in: frame(1, own: [first, second], slots: [slot(0), moveSlot]))
        let replacement = frame(1, own: [first, second], slots: [slot(0, mustSwitch: true), slot(1, canPass: true)])
        XCTAssertEqual(selection.defaults(in: replacement), [1: .pass])
        selection.record([0: .init(kind: "switch", index: 3, target: 0), 1: .pass], in: replacement)
        XCTAssertEqual(selection.defaults(in: frame(2, own: [member("replacement"), second], slots: [slot(0), moveSlot])),
                       [1: growl])
    }
}
