import XCTest
@testable import PokeTokenBar

@MainActor final class ChallengeRewardsTests:XCTestCase {
    private func make(_ kind: ChallengeBuffKind = .attack, mode: BattleMode = .singles,
                      encounterCount: Int = 27) throws -> ChallengeRunStore {
        let helper=ChallengeRunTests(),temp=try helper.store()
        let save=ChallengeRunStore(url:temp.url,mode:mode,roll:{kind})
        var team=helper.team();team[0].item="leftovers";team[0].moves=["surf","protect","tackle","rest"]
        try save.start(team:team,catalogVersion:"rewards-test",encounterCount:encounterCount)
        return save
    }
    private func win(_ save:ChallengeRunStore,damage:Bool=true)throws {
        try save.beginEncounter(opponent:ChallengeRunTests().team("b"),seed:[1,2,3,4],policyRevision:"test",
                                useDoublesLineup:true)
        let run=try XCTUnwrap(save.run)
        var r=run.resources
        if damage {r[0].item="";r[0].hp=0;r[1].hp=123;r[1].status="tox";r[2].status="slp";r[2].sleepStart=3;r[2].sleepRemaining=2;for i in r.indices{for j in r[i].moves.indices{r[i].moves[j].pp=0}}}
        try save.accept(resources:r.filter{run.checkpoint?.lineup?.contains($0.id) ?? true},decision:nil,winner:0)
    }
    func testTeamRecoveryIsOfferedEveryThirdVictoryAndEveryEliteFourOrLaterVictory() throws {
        let routes: [(mode: BattleMode, finalRound: Int, teamRecoveryRounds: Set<Int>)] = [
            (.singles, 27, [3, 6, 9, 12, 15, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26]),
            (.doubles, 14, [3, 6, 9, 10, 11, 12, 13]),
        ]
        for route in routes {
            var save = try make(mode: route.mode, encounterCount: route.finalRound)
            for round in 1..<route.finalRound {
                let firstDoublesEliteFour = route.mode == .doubles && round == 9
                if firstDoublesEliteFour {
                    try save.prepareEncounter(order:["a0","a3","a4","a5"],items:[:])
                }
                try win(save)
                let offeredBuff: ChallengeBuffKind = round == 1 ? .attack : .speed
                XCTAssertEqual(save.run?.rewardRoll,offeredBuff)
                XCTAssertThrowsError(try save.advance());XCTAssertThrowsError(try save.skipUnavailableReward(eligible:[]))
                XCTAssertThrowsError(try save.apply(.buff(.defense)),"Only the offered random effect can be chosen")
                save = ChallengeRunStore(url:save.url,mode:route.mode,roll:{.speed})
                XCTAssertEqual(save.run?.rewardRoll,offeredBuff,"Reloading cannot reroll a committed reward")
                if firstDoublesEliteFour {
                    XCTAssertEqual(save.run?.checkpoint?.lineup,["a0","a3","a4","a5"])
                    let reserve = try XCTUnwrap(save.run?.resources.first { $0.id == "a1" })
                    XCTAssertEqual(reserve.hp,123)
                    XCTAssertEqual(reserve.status,"tox")
                    XCTAssertTrue(reserve.moves.contains { $0.pp < $0.maxPP })
                }
                if route.teamRecoveryRounds.contains(round) {
                    XCTAssertThrowsError(try save.apply(.heal("a0")))
                    XCTAssertThrowsError(try save.apply(.pp("a1",0)))
                    try save.apply(.allHeal)
                    XCTAssertEqual(save.run?.resources[0].item,"","Full recovery cannot recreate a consumed item")
                    for resource in try XCTUnwrap(save.run?.resources) {
                        XCTAssertEqual(resource.hp,500);XCTAssertEqual(resource.status,"")
                        XCTAssertNil(resource.sleepStart);XCTAssertNil(resource.sleepRemaining)
                        XCTAssertTrue(resource.moves.allSatisfy{$0.pp==$0.maxPP})
                    }
                } else {
                    XCTAssertThrowsError(try save.apply(.allHeal))
                    try save.apply(.buff(offeredBuff))
                }
                XCTAssertEqual(save.run?.phase,.intermission)
                XCTAssertThrowsError(try save.apply(.buff(offeredBuff)))
                try save.advance()
            }
            try win(save)
            XCTAssertEqual(save.run?.phase,.cleared)
            XCTAssertThrowsError(try save.apply(.allHeal))
        }
    }
    func testEnhancedHealingRevivesAndPPRecoversEverySlotOnlyOnChosenIndividual()throws {
        for pp in [false,true] {
            let save=try make(.speed)
            for _ in 0..<15 {try win(save,damage:false);try save.apply(.buff(.speed));try save.advance()}
            try win(save)
            if pp {
                try save.apply(.pp("a0",0))
                XCTAssertTrue(save.run!.resources[0].moves.allSatisfy{$0.pp==$0.maxPP})
                XCTAssertTrue(save.run!.resources[1].moves.allSatisfy{$0.pp==0})
                XCTAssertEqual(save.run?.resources[0].hp,0)
            }else{
                try save.apply(.heal("a0"));XCTAssertEqual(save.run?.resources[0].hp,500)
                XCTAssertEqual(save.run?.resources[1].hp,123)
            }
        }
    }
    func testStackedBuffsExpireIndependentlyAfterExactlyThreeCompletedBattlesAndResumeSnapshot()throws {
        let save=try make()
        try win(save);try save.apply(.buff(.attack));try save.advance()
        XCTAssertEqual(save.run?.teamBuffs?.map(\.remaining),[3])
        try win(save);try save.apply(.buff(.attack));try save.advance()
        XCTAssertEqual(save.run?.teamBuffs?.map(\.remaining),[2,3])
        XCTAssertEqual(ChallengeTeamBuff.stages(save.run!.teamBuffs!) ,["atk":2])
        try save.beginEncounter(opponent:ChallengeRunTests().team("b"),seed:[1,2,3,4],policyRevision:"test")
        try save.accept(resources:save.run!.resources,decision:nil,winner:nil)
        let resumed=ChallengeRunStore(url:save.url)
        XCTAssertEqual(resumed.run?.teamBuffs?.map(\.remaining),[2,3])
        XCTAssertEqual(resumed.run?.checkpoint?.initialBuffs?.map(\.remaining),[2,3])
        try resumed.accept(resources:resumed.run!.resources,decision:nil,winner:0)
        XCTAssertEqual(resumed.run?.teamBuffs?.map(\.remaining),[1,2])
        XCTAssertThrowsError(try resumed.accept(resources:resumed.run!.resources,decision:nil,winner:0))
        try resumed.apply(.allHeal);try resumed.advance()
        try win(resumed);XCTAssertEqual(resumed.run?.teamBuffs?.map(\.remaining),[1])
        try resumed.apply(.heal("a1"));try resumed.advance()
        XCTAssertEqual(ChallengeTeamBuff.stages(resumed.run?.teamBuffs ?? []),["atk":1])
        try win(resumed);XCTAssertEqual(resumed.run?.teamBuffs,[])
    }
    func testReplacementKeepsTeamWideRewardAndRetiresOutgoingIndividual()throws {
        let save=try make();try win(save,damage:false);try save.apply(.buff(.attack));try save.advance();try win(save)
        let buffs=save.run?.teamBuffs
        let entry=DexEntry(id:"incoming",baseID:143,finalID:143,chainOrder:[143],rarity:.common,caughtAt:Date(),profile:PokemonProfile.generate(seed:7))
        let sample=save.run!.team[0]
        let incoming=BattlePokemon(id:"incoming",speciesID:143,species:"Snorlax",displayName:"Snorlax",level:100,ability:"Thick Fat",nature:"Hardy",gender:"",shiny:false,form:nil,ivs:sample.ivs,stats:sample.stats,moves:["rest","bodyslam"])
        try save.apply(.replace("a0",incoming),eligible:[entry])
        XCTAssertEqual(save.run?.teamBuffs,buffs);XCTAssertEqual(save.run?.team.first?.id,"incoming")
        XCTAssertTrue(save.run!.retiredIDs.contains("a0"));try save.advance()
        try save.beginEncounter(opponent:ChallengeRunTests().team("b"),seed:[1,2,3,4],policyRevision:"test")
        XCTAssertEqual(ChallengeTeamBuff.stages(save.run?.checkpoint?.initialBuffs ?? []),["atk":1])
    }
    func testOnlyFiveIndependentStatsAreOfferedAndEveryNewInstanceLastsThreeBattles()throws {
        XCTAssertEqual(ChallengeBuffKind.allCases,[.attack,.specialAttack,.speed,.defense,.specialDefense])
        for kind in ChallengeBuffKind.allCases {
            let save=try make(kind);try win(save);try save.apply(.buff(kind))
            XCTAssertEqual(save.run?.teamBuffs?.map(\.remaining),[3])
            XCTAssertEqual(ChallengeTeamBuff.stages(save.run?.teamBuffs ?? []),kind.stages)
            XCTAssertEqual(kind.stages.count,1);XCTAssertNil(kind.stages["hp"])
            for language in AppLanguage.allCases{XCTAssertFalse(L(language).challengeBuffReward(kind).isEmpty)}
        }
    }
    func testOldCombinedOfferMigratesButActiveLegacyInstanceKeepsItsRemainingBattles()throws {
        let save=try make();try win(save)
        var json=try XCTUnwrap(JSONSerialization.jsonObject(with:Data(contentsOf:save.url)) as? [String:Any])
        json["rewardRoll"]="power";json["teamBuffs"]=[["id":"legacy-power","kind":"power","remaining":2]]
        try JSONSerialization.data(withJSONObject:json).write(to:save.url)
        let migrated=ChallengeRunStore(url:save.url,roll:{.specialDefense})
        XCTAssertEqual(migrated.run?.rewardRoll,.specialDefense)
        XCTAssertEqual(migrated.run?.teamBuffs?.first?.kind,.power);XCTAssertEqual(migrated.run?.teamBuffs?.first?.remaining,2)
        XCTAssertThrowsError(try migrated.apply(.buff(.power)))
        try migrated.apply(.buff(.specialDefense))
        XCTAssertEqual(migrated.run?.teamBuffs?.map(\.remaining),[2,3])
        XCTAssertEqual(ChallengeTeamBuff.stages(migrated.run?.teamBuffs ?? []),["atk":1,"spa":1,"spd":1])
    }
    func testLegacyRewardMigratesToOnePersistedOffer()throws {
        let save=try make();try win(save)
        var json=try XCTUnwrap(JSONSerialization.jsonObject(with:Data(contentsOf:save.url)) as? [String:Any])
        json.removeValue(forKey:"rewardRoll");json.removeValue(forKey:"teamBuffs")
        try JSONSerialization.data(withJSONObject:json).write(to:save.url)
        let migrated=ChallengeRunStore(url:save.url,roll:{.speed})
        XCTAssertEqual(migrated.run?.rewardRoll,.speed)
        XCTAssertEqual(ChallengeRunStore(url:save.url,roll:{.attack}).run?.rewardRoll,.speed)
        try migrated.apply(.buff(.speed))
        XCTAssertEqual(migrated.run?.teamBuffs?.map(\.remaining),[3])
        XCTAssertEqual(ChallengeTeamBuff.stages(migrated.run?.teamBuffs ?? []),["spe":1])
    }
}
