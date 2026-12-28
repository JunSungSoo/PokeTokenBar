import AVFoundation
import os

enum BattleMusicCue: Sendable {
    case battle, trainerVictory, playerLost, championVictory, championBattle
    static func resolve(phase: BattleCoordinator.Phase, outcome: String?, pending: Bool) -> Self? {
        if phase == .playing || (phase == .ended && pending) { return .battle }
        if phase == .ended && outcome == "win" { return .trainerVictory }
        if phase == .ended && outcome == "loss" { return .playerLost }
        return nil
    }
    var prefix: String { self == .battle ? "GoldSilverWildBattle" : "GoldSilverTrainerVictory" }
    var repeats: Bool { self != .playerLost }
}

/// Queue the intro once, then repeat only the loop buffer at the archived PCM boundary.
struct BattleMusicTrack {
    let intro: AVAudioPCMBuffer
    let loop: AVAudioPCMBuffer?
    init(directory: URL, cue: BattleMusicCue = .battle, localDirectory: URL? = nil) throws {
        let fullTrack: String?
        switch cue {
        case .championBattle: fullTrack = "RubySapphireChampionBattle.wav"
        case .championVictory: fullTrack = "RubySapphireChampionVictory.wav"
        default: fullTrack = nil
        }
        let introName = fullTrack ?? (cue == .playerLost ? "BattleRevolutionPlayerLost.wav" : cue.prefix + "Intro.wav")
        let loopName = fullTrack == nil && cue.repeats ? cue.prefix + "Loop.wav" : nil
        let requiredFiles = [introName, loopName].compactMap { $0 }
        let trackDirectory = [directory, localDirectory].compactMap { $0 }.first { candidate in
            requiredFiles.allSatisfy { name in
                FileManager.default.isReadableFile(atPath: candidate.appendingPathComponent(name).path)
            }
        } ?? directory

        func load(_ name: String) throws -> AVAudioPCMBuffer {
            let file = try AVAudioFile(forReading: trackDirectory.appendingPathComponent(name))
            guard file.length > 0, file.length <= Int64(UInt32.max),
                  let buffer = AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:AVAudioFrameCount(file.length)) else {
                throw BattleFailure.invalidMessage
            }
            try file.read(into:buffer)
            return buffer
        }
        intro = try load(introName)
        loop = fullTrack != nil ? intro : try loopName.map(load)
        if let loop, intro.format != loop.format { throw BattleFailure.invalidMessage }
    }
    func schedule(on node: AVAudioPlayerNode, completion: @escaping @Sendable () -> Void = {}) {
        if let loop {
            node.scheduleBuffer(intro,at:nil,options:[])
            node.scheduleBuffer(loop,at:nil,options:.loops)
        } else {
            node.scheduleBuffer(intro,completionCallbackType:.dataPlayedBack) { _ in completion() }
        }
    }
}

protocol BattleMusicPlayback: AnyObject {
    var volume: Double { get set }
    func prepare(onEnd: @escaping @Sendable () -> Void) throws
    func start()
    func stop()
}

private final class EngineBattleMusicPlayback: BattleMusicPlayback {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let track: BattleMusicTrack
    private var configurationObserver: NSObjectProtocol?

    var volume: Double {
        get { Double(engine.mainMixerNode.outputVolume) }
        set { engine.mainMixerNode.outputVolume = Float(newValue) }
    }
    init(directory: URL, cue: BattleMusicCue, localDirectory: URL?) throws {
        track = try BattleMusicTrack(directory: directory, cue: cue, localDirectory: localDirectory)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: track.intro.format)
    }

    func prepare(onEnd: @escaping @Sendable () -> Void) throws {
        track.schedule(on: node, completion: onEnd)
        try engine.start()
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { _ in onEnd() }
    }

    func start() { node.play() }

    func stop() {
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
            self.configurationObserver = nil
        }
        node.stop()
        engine.stop()
    }
}

