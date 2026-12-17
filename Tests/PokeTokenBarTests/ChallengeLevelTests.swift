import XCTest
@testable import PokeTokenBar

@MainActor final class ChallengeLevelTests:XCTestCase {
    private func wait(_ session:ChallengeBattleSession,after:String?=nil)async throws->BattleFrame {
        let end=Date().addingTimeInterval(8)
        while Date()<end {
            if let error=session.error{XCTFail(error);throw ChallengeFailure.invalidState}
            if let frame=session.frame,!session.submitted,after==nil || frame.decisionID != after{return frame}
            try await Task.sleep(for:.milliseconds(15))
        }
        throw ChallengeFailure.invalidState
    }
    func testCatalogUsesThreeLevelTiersAndExistingBattleResumesBeforeNextOpponentChanges()async throws {
        let catalog = try ChallengeEncounterCatalog.load()
        let legacy = "challenge-bw-v8-gym-elite-95/add487a973ef3e96fbe88f54aa23c1e98fa0c0556433d0d5422b2cce0ed379f5"
        XCTAssertTrue(catalog.compatiblePreviousVersions?.contains(legacy) == true)
        XCTAssertEqual(catalog.encounters.first{$0.id=="giovanni"}?.team.first{$0.speciesID==232}?.item,"custapberry")
        XCTAssertEqual(catalog.encounters.first{$0.id=="red"}?.team.first{$0.speciesID==9}?.item,"leftovers")
        let doubles = try ChallengeEncounterCatalog.load(mode: .doubles)
        XCTAssertTrue(doubles.compatiblePreviousVersions?.contains(
            "doubles-v2/ee2107da527dc706254c11f0d7dee14a8d9cf76cf2d61d3be6a575c48a9af861"
        ) == true)
        for (modeCatalog, levels) in [
            (catalog, Array(repeating: 90, count: 16) + Array(repeating: 95, count: 8) + [100, 100, 100]),
            (doubles, Array(repeating: 90, count: 8) + Array(repeating: 95, count: 4) + [100, 100]),
        ] {
            XCTAssertEqual(modeCatalog.encounters.map { Set($0.team.map(\.level)) }, levels.map { Set([$0]) })
        }
        let helper=ChallengeRunTests(),save=try helper.store(),own=helper.team(),oldOpponent=helper.team("old")
        try save.start(team:own,catalogVersion:legacy)
        try save.beginEncounter(opponent:oldOpponent,seed:[1,2,3,4],policyRevision:ChallengeEncounterCatalog.policyRevision())
        let checkpoint=try XCTUnwrap(save.run?.checkpoint),id=save.run?.id,resources=save.run?.resources
        let session=try ChallengeBattleSession(save:save,catalog:catalog,testControlsEnabled:true);defer{session.stop()}
        XCTAssertEqual(save.run?.catalogVersion,catalog.version)
        XCTAssertEqual(save.run?.id,id);XCTAssertEqual(save.run?.resources,resources)
        XCTAssertEqual(save.run?.team,own);XCTAssertEqual(save.run?.checkpoint?.opponent,checkpoint.opponent)
        try session.resume();let resumed=try await wait(session)
        XCTAssertEqual(resumed.foe.first?.level,100,"An in-flight old battle retains its original opponent")
        session.completePresentation();try session.winForTesting()
        let won=try await wait(session,after:resumed.decisionID);XCTAssertEqual(won.winner,0)
        session.completePresentation();try session.applyReward(.buff(try XCTUnwrap(save.run?.rewardRoll)))
        try session.startEncounter();let next=try await wait(session,after:won.decisionID)
        XCTAssertEqual(save.run?.encounterIndex,1)
        XCTAssertEqual(save.run?.checkpoint?.opponent,catalog.encounters[1].team)
        XCTAssertEqual(next.foe.first?.level,90)
        XCTAssertEqual(save.run?.team,own,"Player loadouts and stats remain frozen")
        XCTAssertEqual(ChallengeRunStore(url:save.url).run?.catalogVersion,catalog.version)
    }
    func testMewtwoRecoveryTacticSurvivesOpponentCheckpointEncoding()async throws {
        let catalog=try ChallengeEncounterCatalog.load(),helper=ChallengeRunTests(),save=try helper.store()
        let red=try XCTUnwrap(catalog.encounters.first{$0.id=="red"})
        let mewtwo=try XCTUnwrap(red.team.first{$0.speciesID==150})
        XCTAssertEqual(mewtwo.moves,["psystrike","shadowball","recover","flamethrower"])
        XCTAssertEqual(mewtwo.item,"lifeorb");XCTAssertEqual(mewtwo.cpuRecoveryThreshold,0.65)
        try save.start(team:helper.team(),catalogVersion:catalog.version)
        try save.beginEncounter(opponent:red.team,seed:[1,2,3,4],policyRevision:ChallengeEncounterCatalog.policyRevision())
        let restored=ChallengeRunStore(url:save.url)
        XCTAssertEqual(restored.run?.checkpoint?.opponent.first{$0.speciesID==150},mewtwo)
        let session=try ChallengeBattleSession(save:restored,catalog:catalog);defer{session.stop()}
        try session.resume();_ = try await wait(session)
        XCTAssertNil(session.error)
    }
    func testUnknownCatalogAndIncompatibleEncounterCountNeverRewriteTheSave()throws {
        let catalog=try ChallengeEncounterCatalog.load()
        for known in [false,true] {
            let helper=ChallengeRunTests(),save=try helper.store()
            try save.start(team:helper.team(),catalogVersion:known ? XCTUnwrap(catalog.compatiblePreviousVersions?.first):"unreviewed-catalog",encounterCount:known ? 26:27)
            let bytes=try Data(contentsOf:save.url)
            XCTAssertThrowsError(try ChallengeBattleSession(save:save,catalog:catalog))
            XCTAssertEqual(try Data(contentsOf:save.url),bytes)
        }
    }
}
