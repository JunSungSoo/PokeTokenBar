import Foundation
import Observation

@MainActor @Observable final class ChallengeActivity {
    static let shared = ChallengeActivity()
    var mode: BattleMode?
    var isOpen: Bool { mode != nil }
}
enum ChallengeRewardKind:String,CaseIterable {case heal,pp,replace,allHeal,buff,points}
enum ChallengeScreen {case setup,preparation,resume,loading,battle,reward,result,championReward}

@MainActor @Observable final class ChallengeUIModel {
    let store:CompanionStore
    let session:ChallengeBattleSession
    let intro=ChallengeTrainerIntro()
    let itemMemory:BattlePokemonItemStore
    let itemUsage:BattleItemUsageStore
    let provider:any PokemonDetailProviding
    private(set) var selectedIDs:[String]=[]
    private(set) var itemLoadout=BattleItemLoadout()
    private var overrides:[String:String]=[:]
    private(set) var building=false
    private(set) var running=false
    private(set) var sceneSettled=false
    private(set) var resuming=false
    private(set) var preparing=false
    private(set) var preparationOrder:[String]=[]
    private(set) var preparationItems:[String:String]=[:]
    var preparationOpponent:ChallengeEncounterCatalog.Encounter? {
        guard let run else{return nil}
        let index=run.encounterIndex+(run.phase == .intermission ? 1:0)
        return session.catalog.encounters.indices.contains(index) ? session.catalog.encounters[index]:nil
    }
    var preparationEntries:[DexEntry] { (run?.team ?? []).map {p in
        DexEntry(id:p.id,baseID:p.speciesID,finalID:p.speciesID,chainOrder:[p.speciesID],rarity:.common,caughtAt:nil,isShiny:p.shiny,form:p.form)
    }}
    func prepare() {
        guard let run,run.phase == .ready || run.phase == .intermission else{return}
        preparationOrder=run.preparedLineup ?? []
        preparationItems=Dictionary(uniqueKeysWithValues:run.resources.map{($0.id,$0.item)})
        preparing=true;running=false
    }
    func selectPrepared(_ id:String) {
        guard preparing,run?.team.contains(where:{$0.id==id})==true else{return}
        if preparationOrder.contains(id){preparationOrder.removeAll{$0==id}}
        else if preparationOrder.count<preparationLimit{preparationOrder.append(id)}
    }
    var preparationLimit: Int { save.mode == .doubles ? save.mode.battleSize : save.mode.teamSize }
    var canStartPrepared:Bool {
        preparing && preparationOrder.count==preparationLimit && !building && save.canWrite
            && (save.mode == .singles || !preparedDoublesLeadIDs.isEmpty)
    }
    var preparedDoublesLeadIDs: Set<String> {
        let available = Set((run?.resources ?? []).filter { $0.hp > 0 }.map(\.id))
        return Set(preparationOrder.filter { available.contains($0) }.prefix(2))
    }
    func applyPreparedItem(_ item:String,to id:String)->Bool {
        guard preparing,let p=run?.team.first(where:{$0.id==id}),
              item.isEmpty || BattleHeldItems.choices(speciesID:p.speciesID,form:p.form).contains(where:{$0.id==item}),
              item.isEmpty || !preparationItems.contains(where:{$0.key != id && $0.value==item}) else{return false}
        preparationItems[id]=item
        if let entry=preparationEntries.first(where:{$0.id==id}){itemMemory.recordApplied(item,to:entry)}
        itemUsage.recordApplied(item);return true
    }
    @discardableResult func savePreparation()->Bool {
        guard canStartPrepared else{return false}
        do {
            try save.prepareEncounter(order: preparationOrder, items: preparationItems)
            store.recordPokemonUse(preparationOrder)
            return true
        }
        catch{report(error);return false}
    }
    func beginPreparedEncounter() {
        guard canStartPrepared else{return}
        problem=false
        do {
            guard savePreparation() else{return}
            try session.startEncounter()
            preparing=false;running=true;sceneSettled=false;resuming=false
            if let encounter{intro.reset(encounter:encounter.id)}
        } catch{report(error)}
    }
    var championPrizeSpeciesID: Int?
    var championPrizeIsShiny = false
    var effectsBusy=false
    var isOpen=false
    var newSetup=false
    var musicEnabled=true
    var problem=false
    var rewardKind:ChallengeRewardKind = .heal
    var rewardPokemonID=""
    var rewardMove=0
    var incomingID=""
    init(store:CompanionStore,session:ChallengeBattleSession,provider:any PokemonDetailProviding=PokeAPIClient.shared,
         itemMemory:BattlePokemonItemStore = .shared,itemUsage:BattleItemUsageStore = .shared) {
        self.store=store;self.session=session;self.provider=provider;self.itemMemory=itemMemory;self.itemUsage=itemUsage
        session.friendshipStore = store
        synchronizeChampionAward()
    }
    var save:ChallengeRunStore {session.save}
    var run:ChallengeRun? {save.run}
    var candidates:[DexEntry] {BattleTeamBuilder.storedCandidates(store.state.dex)}
    var replacements:[DexEntry] {
        guard let run else{return []}
        return candidates.filter{p in !run.retiredIDs.contains(p.id) && !run.team.contains(where:{$0.id==p.id || $0.speciesID==p.finalID})}
    }
    var encounter:ChallengeEncounterCatalog.Encounter? {run.flatMap{session.catalog.encounters.indices.contains($0.encounterIndex) ? session.catalog.encounters[$0.encounterIndex]:nil}}
    var screen:ChallengeScreen {
        if newSetup || run==nil {return .setup}
        if preparing{return .preparation}
        guard let run else{return .setup}
        if run.phase == .cleared,let reward=run.championReward {
            if !reward.claimed{return .championReward}
            if !running{return .setup}
        }
        if running && session.error==nil {
            if session.frame==nil{return .loading}
            if run.phase == .battling || (!sceneSettled && session.frame?.ended==true){return .battle}
        }
        switch run.phase {
        case .ready,.battling:return .resume
        case .reward,.intermission:return .reward
        case .lost,.cleared:return .result
        }
    }
    func select(_ id:String) {
        guard !building,let p=candidates.first(where:{$0.id==id}) else{return}
        if selectedIDs.contains(id){selectedIDs.removeAll{$0==id}}
        else if selectedIDs.count<6 && !BattleTeamBuilder.hasSelectedSpecies(p,selectedIDs:selectedIDs,entries:candidates){selectedIDs.append(id)}
        restoreItems()
    }
    func applyRosterPreset(_ ids: [String], items: [String: String] = [:]) {
        guard screen == .setup, !building,
              BattleRosterPresets.isValid(ids, mode: save.mode, candidates: candidates) else { return }
        selectedIDs = ids
        overrides = items
        restoreItems()
    }
    func reconcileSelection(){selectedIDs.removeAll{id in !candidates.contains{$0.id==id}};restoreItems()}
    func restoreItems(){itemLoadout.restore(roster:selectedIDs.compactMap{id in candidates.first{$0.id==id}},remembered:itemMemory.items,overrides:overrides)}
    func applyItem(_ item:String,to id:String)->Bool {
        guard !building,let entry=candidates.first(where:{$0.id==id}),itemLoadout.apply(item,to:entry,roster:selectedIDs) else{return false}
        overrides[id]=item;itemMemory.recordApplied(item,to:entry);itemUsage.recordApplied(item);restoreItems();return true
    }
    func start()async {
        guard !building,selectedIDs.count==6,save.canWrite else{return}
        building=true;problem=false;defer{building=false}
        let ids=selectedIDs,items=itemLoadout.items
        do {
            let team=try await BattleTeamBuilder.build(ids:ids,entries:candidates,mode:save.mode,language:store.language,provider:provider,heldItems:items)
            guard isOpen,selectedIDs==ids,itemLoadout.items==items,ids.allSatisfy({id in candidates.contains{$0.id==id}}) else{return}
            try session.prepareRun(team: team)
            store.recordPokemonUse(ids)
            newSetup=false;prepare()
        } catch {report(error)}
    }
    func resume() {
        if run?.phase == .ready{prepare();return}
        problem=false;sceneSettled=false;resuming=true;intro.finish()
        do {
            if run?.phase == .battling {try session.resume()}
            else {sceneSettled=true}
            running=true
        } catch {running=false;report(error)}
    }
    func next() {
        guard run?.phase == .intermission,!building else{return}
        prepare()
    }
    var canTestNextTrainer:Bool {
        session.testControlsEnabled && run?.phase == .battling && !building && !effectsBusy && run.map{$0.encounterIndex+1<$0.encounterCount} == true
    }
    func nextTrainerForTesting() {
        guard canTestNextTrainer else{return}
        problem=false
        do {
            try session.nextTrainerForTesting()
            running=true;sceneSettled=false;resuming=false
            if let encounter{intro.reset(encounter:encounter.id)}
        }catch{report(error)}
    }
    func playbackBusyChanged(_ busy:Bool){
        // A removed battle view can deliver a deferred busy notification after rewards appear.
        effectsBusy = screen == .battle && busy
    }
    func didFinishPresentation(){
        session.completePresentation()
        if session.frame?.ended==true {effectsBusy=false;sceneSettled=true;synchronizeChampionAward()}
    }
    func synchronizeChampionAward(){
        guard let run else{return}
        do {
            if run.phase == .lost {try store.claimChallengeCash(run)}
            if run.phase == .cleared {try store.markChallengeChampions(ids:Set(run.team.map(\.id)))}
        }catch{report(error)}
    }
    func runningDidEnd(){running=false;effectsBusy=false;sceneSettled=true;intro.finish()}
    func close(){synchronizeChampionAward();isOpen=false;preparing=false;running=false;effectsBusy=false;intro.finish();session.stop();sceneSettled=true}
    func newChallenge(){
        guard let run,run.phase == .lost || (run.phase == .cleared && run.championReward?.claimed==true) else{return}
        synchronizeChampionAward()
        guard run.defeatCashTokens==0 || store.state.challengeCashClaims?[run.id]==run.defeatCashTokens else{return}
        newSetup=true;selectedIDs=[];overrides=[:];restoreItems()
    }
    var championPrizeAlreadyGranted: Bool {
        guard let run, let reward = run.championReward else { return false }
        if let legacyRecipient = reward.recipientID { return store.state.challengeShinyClaims?[run.id] == legacyRecipient }
        guard let choice = reward.choice else { return false }
        return store.state.challengeChampionClaims?[run.id] == choice
    }

