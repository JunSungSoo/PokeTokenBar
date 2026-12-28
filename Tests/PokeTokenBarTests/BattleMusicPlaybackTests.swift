import AVFoundation
import XCTest
@testable import PokeTokenBar

@MainActor
final class BattleMusicPlaybackTests: XCTestCase {
    func testTrackFallsBackToACompleteLocalRecording() throws {
        let bundled = try musicFixtureDirectory()
        let local = try musicFixtureDirectory()
        try writeSilentWave("GoldSilverWildBattleIntro.wav", frames: 16, to: bundled)
        try writeSilentWave("GoldSilverWildBattleIntro.wav", frames: 64, to: local)
        try writeSilentWave("GoldSilverWildBattleLoop.wav", frames: 96, to: local)

        let localTrack = try BattleMusicTrack(directory: bundled, cue: .battle, localDirectory: local)
        XCTAssertEqual(localTrack.intro.frameLength, 64)
        XCTAssertEqual(localTrack.loop?.frameLength, 96)

        try writeSilentWave("GoldSilverWildBattleLoop.wav", frames: 32, to: bundled)
        let bundledTrack = try BattleMusicTrack(directory: bundled, cue: .battle, localDirectory: local)
        XCTAssertEqual(bundledTrack.intro.frameLength, 16)
        XCTAssertEqual(bundledTrack.loop?.frameLength, 32)
    }

    func testLocalSingleFileCuesKeepTheirPlaybackModes() throws {
        let bundled = try musicFixtureDirectory()
        let local = try musicFixtureDirectory()
        try writeSilentWave("BattleRevolutionPlayerLost.wav", frames: 64, to: local)
        try writeSilentWave("RubySapphireChampionBattle.wav", frames: 96, to: local)
        try writeSilentWave("RubySapphireChampionVictory.wav", frames: 128, to: local)

        let defeat = try BattleMusicTrack(directory: bundled, cue: .playerLost, localDirectory: local)
        XCTAssertEqual(defeat.intro.frameLength, 64)
        XCTAssertNil(defeat.loop)
        let battle = try BattleMusicTrack(directory: bundled, cue: .championBattle, localDirectory: local)
        XCTAssertEqual(battle.intro.frameLength, 96)
        XCTAssertTrue(battle.loop === battle.intro)
        let victory = try BattleMusicTrack(directory: bundled, cue: .championVictory, localDirectory: local)
        XCTAssertEqual(victory.intro.frameLength, 128)
        XCTAssertTrue(victory.loop === victory.intro)
    }