private final class BattleMusicWorker: @unchecked Sendable {
    enum Event: Sendable { case started, ended, failed(String) }

    private static let queue = DispatchQueue(label: "PokeTokenBar.battleMusic", qos: .userInitiated)
    private let stopped = OSAllocatedUnfairLock(initialState: false)
    private let makePlayback: @Sendable () throws -> any BattleMusicPlayback
    // The audio backend is accessed and released only on the serial queue.
    private var playback: (any BattleMusicPlayback)?

    init(makePlayback: @escaping @Sendable () throws -> any BattleMusicPlayback) {
        self.makePlayback = makePlayback
    }

    func start(volume: Double, notify: @escaping @Sendable (Event) -> Void) {
        Self.queue.async { [self] in
            guard !stopped.withLock({ $0 }) else { return }
            do {
                let backend = try makePlayback()
                playback = backend
                guard !stopped.withLock({ $0 }) else { return }
                backend.volume = volume
                guard !stopped.withLock({ $0 }) else { return }
                try backend.prepare { notify(.ended) }
                guard !stopped.withLock({ $0 }) else { return }
                backend.start()
                notify(.started)
            } catch {
                notify(.failed(error.localizedDescription))
            }
        }
    }

    func setVolume(_ volume: Double) {
        Self.queue.async { [self] in
            guard !stopped.withLock({ $0 }) else { return }
            playback?.volume = volume
        }
    }

    func stop() {
        let shouldStop = stopped.withLock { stopped in
            guard !stopped else { return false }
            stopped = true
            return true
        }
        guard shouldStop else { return }
        Self.queue.async { [self] in
            playback?.stop()
            playback = nil
        }
    }
}

@MainActor
final class BattleMusicPlayer {
    private enum State { case idle, starting, playing, stopped }
    private var state = State.idle
    private let worker: BattleMusicWorker
    private var requestedVolume: Double
    let cue: BattleMusicCue
    var isPlaying: Bool { state == .playing }
    var isPlayingOrStarting: Bool { isPlaying || state == .starting }
    var volume: Double {
        get { requestedVolume }
        set {
            requestedVolume = Self.clamp(newValue)
            worker.setVolume(requestedVolume)
        }
    }

    convenience init(volume: Double = 0.35, cue: BattleMusicCue = .battle) {
        let directory = BattleEngineProcess.resourceDirectory
        self.init(cue: cue, volume: volume) {
            let localDirectory = AppStatePaths.directory().appendingPathComponent("BattleMusic", isDirectory: true)
            return try EngineBattleMusicPlayback(directory: directory, cue: cue, localDirectory: localDirectory)
        }
    }

    convenience init(directory: URL, volume: Double = 0.35, cue: BattleMusicCue = .battle) {
        self.init(cue: cue, volume: volume) {
            try EngineBattleMusicPlayback(directory: directory, cue: cue, localDirectory: nil)
        }
    }

    init(cue: BattleMusicCue, volume: Double, makePlayback: @escaping @Sendable () throws -> any BattleMusicPlayback) {
        self.cue = cue
        requestedVolume = Self.clamp(volume)
        worker = BattleMusicWorker(makePlayback: makePlayback)
    }

    func play() {
        guard state == .idle else { return }
        state = .starting
        worker.start(volume: volume) { [weak self] event in
            Task { @MainActor [weak self] in
                guard let self, self.state != .stopped else { return }
                switch event {
                case .started: self.state = .playing
                case .ended: self.stop()
                case .failed(let reason):
                    AppLog.write("Battle music unavailable: \(reason)")
                    self.stop()
                }
            }
        }
    }

    func stop() {
        state = .stopped
        worker.stop()
    }

    deinit { worker.stop() }

    private static func clamp(_ volume: Double) -> Double {
        volume.isFinite ? min(1, max(0, volume)) : 0.35
    }
}