    var canClaimChampionPrize: Bool {
        guard let run, run.phase == .cleared, run.championReward?.claimed == false, !building else { return false }
        return championPrizeAlreadyGranted || championPrizeSpeciesID.map(ChallengePrizeCatalog.contains) == true
    }
    func offerChampionReward()throws {
        try save.offerChampionReward();session.stop();runningDidEnd();configureChampionReward()
    }
    func configureChampionReward() {
        guard championPrizeSpeciesID == nil, let choice = run?.championReward?.choice else { return }
        championPrizeSpeciesID = choice.speciesID
        championPrizeIsShiny = choice.isShiny
    }

    @discardableResult func claimChampionPrize() -> Bool {
        guard canClaimChampionPrize else { return false }
        building = true
        problem = false
        defer { building = false }
        do {
            if !championPrizeAlreadyGranted {
                guard let speciesID = championPrizeSpeciesID else { throw ChallengeFailure.invalidReward }
                try save.prepareChampionPrize(.init(speciesID: speciesID, isShiny: championPrizeIsShiny))
                guard let run else { throw ChallengeFailure.invalidReward }
                try store.claimChallengeChampionPrize(run)
            }
            try save.finishChampionReward()
            championPrizeSpeciesID = nil
            championPrizeIsShiny = false
            newChallenge()
            return true
        } catch {
            report(error)
            return false
        }
    }
    var rewardOptions:[ChallengeRewardKind] {
        guard let run else{return []}
        return (run.offersTeamRecovery ? [.allHeal,.replace]:[.heal,.pp,.replace])+(run.rewardRoll==nil ? []:[.buff])+[.points]
    }
    var buffSummary:String? {
        guard ![ChallengeScreen.setup,.result,.championReward].contains(screen) else{return nil}
        let buffs=screen == .battle ? (run?.checkpoint?.initialBuffs ?? run?.teamBuffs ?? []):(run?.teamBuffs ?? [])
        guard !buffs.isEmpty else{return nil}
        return buffs.map{store.l.challengeBuffRemaining($0.kind,$0.remaining)}.joined(separator:" · ")
    }
    func shopPrice(_ item:ChallengeShopItem)->Double {run?.shopPrice(item) ?? Double(item.price)}
    var shopBalance:Double {run?.pointBalance ?? 0}
    func canPurchase(_ item:ChallengeShopItem,targetID:String,moveIndex:Int?=nil)->Bool {
        !building && screen == .reward && !session.presentation.pending && run?.canPurchase(item,targetID:targetID,moveIndex:moveIndex)==true
    }
    @discardableResult func purchase(_ item:ChallengeShopItem,targetID:String,moveIndex:Int?=nil)->Bool {
        guard canPurchase(item,targetID:targetID,moveIndex:moveIndex) else{return false}
        building=true;problem=false;defer{building=false}
        do {
            let previous = run?.resources ?? []
            try session.purchase(item, targetID: targetID, moveIndex: moveIndex)
            recordChangedPokemon(since: previous)
            return true
        } catch { report(error); return false }
    }
    private func recordChangedPokemon(since previous: [ChallengePokemonState]) {
        guard let run else { return }
        let changed = run.resources.filter { !previous.contains($0) }
        if !changed.isEmpty { store.recordPokemonUse(changed.map(\.id)) }
    }

