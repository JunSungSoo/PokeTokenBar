import SwiftUI
import XCTest
@testable import PokeTokenBar

@MainActor
final class BattleTeamPreviewTests: XCTestCase {
    private func member(_ id:Int,_ key:String)->BattleRosterMember {
        BattleRosterMember(BattlePokemon(id:key,speciesID:id,species:"",displayName:"",level:50,
            ability:"",nature:"hardy",gender:"",shiny:false,form:nil,ivs:[:],stats:[:],moves:[]))
    }
    func testSortingOwnPreviewUsesIndividualHistoryWithoutReorderingRegistration() {
        let own = [member(6, "fire"), member(25, "electric"), member(9, "water")]
        var state = CompanionState()
        state.dex = own.enumerated().map { index, pokemon in
            DexEntry(id: pokemon.id, baseID: pokemon.speciesID, finalID: pokemon.speciesID,
                     chainOrder: [pokemon.speciesID], rarity: .common,
                     caughtAt: Date(timeIntervalSince1970: Double(index)))
        }
        state.recordPokemonUse(["electric"])
        var filter = PokemonSelectionSearch()
        XCTAssertEqual(filter.roster(own, in: state).map(\.id), ["water", "electric", "fire"])
        filter.sort = .statsDescending
        XCTAssertEqual(filter.roster(own, in: state).map(\.id), ["fire", "water", "electric"])
        filter.sort = .recentlyUsed
        XCTAssertEqual(filter.roster(own, in: state).map(\.id), ["electric", "water", "fire"])
        XCTAssertEqual(own.map(\.id), ["fire", "electric", "water"])
    }

    private func attacker(_ id: Int, _ key: String, _ moves: [String], form: PokemonForm? = nil) -> BattlePokemon {
        BattlePokemon(id: key, speciesID: id, species: "", displayName: "", level: 50, ability: "",
                      nature: "hardy", gender: "", shiny: false, form: form, ivs: [:], stats: [:], moves: moves)
    }

    func testRosterUsesBestAttackEvenWhenSpeciesTypeAndStatusSuggestOtherwise() {
        let gyarados = member(130, "gyarados")
        func matchup(_ moves: [String], against foe: BattleRosterMember) -> BattleRosterMatchup {
            BattleRosterMatchup.evaluate(attacker(6, "fire", moves), against: foe)
        }
        XCTAssertEqual(matchup(["thunder-wave", "surf", "thunder-punch"], against: gyarados).multiplier, 4)
        XCTAssertEqual(matchup(["thunder-wave", "surf"], against: gyarados).advantage, .weak)
        XCTAssertEqual(matchup(["tackle", "surf"], against: gyarados).advantage, .neutral)
        XCTAssertEqual(matchup(["thunderbolt"], against: member(260, "swampert")).multiplier, 0)
        XCTAssertEqual(matchup(["shadow-ball"], against: member(212, "scizor")).multiplier, 0.5)
        XCTAssertEqual(matchup(["moonblast"], against: member(445, "garchomp")).multiplier, 2)
        XCTAssertNil(matchup(["protect", "thunder-wave"], against: gyarados).multiplier)
        XCTAssertEqual(matchup([], against: gyarados).advantage, .neutral)
        let arceus = attacker(493, "arceus", ["judgment"], form: PokemonForm("electric"))
        XCTAssertEqual(BattleRosterMatchup.evaluate(arceus, against: gyarados).multiplier, 4)
        let values = ["hp": 31, "atk": 31, "def": 31, "spe": 31, "spa": 30, "spd": 31]
        let hiddenPower = BattleRosterMatchup.evaluate(moves: ["hidden-power"], speciesID: 6,
                                                       form: nil, ivs: values, against: ["water", "flying"])
        XCTAssertEqual(hiddenPower.multiplier, 4)
    }
    private var registered: [BattlePokemon] {
        [attacker(6, "fire", ["thunderbolt"]), attacker(26, "electric", ["surf", "thunder-wave"])]
    }

