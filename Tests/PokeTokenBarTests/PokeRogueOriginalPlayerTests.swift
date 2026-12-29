import AppKit
import SwiftUI
import XCTest
@testable import PokeTokenBar

@MainActor final class PokeRogueOriginalPlayerTests:XCTestCase {
    private func actors(doubles:Bool=false)->[PokeRogueActor] {
        (0..<(doubles ? 4:2)).map { i in
            let own=i%2==0,slot=i/2
            return PokeRogueActor(pokemon:BattleCombatant(id:"p\(i)",speciesID:25,name:"Pikachu",level:50,shiny:false,active:true,form:nil,fainted:false,hp:100,maxHP:100,status:"",stats:nil),position:BattleEffectPosition(own:own,slot:slot),rect:CGRect(x:own ? 50+slot*100:450+slot*100,y:own ? 170:40,width:140,height:144))
        }
    }
    private func event(_ move:String,reverse:Bool=false,doubles:Bool=false,hit:Bool=true,phase:String?=nil)->BattleVisualEvent {
        BattleVisualEvent(id:1,move:move,type:"electric",category:"special",source:BattleEffectPosition(own:!reverse,slot:0),targets:(0..<(doubles ? 2:1)).map{BattleEffectTarget(position:BattleEffectPosition(own:reverse,slot:$0),hit:hit)},moveID:move,phase:phase)
    }
    private func wait(_ condition:()->Bool,seconds:Double=20) async throws {
        let end=Date().addingTimeInterval(seconds)
        while !condition(),Date()<end{try await Task.sleep(for:.milliseconds(25))}
        XCTAssertTrue(condition(),"Original production renderer timed out")
    }

    func testBothEffectLayersFollowTheSameAcceleratedSpriteFrameClock() async throws {
        let (store, directory) = try PokeRogueFaithfulTests().gifStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let player = PokeRogueBattlePlayer(spriteStore: store)
        let size = CGSize(width: 660, height: 310)
        let host = NSHostingController(rootView: Color.clear.frame(width: size.width, height: size.height)
            .modifier(PokeRogueBattlefieldLayers(player: player)))
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -10000, y: -10000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentViewController = host
        window.orderFront(nil)
        defer { player.stop(); window.orderOut(nil); window.contentViewController = nil }
        await player.start()
        try await wait { player.ready || player.error != nil }
        XCTAssertNil(player.error)
        let sprite = try await PokeRogueFaithfulPlayer.spritePayload(back: true, store: store)
        for background in [false, true] {
            let result = try await player.evaluate("""
                const actors = [
                    { key: 'own-0', own: true, slot: 0, texture: 'sprite-clock', sprite, x: 120, y: 280 },
                    { key: 'foe-0', own: false, slot: 0, texture: 'sprite-clock', sprite, x: 540, y: 140 }
                ];
                await window.ptbPrepare({ move: 'tackle', actors, source: 'own-0', targets: [{key:'foe-0'}],
                    hit: true, width: 660, height: 310, scale: 1.5, effectsVolume: 0, presentationSpeed: 1.5 });
                let visibleCopies = 0;
                const mismatches = [];
                const frames = [0, 50, 70, 110, 140, 210].map((time, index) => {
                    window.ptbAdvance(index ? 50 : 0, time);
                    const state = window.ptbInspect();
                    for (const sprite of state.sprites.filter(sprite => sprite.actor && sprite.visible)) {
                        const actor = state.actors.find(actor => actor.key === sprite.actor);
                        visibleCopies++;
                        if (sprite.frame !== 'gif-' + actor.gif) mismatches.push(time);
                    }
                    return state.actors.map(actor => actor.gif);
                });
                window.ptbFinish();
                return { frames, visibleCopies, mismatches };
                """, arguments: ["sprite": sprite], background: background)
            XCTAssertEqual(result["frames"] as? [[Int]], [[0,0],[0,0],[1,1],[1,1],[0,0],[1,1]])
            XCTAssertGreaterThan(result["visibleCopies"] as? Int ?? 0, 0)
            XCTAssertEqual(result["mismatches"] as? [Int], [])
        }
    }