    func selectReward(_ kind:ChallengeRewardKind){rewardKind=kind;rewardMove=0;configureRewardSelection()}
    func configureRewardSelection() {
        guard let run else{return}
        if !rewardOptions.contains(rewardKind){rewardKind=rewardOptions.first ?? .heal}
        if !run.team.contains(where:{$0.id==rewardPokemonID}){rewardPokemonID=run.team[0].id}
        if rewardKind == .heal,let first=run.resources.first(where:run.needsFullRecovery(for:)) {rewardPokemonID=first.id}
        if rewardKind == .pp,let first=run.resources.first(where:{$0.moves.contains{$0.pp<$0.maxPP}}) {rewardPokemonID=first.id;rewardMove=first.moves.firstIndex(where:{$0.pp<$0.maxPP}) ?? 0}
        if !replacements.contains(where:{$0.id==incomingID}){incomingID=replacements.first?.id ?? ""}
    }
    var canApplyReward:Bool {
        guard let run,run.phase == .reward,!building,rewardOptions.contains(rewardKind) else{return false}
        if rewardKind == .points { return true }
        guard let r=run.resources.first(where:{$0.id==rewardPokemonID}) else{return false}
        switch rewardKind {
        case .heal:return run.needsFullRecovery(for:r)
        case .pp:return (run.enhancedReward ? r.moves.contains{$0.pp<$0.maxPP}:(r.moves.indices.contains(rewardMove) && r.moves[rewardMove].pp<r.moves[rewardMove].maxPP))
        case .replace:return replacements.contains{$0.id==incomingID}
        case .allHeal:return run.needsFullRecovery
        case .buff:return run.rewardRoll != nil
        case .points:return true
        }
    }
    func applyReward()async {
        guard canApplyReward else{return};problem=false;building=true;defer{building=false}
        do {
            let outgoing=rewardPokemonID
            let previous = run?.resources ?? []
            switch rewardKind {
            case .points:try session.applyReward(.points)
            case .heal:try session.applyReward(.heal(outgoing))
            case .pp:try session.applyReward(.pp(outgoing,rewardMove))
            case .allHeal:try session.applyReward(.allHeal)
            case .buff:
                guard let kind=run?.rewardRoll else{throw ChallengeFailure.invalidReward}
                try session.applyReward(.buff(kind))
            case .replace:
                let id=incomingID,runID=run?.id,index=run?.encounterIndex
                let p=try await BattleTeamBuilder.buildIndividual(id:id,entries:replacements,language:store.language,provider:provider)
                guard isOpen,run?.id==runID,run?.encounterIndex==index,run?.phase == .reward,replacements.contains(where:{$0.id==id}) else{return}
                try session.applyReward(.replace(outgoing,p),eligible:candidates)
            }
            recordChangedPokemon(since: previous)
        } catch {report(error)}
    }
    func report(_ error:Error){problem=true;AppLog.write("challenge operation failed: \(error)")}
}