    func testLastSelectedMemberUpdatesOpponentBorderAndClearingRestoresIt() throws {
        let own=[member(6,"fire"),member(26,"electric")]
        let foe=[member(130,"foe")]
        func border(_ selected:[String]) throws -> (green:Int,red:Int) {
            let view=BattleTeamPreview(own:own,opponent:foe,selected:selected,mode:.singles,language:.ko,enabled:true,onSelect:{_ in},registeredTeam:registered)
            let image=try XCTUnwrap(ImageRenderer(content:view.frame(width:320)).cgImage)
            let bitmap=NSBitmapImageRep(cgImage:image)
            var green=0,red=0
            for y in (bitmap.pixelsHigh-82)..<(bitmap.pixelsHigh-10) {
                let color=try XCTUnwrap(bitmap.colorAt(x:1,y:y)?.usingColorSpace(.deviceRGB))
                if color.greenComponent>color.redComponent*1.5 && color.greenComponent>color.blueComponent*1.5 {green+=1}
                if color.redComponent>color.greenComponent*1.5 && color.redComponent>color.blueComponent*1.5 {red+=1}
            }
            return(green,red)
        }
        XCTAssertGreaterThan(try border(["fire","electric"]).red,10)
        XCTAssertGreaterThan(try border(["electric","fire"]).green,10)
        let empty=try border([])
        XCTAssertEqual(empty.green,0);XCTAssertEqual(empty.red,0)
    }
    func testChallengeUsesTheSameBordersWithSixSelections()throws {
        let own=[member(6,"fire"),member(26,"electric"),member(3,"grass"),member(9,"water"),member(143,"normal"),member(94,"ghost")]
        let foe=[member(130,"foe")]
        func pixels(_ selected:[String])throws->(green:Int,red:Int) {
            let view=BattleTeamPreview(own:own,opponent:foe,selected:selected,mode:.singles,language:.ko,enabled:true,onSelect:{_ in},selectionLimit:6,registeredTeam:registered)
            let bitmap=NSBitmapImageRep(cgImage:try XCTUnwrap(ImageRenderer(content:view.frame(width:620)).cgImage))
            var green=0,red=0
            for y in (bitmap.pixelsHigh-82)..<(bitmap.pixelsHigh-10) {
                let c=try XCTUnwrap(bitmap.colorAt(x:1,y:y)?.usingColorSpace(.deviceRGB))
                if c.greenComponent>c.redComponent*1.5 && c.greenComponent>c.blueComponent*1.5{green+=1}
                if c.redComponent>c.greenComponent*1.5 && c.redComponent>c.blueComponent*1.5{red+=1}
            }
            return(green,red)
        }
        XCTAssertGreaterThan(try pixels(["grass","water","normal","ghost","fire","electric"]).red,10)
        XCTAssertGreaterThan(try pixels(["grass","water","normal","ghost","electric","fire"]).green,10)
        XCTAssertEqual(try pixels([]).green,0);XCTAssertEqual(try pixels([]).red,0)
    }
    func testRosterTypesUseBW2AndFormsInTheSelectedLanguage() {
        let catalog=BattleTextCatalog.shared
        XCTAssertEqual(catalog.speciesTypeNames(130,form:nil,language:.ko),"물 / 비행")
        XCTAssertEqual(catalog.speciesTypeNames(36,form:nil,language:.ko),"노말")
        XCTAssertEqual(catalog.speciesTypeNames(479,form:PokemonForm("wash"),language:.ko),"전기 / 물")
        XCTAssertEqual(catalog.speciesTypeNames(479,form:nil,language:.en),"Electric / Ghost")
        XCTAssertEqual(catalog.speciesTypeNames(413,form:PokemonForm("sandy"),language:.ko),"벌레 / 땅")
        for language in AppLanguage.allCases {
            for id in 1...649 { XCTAssertFalse(catalog.speciesTypeNames(id,form:nil,language:language).isEmpty) }
        }
    }
    func testBothSixMemberRostersRenderTogetherWithinTheLobbyInEveryLanguage() throws {
        func roster(_ prefix: String, _ ids: [Int]) -> [BattleRosterMember] {
            ids.enumerated().map { index, id in
                BattleRosterMember(BattlePokemon(id: prefix + String(index), speciesID: id, species: "", displayName: "", level: 50,
                    ability: "", nature: "hardy", gender: "", shiny: false, form: nil, ivs: [:], stats: [:], moves: []))
            }
        }
        let own = roster("a", [26,181,310,101,587,618]), foe = roster("b", [130,80,59,134,212,143])
        for language in AppLanguage.allCases {
            for mode in BattleMode.allCases {
                let view = BattleTeamPreview(own: own, opponent: foe, selected: Array(own.prefix(mode.battleSize)).map(\.id),
                    mode: mode, language: language, enabled: true, onSelect: { _ in })
                let image = try XCTUnwrap(ImageRenderer(content: view.frame(width: 320)).cgImage)
                XCTAssertLessThanOrEqual(image.height, 240, "Both rosters must be visible together: \(language) \(mode)")
                XCTAssertGreaterThan(image.height, 150)
                XCTAssertFalse(L(language).battleWaitingForRoster.isEmpty)
            }
        }
    }
}