    func testBlockedAttackKeepsTargetVisibleAndShieldPlaysOriginalSound() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore()
        defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let host=NSHostingController(rootView:Color.clear.frame(width:660,height:310).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:660,height:310),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        await player.start();try await wait({player.ready || player.error != nil});XCTAssertNil(player.error)
        let sprite=try await PokeRogueFaithfulPlayer.spritePayload(back:true,store:store)
        for background in [false,true] {
            let result=try await player.evaluate("""
                const actors=[{key:'own-0',own:true,slot:0,texture:'guard-fixture',sprite,x:120,y:280},{key:'foe-0',own:false,slot:0,texture:'guard-fixture',sprite,x:540,y:140},{key:'foe-1',own:false,slot:1,texture:'guard-fixture',sprite,x:430,y:140}];
                const failures=[],sounds={};
                for(const move of ['thunderbolt','psychic','surf']){
                    await window.ptbPrepare({move,actors,source:'own-0',targets:move==='surf'?[{key:'foe-0'},{key:'foe-1'}]:[{key:'foe-0'}],hit:false,width:660,height:310,scale:1.5,effectsVolume:0});
                    for(let step=0;step<160;step++){
                        const reply=window.ptbAdvance(25),state=window.ptbInspect();
                        if(state.actors.some(a=>a.key.startsWith('foe-')&&!a.spriteVisible)&&failures.length<3)failures.push(move+':'+step+':'+JSON.stringify(state.actors.map(a=>({key:a.key,visible:a.spriteVisible}))));
                        if(reply.done)break;
                    }
                    window.ptbFinish();
                }
                for(const move of ['protect','detect']){
                    await window.ptbPrepare({move,actors,source:'foe-0',targets:[{key:'foe-0'}],hit:true,width:660,height:310,scale:1.5,effectsVolume:0});
                    for(let step=0;step<100;step++){if(window.ptbAdvance(25).done)break;}
                    sounds[move]=window.ptbInspect().soundEvents.map(s=>s.key);
                    window.ptbFinish();
                }
                return {failures,sounds};
                """,arguments:["sprite":sprite],background:background)
            XCTAssertEqual(result["failures"] as? [String],[])
            let sounds=try XCTUnwrap(result["sounds"] as? [String:[String]])
            for move in ["protect","detect"] {
                if background {XCTAssertEqual(sounds[move],[])}
                else {
                    let authored=PokeRogueOriginalCatalog.shared.manifest.entries[move]!.sounds.map{"battle_anims/"+$0}
                    XCTAssertTrue(sounds[move]?.contains(where:authored.contains)==true,"\(move): \(sounds)")
                }
            }
        }
    }

    func testOriginalBallThrowRecallParticlesSoundAndCompletionInNativePlayer() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore()
        defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let host=NSHostingController(rootView:Color.clear.frame(width:660,height:310).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:660,height:310),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        await player.start();try await wait({player.ready || player.error != nil})
        XCTAssertNil(player.error)
        let sprite=try await PokeRogueFaithfulPlayer.spritePayload(back:true,store:store)
        for recall in [false,true] {
            for background in [true,false] {
                let states=try await player.evaluate("""
                const payload={transition:true,source:'own-0',targets:[],actors:[{key:'own-0',own:true,slot:0,texture:'entry-fixture',sprite,x:120,y:280},{key:'foe-0',own:false,slot:0,texture:'entry-fixture',sprite,x:540,y:140}],width:660,height:310,scale:1.5,effectsVolume:.4};
                if(recall)payload.previous={...payload.actors[0],key:'entry-outgoing'};
                await Promise.race([window.ptbPrepare(payload),new Promise((_,reject)=>setTimeout(()=>reject(Error(JSON.stringify({stage:window.ptbEntryStage,diagnostic:window.ptbInspect()}))),3000))]);
                const start=window.ptbInspect();
                window.ptbAdvance(125);const first=window.ptbInspect();
                if(recall)window.ptbAdvance(1000);
                window.ptbAdvance(395);const opened=window.ptbInspect();
                window.ptbAdvance(100);const particles=window.ptbInspect();
                window.ptbAdvance(899);const waiting=window.ptbInspect();
                window.ptbAdvance(1);const completed=window.ptbInspect();
                window.ptbFinish();return {start,first,opened,particles,waiting,completed,cleared:window.ptbInspect()};
                """,arguments:["sprite":sprite,"recall":recall],background:background)
                func entry(_ key:String) throws -> [String:Any] { try XCTUnwrap((states[key] as? [String:Any])?["entry"] as? [String:Any]) }
                XCTAssertEqual(try entry("start")["incomingVisible"] as? Bool,false)
                XCTAssertEqual(try entry("first")["phase"] as? String,recall ? "recall":"throw")
                XCTAssertEqual(try entry("opened")["incomingVisible"] as? Bool,true)
                XCTAssertGreaterThan(try entry("particles")["particles"] as? Int ?? 0,0)
                let opened=try XCTUnwrap(states["opened"] as? [String:Any])
                XCTAssertEqual(opened["audioState"] as? String,"running","Ball release must use a resumed audio context")
                if background { XCTAssertEqual(opened["playingSounds"] as? Int,0) }
                else { XCTAssertGreaterThan(opened["playingSounds"] as? Int ?? 0,0,"The original pb_rel must actually play when the ball opens") }
                XCTAssertEqual((states["waiting"] as? [String:Any])?["done"] as? Bool,false,"The next action must wait for original settle time")
                XCTAssertEqual((states["completed"] as? [String:Any])?["done"] as? Bool,true)
                let sounds=(states["completed"] as? [String:Any])?["soundEvents"] as? [[String:Any]] ?? []
                XCTAssertEqual(sounds.count,background ? 0:(recall ? 2:1))
                XCTAssertTrue(sounds.allSatisfy{abs(($0["volume"] as? Double ?? -1)-0.4)<0.0001})
                XCTAssertNil((states["cleared"] as? [String:Any])?["entry"] as? [String:Any])
            }
        }
    }

    func testOriginalShinySparkleFramesSoundAndPairCompletion() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore()
        defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let host=NSHostingController(rootView:Color.clear.frame(width:680,height:350).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:680,height:350),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        await player.start();try await wait({player.ready || player.error != nil});XCTAssertNil(player.error)
        let sprite=try await PokeRogueFaithfulPlayer.spritePayload(back:true,store:store)
        for flags in [[true,false],[false,true],[true,true],[false,false]] {
            for background in [false,true] {
                let result=try await player.evaluate("""
                const actors=flags.map((shiny,i)=>({key:'own-'+i,own:true,slot:i,shiny,texture:'shiny-fixture',sprite,x:120+i*260,y:290}));
                await window.ptbPrepare({transition:true,source:'own-0',entrySources:['own-0','own-1'],actors,targets:[],width:680,height:350,scale:1.1,effectsVolume:.37});
                window.ptbAdvance(1519);const before=window.ptbInspect();
                window.ptbAdvance(1);const start=window.ptbInspect();
                window.ptbAdvance(500);const middle=window.ptbInspect();
                window.ptbAdvance(593);const last=window.ptbInspect();
                window.ptbAdvance(1);const end=window.ptbInspect();
                window.ptbFinish();return {before,start,middle,last,end,cleared:window.ptbInspect()};
                """,arguments:["flags":flags,"sprite":sprite],background:background)
                func state(_ key:String)throws->[String:Any]{try XCTUnwrap(result[key] as? [String:Any])}
                let shiny=flags.contains(true)
                XCTAssertEqual(try state("before")["done"] as? Bool,false)
                XCTAssertEqual(try state("start")["done"] as? Bool,!shiny)
                XCTAssertEqual(try state("last")["done"] as? Bool,!shiny,"Next action must wait for the final shiny frame")
                XCTAssertEqual(try state("end")["done"] as? Bool,true)
                let tracks=try XCTUnwrap(try state("middle")["entries"] as? [[String:Any]])
                for i in flags.indices {
                    let sparkle=try XCTUnwrap(tracks[i]["sparkle"] as? [String:Any])
                    XCTAssertEqual(sparkle["visible"] as? Bool,flags[i])
                    if flags[i] {XCTAssertEqual(sparkle["frame"] as? String,"16.png")}
                }
                let sounds=try XCTUnwrap(try state("end")["soundEvents"] as? [[String:Any]])
                let sparkles=sounds.filter{$0["key"] as? String=="entry-sparkle"}
                XCTAssertEqual(sparkles.count,!background && shiny ? 1:0,"Either double slot may own shiny audio, without doubling volume")
                XCTAssertTrue(sparkles.allSatisfy{abs(($0["volume"] as? Double ?? -1)-0.37)<0.00001})
                if !background && shiny {XCTAssertGreaterThan(try state("start")["playingSounds"] as? Int ?? 0,0)}
                XCTAssertEqual((try state("cleared")["entries"] as? [Any])?.count,0)
            }
        }
    }

    func testCancellingOrClosingEntryNeverCommitsItsPendingScene() async throws {
        for close in [false,true] {
            let (store,directory)=try PokeRogueFaithfulTests().gifStore()
            defer{try? FileManager.default.removeItem(at:directory)}
            let player=PokeRogueBattlePlayer(spriteStore:store)
            let host=NSHostingController(rootView:Color.clear.frame(width:660,height:310).modifier(PokeRogueBattlefieldLayers(player:player)))
            let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:660,height:310),styleMask:[.borderless],backing:.buffered,defer:false)
            window.contentViewController=host;window.orderFront(nil)
            defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
            var committed=false
            let task=Task{await player.play(event("",phase:"entry"),actors:actors(),size:CGSize(width:660,height:310),beforeFinish:{committed=true})}
            try await wait({player.isPlaying || player.error != nil})
            if close { player.stop() } else { task.cancel() }
            let completed=await task.value
            XCTAssertFalse(completed)
            XCTAssertFalse(committed,"A closed or cancelled entry cannot apply its old scene after a later battle starts")
            XCTAssertFalse(player.isPlaying)
            XCTAssertTrue(player.entryHiddenPositions.isEmpty)
        }
    }

    func testRealTimeAttacksKeepAudibleSoundAfterEntryAndHPPlayback() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore()
        defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let host=NSHostingController(rootView:Color.clear.frame(width:660,height:310).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:660,height:310),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        player.setEffectsVolume(0.35)
        let appeared=await player.play(event("",phase:"entry"),actors:actors(),size:CGSize(width:660,height:310))
        XCTAssertTrue(appeared)
        for move in ["psychic","surf","tackle"] {
            var finished=false,played=false,heard=false
            let task=Task{played=await player.play(event(move),actors:actors(),size:CGSize(width:660,height:310));finished=true}
            let deadline=Date().addingTimeInterval(15)
            while !finished,Date()<deadline {
                if player.isPlaying {
                    let state=try await player.inspect()
                    if let sounds=state["soundEvents"] as? [[String:Any]],!sounds.isEmpty {
                        XCTAssertTrue(sounds.allSatisfy{($0["volume"] as? Double ?? 0)>0})
                        heard = heard || (state["playingSounds"] as? Int ?? 0)>0
                        XCTAssertEqual(state["audioState"] as? String,"running")
                    }
                }
                try await Task.sleep(for:.milliseconds(25))
            }
            if !finished{task.cancel()};await task.value
            XCTAssertTrue(played,player.error ?? move);XCTAssertTrue(heard,move+" must actually play during the normal native timeline")
            try await Task.sleep(for:.milliseconds(800))
        }
    }
    func testReducedMotionPlaysCompleteMoveSoundTimelineWithStaticActors() async throws {
        let (store, directory) = try PokeRogueFaithfulTests().gifStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        for back in [false, true] {
            let animatedName = SpriteStore.cacheKey(speciesID: 25, animated: true, shiny: false, back: back) + ".gif"
            let staticName = SpriteStore.cacheKey(speciesID: 25, animated: false, shiny: false, back: back) + ".png"
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: Data(contentsOf: directory.appendingPathComponent(animatedName))))
            let image = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            try image.write(to: directory.appendingPathComponent(staticName))
        }
        let player = PokeRogueBattlePlayer(spriteStore: store)
        let size = CGSize(width: 660, height: 310)
        let host = NSHostingController(rootView: Color.clear.frame(width: size.width, height: size.height)
            .modifier(PokeRogueBattlefieldLayers(player: player)))
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -10000, y: -10000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentViewController = host
        window.orderFront(nil)
        defer { player.stop(); window.orderOut(nil); window.contentViewController = nil }
        player.setEffectsVolume(0.02)
        await player.start()
        try await wait { player.ready || player.error != nil }
        XCTAssertNil(player.error)
        _ = try await player.evaluate("""
            const advance = window.ptbAdvance;
            window.ptbAdvance = (delta, spriteTime) => {
                const result = advance(delta, spriteTime), state = window.ptbInspect();
                const trace = window.moveTrace;
                for (const sound of state.soundEvents.slice(trace.sounds.length)) {
                    trace.sounds.push({ clock: sound.clock, pitch: sound.pitch, detectedAt: performance.now() });
                }
                trace.animated ||= state.graphics > 0 || state.backdrops.length > 0 ||
                    state.actors.some(actor => !actor.spriteVisible);
                trace.playedAudio ||= state.audioState === "running" && state.playingSounds > 0;
                trace.effectsRate = state.effectsRate;
                return result;
            };
            return {};
            """)
        let samples: [(move: String, reverse: Bool, spread: Bool, expectedClocks: [Double])] = [
            ("thunderbolt", false, false, [100, 750]),
            ("suckerpunch", false, false, [50, 850]),
            ("earthquake", false, true, [500, 500, 900, 1300]),
            ("bonemerang", true, false, [50, 400])
        ]
        for sample in samples {
            _ = try await player.evaluate("window.moveTrace = { sounds: [], animated: false, playedAudio: false }; return {};")
            let completed = await player.play(event(sample.move, reverse: sample.reverse, doubles: sample.spread),
                                              actors: actors(doubles: sample.spread),
                                              size: size, reducedMotion: true)
            XCTAssertTrue(completed, player.error ?? sample.move)
            let trace = try await player.evaluate("return { ...window.moveTrace, finishedAt: performance.now() };")
            let sounds = try XCTUnwrap(trace["sounds"] as? [[String: Double]])
            XCTAssertEqual(sounds.compactMap { $0["clock"] }, sample.expectedClocks, sample.move)
            XCTAssertEqual(trace["animated"] as? Bool, false, sample.move)
            XCTAssertEqual(trace["playedAudio"] as? Bool, true, sample.move)
            XCTAssertEqual(trace["effectsRate"] as? Double, 1.5, sample.move)
            if sample.move == "bonemerang" {
                let pitch = try XCTUnwrap(sounds.last?["pitch"])
                XCTAssertEqual(pitch, 0.7, accuracy: 0.0001)
            }
            for (earlier, later) in zip(sounds, sounds.dropFirst()) where earlier["clock"] != later["clock"] {
                let firstTime = try XCTUnwrap(earlier["detectedAt"])
                let nextTime = try XCTUnwrap(later["detectedAt"])
                XCTAssertGreaterThan(nextTime - firstTime, 35, "Sounds at different frames must not be played together")
            }
            if sample.move == "thunderbolt", let lastTime = sounds.last?["detectedAt"] {
                let finishedAt = try XCTUnwrap(trace["finishedAt"] as? Double)
                XCTAssertGreaterThanOrEqual(finishedAt - lastTime, 1120, "Allow the accelerated Thunderbolt clip to finish")
                XCTAssertLessThan(finishedAt - lastTime, 1620, "The last clip must not hold the battle at the old pace")
            }
        }
    }

    func testOriginalSoundEventsPlayOnceForSpreadTargetsWithLiveIndependentVolume() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore()
        defer { try? FileManager.default.removeItem(at:directory) }
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let host=NSHostingController(rootView:Color.clear.frame(width:800,height:320).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:800,height:320),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer { player.stop();window.orderOut(nil);window.contentViewController=nil }
        await player.start();try await wait({player.ready || player.error != nil});XCTAssertNil(player.error)
        let sprite=try await PokeRogueFaithfulPlayer.spritePayload(back:true,store:store)
        let prepare="""
        const manifest=await fetch('manifest.json').then(r=>r.json());
        const definition=await fetch(manifest.entries.surf.file).then(r=>r.json());
        const config=Array.isArray(definition)?definition[0]:definition;
        const expected=Object.values(config.frameTimedEvents).flat().filter(e=>e.eventType==='AnimTimedSoundEvent'&&e.resourceName).length;
        await window.ptbPrepare({move:'surf',actors:[true,false,true,false].map((own,i)=>({key:(own?'own-':'foe-')+Math.floor(i/2),own,slot:Math.floor(i/2),texture:'sound-test',sprite,x:own?120:520,y:own?298:168})),source:'own-0',targets:[{key:'foe-0'},{key:'foe-1'}],hit:true,width:800,height:320,scale:2});
        window.ptbAdvance(120000);
        return {...window.ptbInspect(),expected};
        """
        for volume in [0.6,0,0.2] {
            player.setEffectsVolume(volume)
            let background=try await player.evaluate(prepare,arguments:["sprite":sprite],background:true)
            let foreground=try await player.evaluate(prepare,arguments:["sprite":sprite])
            XCTAssertEqual(background["effectsVolume"] as? Double,0)
            XCTAssertEqual((background["soundEvents"] as? [[String:Any]])?.count,0)
            let sounds=try XCTUnwrap(foreground["soundEvents"] as? [[String:Any]])
            let expected=try XCTUnwrap(foreground["expected"] as? Int)
            XCTAssertGreaterThan(expected,0)
            XCTAssertEqual(sounds.count,expected,"A spread move must not replay its shared sound for each target")
            XCTAssertEqual(try XCTUnwrap(foreground["effectsVolume"] as? Double),volume,accuracy:0.000001)
            XCTAssertEqual(foreground["audioState"] as? String,"running")
            XCTAssertGreaterThan(foreground["playingSounds"] as? Int ?? 0,0,"The real sound manager must play decoded sounds, not just record metadata")
            XCTAssertTrue(sounds.allSatisfy{($0["volume"] as? Double ?? -1)>=0 && ($0["volume"] as? Double ?? 2)<=volume+0.000001})
            if volume==0 { XCTAssertTrue(sounds.allSatisfy{($0["volume"] as? Double)==0}) }
            player.setEffectsVolume(0)
            var muted=try await player.inspect()
            let deadline=Date().addingTimeInterval(1)
            while (muted["effectsVolume"] as? Double) != 0 && Date()<deadline {
                try await Task.sleep(for:.milliseconds(10));muted=try await player.inspect()
            }
            XCTAssertEqual(muted["effectsVolume"] as? Double,0,"The running sound manager must update without waiting for the next move")
            for background in [false,true] {
                let stopped=try await player.evaluate("window.ptbFinish();return window.ptbInspect();",background:background)
                XCTAssertEqual(stopped["playingSounds"] as? Int,0)
                XCTAssertEqual(stopped["soundInstances"] as? Int,0,"Completed/cancelled moves must release all sound instances")
            }
        }
    }
    func testGlobalWeatherAndFieldCoverBothSidesOfTheNativeArena() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore()
        defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let host=NSHostingController(rootView:Color.clear.frame(width:780,height:320).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:780,height:320),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        for move in ["commonrain","commonhail","commonsunny","commonsandstorm","trickroom","magicroom","wonderroom","gravity","mudsport","watersport"] {
            let task=Task{await player.play(event(move,phase:"field"),actors:actors(doubles:true),size:CGSize(width:780,height:320))}
            try await wait({player.isPlaying || player.error != nil})
            var left=false,right=false,tracks=0,covered=false,foeVisible=false
            let needsBackdrop=["commonsunny","commonsandstorm","trickroom","magicroom","wonderroom","gravity"].contains(move)
            while player.isPlaying {
                let state=try await player.inspect()
                tracks=max(tracks,state["tracks"] as? Int ?? 0)
                if needsBackdrop && !covered {
                    let pixels=try await player.evaluate("""
                    const image=new Image();image.src=document.querySelector('canvas').toDataURL();await image.decode();
                    const c=document.createElement('canvas');c.width=image.width;c.height=image.height;
                    const ctx=c.getContext('2d');ctx.drawImage(image,0,0);const d=ctx.getImageData(0,0,c.width,c.height).data;
                    let left=0,right=0;for(let y=0;y<c.height;y++)for(let x=0;x<c.width;x++)if(d[(y*c.width+x)*4+3]>0){if(x<c.width/4)left++;if(x>c.width*3/4)right++;}
                    return {left,right};
                    """,background:true)
                    covered=(pixels["left"] as? Int ?? 0)>100 && (pixels["right"] as? Int ?? 0)>100
                }
                for sprite in state["sprites"] as? [[String:Any]] ?? [] where sprite["visible"] as? Bool == true {
                    if (sprite["texture"] as? String)?.hasPrefix("25") == true,
                       (sprite["screenX"] as? Double ?? 0)>400 { foeVisible=true }
                    guard let texture=sprite["texture"] as? String,texture.hasPrefix("PRAS-") || texture == "weather" else{continue}
                    let x=sprite["screenX"] as? Double ?? -1
                    left = left || (x>0 && x<195)
                    right = right || (x>624 && x<780)
                }
                try await Task.sleep(for:.milliseconds(20))
            }
            let success=await task.value
            XCTAssertTrue(success,move)
            XCTAssertNil(player.error)
            if needsBackdrop { XCTAssertTrue(covered,move+" background must cover both sides") }
            if ["commonrain","commonhail"].contains(move) {
                XCTAssertTrue(left,move+" must reach the player side")
                XCTAssertTrue(right,move+" must reach the far opponent side, not just the original 320px canvas")
            } else if ["gravity","mudsport","watersport"].contains(move) {
                XCTAssertEqual(tracks,4,move+" must animate every active battler on both sides")
                XCTAssertTrue(foeVisible,move+" must retain the opponent Pokémon during its own field track")
            }
        }
    }

    func testPilotCommonRainAndTrickRoomRunInTheActualOriginalPlayer() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore()
        defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let host=NSHostingController(rootView:Color.clear.frame(width:800,height:320).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:800,height:320),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        for name in ["commonrain","trickroom"] {
            let played=await player.play(event(name,phase:"field"),actors:actors(),size:CGSize(width:800,height:320))
            XCTAssertTrue(played,name)
            XCTAssertNil(player.error,name)
            XCTAssertFalse(player.isPlaying)
        }
    }
    func testProductionLayersPlaceNativeHUDOverBackgroundAndParticlesOverActors() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore();defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store),hud=NSView()
        hud.wantsLayer=true;hud.layer?.backgroundColor=NSColor.blue.cgColor
        let host=NSHostingController(rootView:BattleLayerHUDProbe(view:hud).frame(width:800,height:320).modifier(PokeRogueBattlefieldLayers(player:player)))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:800,height:320),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        await player.start();try await wait({player.ready || player.error != nil});XCTAssertNil(player.error)
        host.view.layoutSubtreeIfNeeded()
        func path(_ view:NSView)->[NSView]{var result=[view];var current=view.superview;while let next=current{result.append(next);current=next.superview};return result.reversed()}
        func isAbove(_ top:NSView,_ bottom:NSView)->Bool{
            let a=path(top),b=path(bottom)
            for i in 1..<min(a.count,b.count) where a[i] !== b[i] {
                guard a[i-1] === b[i-1],let ai=a[i-1].subviews.firstIndex(of:a[i]),let bi=b[i-1].subviews.firstIndex(of:b[i]) else{return false}
                return ai>bi
            };return false
        }
        XCTAssertTrue(isAbove(hud,player.backgroundWebView),"Timed backgrounds must remain below native HP cards")
        XCTAssertTrue(isAbove(player.webView,hud),"The actual production foreground WebView must cover native HP cards")
        let sprite=try await PokeRogueFaithfulPlayer.spritePayload(back:true,store:store)
        let script="""
        return await window.ptbPrepare({move,actors:[{key:'own-0',own:true,slot:0,texture:'layer-test',sprite,x:120,y:298},{key:'foe-0',own:false,slot:0,texture:'layer-test',sprite,x:520,y:168}],source:move==='lick'?'foe-0':'own-0',targets:[{key:move==='lick'?'own-0':'foe-0'}],hit:true,width:800,height:320,scale:2});
        """
        let sample="""
        const image=new Image();image.src=document.querySelector('canvas').toDataURL();await image.decode();
        const canvas=document.createElement('canvas');canvas.width=image.width;canvas.height=image.height;
        const ctx=canvas.getContext('2d');ctx.drawImage(image,0,0);const data=ctx.getImageData(0,0,canvas.width,canvas.height).data;
        let opaque=0;for(let i=3;i<data.length;i+=4)if(data[i]>0)opaque++;
        return {opaque,total:canvas.width*canvas.height};
        """
        for move in ["quickattack","thunderbolt","surf","muddywater","sludgewave","aeroblast","lick"] {
            for background in [true,false]{_ = try await player.evaluate(script,arguments:["sprite":sprite,"move":move],background:background)}
            var sawParticle=false,sawBackdrop=false,sawTimedForeground=false
            for _ in 0..<(move=="aeroblast" ? 84:18) {
                for background in [true,false]{_ = try await player.evaluate("return window.ptbAdvance(50)",background:background)}
                let state=try await player.inspect(),ranks=["background":0,"actor":1,"effect":2]
                let layers=try XCTUnwrap(state["layers"] as? [String])
                XCTAssertEqual(layers.compactMap{ranks[$0]},layers.compactMap{ranks[$0]}.sorted(),"Particles must stay above source USER/TARGET sprites after every original depth command")
                sawParticle = sawParticle || layers.contains("effect")
                for backdrop in state["backdrops"] as? [[String:Any]] ?? [] {
                    let name=backdrop["resource"] as? String ?? ""
                    if name.contains(" FG") || name=="PRAS- Sketch + Lick" {
                        XCTAssertEqual(backdrop["layer"] as? String,"effect",name+" is an effect despite using an original background event")
                        sawTimedForeground=true
                    }
                }
                if move=="thunderbolt",!sawBackdrop,(state["backdrops"] as? [[String:Any]] ?? []).contains(where:{$0["visible"] as? Bool==true && ($0["alpha"] as? Double ?? 0)>0}){
                    let back=try await player.evaluate(sample,background:true),front=try await player.evaluate(sample)
                    XCTAssertGreaterThan(back["opaque"] as? Int ?? 0,0)
                    XCTAssertLessThan(front["opaque"] as? Int ?? 0,(front["total"] as? Int ?? 0)/2,"Opaque source background must never paint over HUD from the foreground surface")
                    sawBackdrop=true
                }
            }
            let foreground=try await player.evaluate(sample),background=try await player.evaluate(sample,background:true)
            if move=="quickattack" {
                XCTAssertGreaterThan(foreground["opaque"] as? Int ?? 0,0,"Source Pokémon/move pixels belong in front")
                XCTAssertEqual(background["opaque"] as? Int,0,"No Pokémon or impact pixels may leak into the background surface")
            }else if move=="thunderbolt"{XCTAssertTrue(sawBackdrop);XCTAssertTrue(sawParticle)}
            else {
                XCTAssertTrue(sawTimedForeground,move)
                if ["surf","muddywater","sludgewave","lick"].contains(move) {
                    XCTAssertEqual(background["opaque"] as? Int,0,"Timed foreground waves must never render behind the HUD")
                }
                if move=="surf"{XCTAssertGreaterThan(foreground["opaque"] as? Int ?? 0,40000,"The actual wave must paint over native HUD/actor pixels in the foreground")}
            }
            for background in [true,false] {
                _ = try await player.evaluate("return window.ptbFinish()",background:background)
                let cleared=try await player.evaluate(sample,background:background)
                XCTAssertEqual(cleared["opaque"] as? Int,0,"Both surfaces must clear before the next action")
            }
        }
    }
    func testEveryOriginalTimelineExecutesAllCommandsInProductionWebGL() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore();defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:800,height:320),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView=player.webView;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentView=nil}
        await player.start();try await wait({player.ready || player.error != nil})
        XCTAssertNil(player.error);guard player.ready else{return}
        let sprite=try await PokeRogueFaithfulPlayer.spritePayload(back:true,store:store)
        _ = try await player.evaluate("window.auditSprite=sprite;return {}",arguments:["sprite":sprite])
        let keys=(Array(PokeRogueOriginalCatalog.shared.manifest.entries.keys)+Array(PokeRogueOriginalCatalog.shared.manifest.fieldEntries?.keys ?? [:].keys)).sorted()
        var failures:[String]=[]
        for start in stride(from:0,to:keys.count,by:8) {
            let batch=Array(keys[start..<min(start+8,keys.count)])
            let result=try await player.evaluate("""
            const errors=[];
            for(const move of keys)for(const reverse of [false,true]){
                try{
                    await window.ptbPrepare({move,actors:[{key:'own-0',own:true,slot:0,texture:'audit',sprite:window.auditSprite,x:120,y:298},{key:'foe-0',own:false,slot:0,texture:'audit',sprite:window.auditSprite,x:520,y:168}],source:reverse?'foe-0':'own-0',targets:[{key:reverse?'own-0':'foe-0'}],hit:true,width:800,height:320,scale:2});
                    const completed=window.ptbAdvance(120000);
                    if(!completed.done)throw Error('Original cleanup did not complete');
                }catch(error){errors.push(move+': '+error.stack);}
                window.ptbFinish();
            }
            return {errors};
            """,arguments:["keys":batch])
            failures += result["errors"] as? [String] ?? ["Malformed audit result"]
        }
        XCTAssertEqual(failures,[],failures.joined(separator:"\n"))
        XCTAssertNil(player.error)
    }
    func testUnfocusedProductionWebGLReplaysOriginalMotionBackgroundSpreadAndCleanup() async throws {
        let (store,directory)=try PokeRogueFaithfulTests().gifStore();defer{try? FileManager.default.removeItem(at:directory)}
        let player=PokeRogueBattlePlayer(spriteStore:store)
        // Match production: both WebKit layers must be mounted before playback can become ready.
        let host=NSHostingController(rootView:ZStack {
            PokeRogueBattleSurface(player:player,background:true)
            PokeRogueBattleSurface(player:player)
        }.frame(width:800,height:320))
        let window=NSWindow(contentRect:NSRect(x:-10000,y:-10000,width:800,height:320),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentViewController=host;window.orderFront(nil)
        defer{player.stop();window.orderOut(nil);window.contentViewController=nil}
        host.view.layoutSubtreeIfNeeded()
        try await wait({player.webView.window === window && player.backgroundWebView.window === window})
        await player.start()
        try await wait { player.ready || player.error != nil }
        XCTAssertNil(player.error)
        for background in [false, true] {
            _ = try await player.evaluate("""
                const advance = window.ptbAdvance;
                window.spriteClockSamples = [];
                window.ptbAdvance = (delta, spriteTime) => {
                    window.spriteClockSamples.push(spriteTime ?? null);
                    return advance(delta, spriteTime);
                };
                return {};
                """, background: background)
        }
        for (move,reverse,spread,hit) in [("quickattack",false,false,true),("thunderbolt",true,false,true),("surf",false,true,true),("psychic",false,false,true),("psychic",false,false,false),("rest",false,false,true)] {
            let task=Task{await player.play(event(move,reverse:reverse,doubles:spread,hit:hit),actors:actors(doubles:spread),size:CGSize(width:800,height:320))}
            try await wait({player.isPlaying || player.error != nil})
            XCTAssertNil(player.error,"\(move)")
            var snapshots:[[String:Any]]=[]
            var samples:[(Date,Double)]=[]
            let end=Date().addingTimeInterval(15)
            while player.isPlaying,Date()<end {
                let snapshot=try await player.inspect();snapshots.append(snapshot)
                // inspect() may return after play() has cleared its tracks while awaiting WebKit.
                // The reset clock belongs to cleanup, not the authored playback rate.
                if (snapshot["tracks"] as? Int ?? 0)>0,snapshot["done"] as? Bool != true {
                    samples.append((Date(),snapshot["clock"] as? Double ?? 0))
                }
                try await Task.sleep(for:.milliseconds(65))
            }
            let completed=await task.value
            XCTAssertTrue(completed,"\(move): \(player.error ?? "playback failed")")
            XCTAssertFalse(player.isPlaying)
            let final=try await player.inspect()
            XCTAssertEqual(final["tracks"] as? Int,0);XCTAssertEqual(final["done"] as? Bool,true)
            XCTAssertFalse(snapshots.isEmpty)
            if move=="quickattack" {
                let foregroundClock = try await player.evaluate("return {times: window.spriteClockSamples};")
                let backgroundClock = try await player.evaluate("return {times: window.spriteClockSamples};", background: true)
                let spriteTimes = try XCTUnwrap(foregroundClock["times"] as? [Double])
                XCTAssertGreaterThan(spriteTimes.count, 3)
                XCTAssertTrue(spriteTimes.allSatisfy { $0 > 1_000_000_000_000 })
                XCTAssertEqual(spriteTimes, backgroundClock["times"] as? [Double])
                let first=try XCTUnwrap(samples.first),last=try XCTUnwrap(samples.last)
                let rate=(last.1-first.1)/last.0.timeIntervalSince(first.0)/1000
                XCTAssertEqual(rate,2.25,accuracy:0.35,"Move visuals must advance at 1.5× their previous rate")
                XCTAssertTrue(snapshots.contains{ s in (s["sprites"] as? [[String:Any]] ?? []).contains{($0["texture"] as? String)?.hasPrefix("25") == true && abs(($0["x"] as? Double ?? 0)-120)>5}},"Original USER commands must move the caster")
            }
            if move=="thunderbolt" {
                XCTAssertTrue(snapshots.contains{($0["backdrops"] as? [[String:Any]] ?? []).contains{$0["visible"] as? Bool==true && ($0["alpha"] as? Double ?? 0)>0}},"Original timed background must be visible")
            }
            if spread{XCTAssertTrue(snapshots.contains{$0["tracks"] as? Int==2},"Both actual spread targets need original tracks")}
            if !hit{XCTAssertTrue(snapshots.allSatisfy{($0["graphics"] as? Int ?? 0)==0},"Miss must not animate target impact")}
        }
        let charge=await player.play(event("solarbeam",phase:"charge"),actors:actors(),size:CGSize(width:800,height:320))
        XCTAssertTrue(charge);XCTAssertEqual(PokeRogueOriginalCatalog.shared.key(event("Solar Beam",phase:"charge")),"solarbeam:charge")
        // A resource/JS failure must restore native sprites and retry from a fresh offline player.
        _ = try await player.evaluate("window.ptbPrepare=()=>{throw Error('Missing original asset test')};return {}")
        let failed=await player.play(event("thunderbolt"),actors:actors(),size:CGSize(width:800,height:320))
        XCTAssertFalse(failed);XCTAssertNotNil(player.error);XCTAssertFalse(player.isPlaying)
        let recovered=await player.play(event("quickattack"),actors:actors(),size:CGSize(width:800,height:320))
        XCTAssertTrue(recovered);XCTAssertNil(player.error)
        let pending=Task{_ = try await player.evaluate("await new Promise(resolve=>setTimeout(resolve,500));return {}")}
        try await Task.sleep(for:.milliseconds(30));player.stop()
        do{_ = try await pending.value;XCTFail("Stopped WebKit continuation must be cancelled")}catch{}
        let task=Task{await player.play(event("thunderbolt"),actors:actors(),size:CGSize(width:800,height:320))}
        try await wait({player.isPlaying});task.cancel()
        let canceled=await task.value;XCTAssertFalse(canceled);XCTAssertFalse(player.isPlaying)
        let reduced=await player.play(event("protect"),actors:actors(),size:CGSize(width:800,height:320),reducedMotion:true)
        XCTAssertTrue(reduced);XCTAssertNil(player.error)
    }
}

@MainActor private struct BattleLayerHUDProbe:NSViewRepresentable {
    let view:NSView
    func makeNSView(context:Context)->NSView{view}
    func updateNSView(_ view:NSView,context:Context){}
}