    private func musicFixtureDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        return directory
    }

    private func writeSilentWave(_ name: String, frames: AVAudioFrameCount, to directory: URL) throws {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        try XCTUnwrap(buffer.floatChannelData)[0].initialize(repeating: 0, count: Int(frames))
        let file = try AVAudioFile(forWriting: directory.appendingPathComponent(name), settings: format.settings)
        try file.write(from: buffer)
    }

    func testBlockedMusicStopLeavesMainActorResponsiveAndSkipsCancelledCue() async {
        let oldStarted = expectation(description: "Old cue starts")
        let stopEntered = expectation(description: "Old cue enters a blocked stop")
        let releaseStop = DispatchSemaphore(value: 0)
        let unwantedStarted = expectation(description: "Cancelled cue must never start")
        unwantedStarted.isInverted = true
        let nextStarted = expectation(description: "Latest cue starts after the old cue stops")

        let previous = BattleMusicPlayer(cue: .battle, volume: 0) {
            XCTAssertFalse(Thread.isMainThread)
            return TestMusicPlayback(onPlay: { oldStarted.fulfill() }, onStop: {
                XCTAssertFalse(Thread.isMainThread)
                stopEntered.fulfill()
                _ = releaseStop.wait(timeout: .now() + 5)
            })
        }
        previous.play()
        await fulfillment(of: [oldStarted], timeout: 2)
        let stopRequestedAt = ContinuousClock.now
        previous.stop()
        XCTAssertLessThan(ContinuousClock.now - stopRequestedAt, .seconds(2))
        await fulfillment(of: [stopEntered], timeout: 2)

        let cancelled = BattleMusicPlayer(cue: .trainerVictory, volume: 0) {
            TestMusicPlayback(onPlay: { unwantedStarted.fulfill() })
        }
        cancelled.play()
        XCTAssertTrue(cancelled.isPlayingOrStarting)
        cancelled.stop()

        let next = BattleMusicPlayer(cue: .championBattle, volume: 0) {
            TestMusicPlayback(onPlay: { nextStarted.fulfill() })
        }
        next.play()
        XCTAssertTrue(next.isPlayingOrStarting)
        XCTAssertFalse(next.isPlaying, "The main actor must run while the previous audio stop is blocked")
        releaseStop.signal()
        await fulfillment(of: [nextStarted, unwantedStarted], timeout: 1)
        next.stop()
    }

    func testStoppingDuringAudioStartupPreventsAudiblePlayback() async {
        let prepareEntered = expectation(description: "Audio engine is starting")
        let releasePrepare = DispatchSemaphore(value: 0)
        let stopped = expectation(description: "Prepared audio is released")
        let played = expectation(description: "Cancelled audio never starts playing")
        played.isInverted = true
        let player = BattleMusicPlayer(cue: .trainerVictory, volume: 0) {
            TestMusicPlayback(onPrepare: {
                prepareEntered.fulfill()
                _ = releasePrepare.wait(timeout: .now() + 5)
            }, onPlay: { played.fulfill() }, onStop: { stopped.fulfill() })
        }

        player.play()
        await fulfillment(of: [prepareEntered], timeout: 2)
        player.stop()
        releasePrepare.signal()
        await fulfillment(of: [stopped, played], timeout: 1)
        XCTAssertFalse(player.isPlayingOrStarting)
    }

    func testInitialAndLiveVolumeReachThePlaybackBackend() async {
        let initialVolume = expectation(description: "Initial silent volume is applied")
        let started = expectation(description: "Playback starts")
        let updatedVolume = expectation(description: "Live volume reaches audio backend")
        let player = BattleMusicPlayer(cue: .battle, volume: 0) {
            TestMusicPlayback(onPlay: { started.fulfill() }, onVolume: { volume in
                if volume == 0 { initialVolume.fulfill() }
                if volume == 0.18 { updatedVolume.fulfill() }
            })
        }
        player.play()
        await fulfillment(of: [initialVolume, started], timeout: 2, enforceOrder: true)
        player.volume = 0.18
        await fulfillment(of: [updatedVolume], timeout: 2)
        player.stop()
    }

    func testStoppingDuringVolumeSetupSkipsEngineStartup() async {
        let volumeEntered = expectation(description: "Audio mixer is setting volume")
        let releaseVolume = DispatchSemaphore(value: 0)
        let stopped = expectation(description: "Audio mixer is released")
        let prepared = expectation(description: "Cancelled audio engine never starts")
        prepared.isInverted = true
        let player = BattleMusicPlayer(cue: .trainerVictory, volume: 0) {
            TestMusicPlayback(onPrepare: { prepared.fulfill() }, onPlay: {},
                              onStop: { stopped.fulfill() }, onVolume: { _ in
                volumeEntered.fulfill()
                _ = releaseVolume.wait(timeout: .now() + 5)
            })
        }

        player.play()
        await fulfillment(of: [volumeEntered], timeout: 2)
        player.stop()
        releaseVolume.signal()
        await fulfillment(of: [stopped, prepared], timeout: 1)
    }
}

private final class TestMusicPlayback: BattleMusicPlayback {
    var volume: Double = 0 {
        didSet { onVolume(volume) }
    }
    private let onPrepare: () -> Void
    private let onPlay: () -> Void
    private let onStop: () -> Void
    private let onVolume: (Double) -> Void

    init(onPrepare: @escaping () -> Void = {}, onPlay: @escaping () -> Void,
         onStop: @escaping () -> Void = {}, onVolume: @escaping (Double) -> Void = { _ in }) {
        self.onPrepare = onPrepare
        self.onPlay = onPlay
        self.onStop = onStop
        self.onVolume = onVolume
    }

    func prepare(onEnd: @escaping @Sendable () -> Void) throws { onPrepare() }
    func start() { onPlay() }
    func stop() { onStop() }
}