@MainActor @Observable final class ChallengeBattleAdapter:BattleSessionPresentation {
    let model:ChallengeUIModel
    let identity:BattleIdentity
    init(model:ChallengeUIModel,identity:BattleIdentity){self.model=model;self.identity=identity}
    var opponent:BattleIdentity? {model.encounter.map{BattleIdentity(nickname:ChallengeTrainerCatalog.name($0.id,language:model.store.language),code:$0.id,nonce:$0.id)}}
    var presentation:BattleScenePlayback {model.session.presentation}
    var frame:BattleFrame? {model.session.frame}
    var phase:BattleCoordinator.Phase {frame==nil ? .preparing:frame?.ended==true ? .ended:.playing}
    var mode:BattleMode {model.save.mode}
    var arena:BattleArena {BattleArena.forChallenge(encounterID:model.encounter?.id,roster:opponentRoster)}
    var registeredTeam:[BattlePokemon] {model.run?.team ?? []}
    var opponentRoster:[BattleRosterMember] {
        let team=model.run?.checkpoint?.opponent ?? model.encounter?.team ?? []
        return team.map(BattleRosterMember.init)
    }
    var decisionDeadline:Date? {nil}
    var submitted:Bool {model.session.submitted || model.intro.active}
    var outcome:String? {guard frame?.ended==true else{return nil};return frame?.winner==0 ? "win":"loss"}
    var error:String? {model.session.error==nil && !model.problem ? nil:model.store.l.challengeProblem}
    var isHost:Bool {true}
    var isChallenge:Bool {true}
    func choose(_ decision:BattleDecision){do{try model.session.choose(decision)}catch{model.report(error)}}
    func completePresentation(){model.didFinishPresentation()}
    func connectManual(_ code:String){} // Only rendered for peer .reconnecting, which this adapter never enters.
}
