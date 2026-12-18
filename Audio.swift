import AVFoundation
import Foundation

// A single native mix for all displays. Its clock is independent of WebKit,
// foreground-window status, and the desktop's animation frame rate.
final class StationAudio {
    var onError: ((String) -> Void)?
    var diagnostics = false

    private var bank: Bank?
    private var graph: Graph?
    private var observer: NSObjectProtocol?
    private var ramp: Timer?
    private var enabled = false
    private var stationLevel: Float = 0
    private var oceanLevel: Float = 0
    private var retry: DispatchWorkItem?
    private var attempts = 0

    var status: String { graph?.status ?? "off" }

    // Call on the main thread. Both gains are 0...1.
    func set(enabled: Bool, station: Double, ocean: Double) {
        self.enabled = enabled
        stationLevel = Float(min(1, max(0, station)))
        oceanLevel = Float(min(1, max(0, ocean)))
        retry?.cancel()
        attempts = 0
        update()
    }

    func stop() {
        enabled = false
        retry?.cancel()
        discardGraph()
        bank = nil
    }

    deinit {
        ramp?.invalidate()
        retry?.cancel()
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    private func discardGraph() {
        ramp?.invalidate()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        graph?.stop()
        graph = nil
    }

    private func update() {
        let play = enabled && (stationLevel > 0 || oceanLevel > 0)
        if !play {
            if let graph, graph.engine.isRunning { fade(graph) }
            return
        }
        do {
            let files = try bank ?? Bank()
            bank = files
            if graph == nil {
                let fresh = try Graph(bank: files, metering: diagnostics)
                graph = fresh
                observer = NotificationCenter.default.addObserver(
                    forName: .AVAudioEngineConfigurationChange, object: fresh.engine, queue: nil
                ) { [weak self, weak fresh] _ in
                    // Never stop or release an engine on its own notification thread.
                    DispatchQueue.main.async { [weak self, weak fresh] in
                        guard let self, let fresh, self.graph === fresh else { return }
                        self.discardGraph()
                        if self.enabled { self.restart(after: 0.45) }
                    }
                }
            }
            guard let graph else { return }
            let starting = !graph.engine.isRunning
            if starting { try graph.start() }
            attempts = 0
            fade(graph, starting: starting)
        } catch {
            discardGraph()
            // Audio devices can be briefly unavailable when waking or switching
            // outputs. Retry without changing the system output or its volume.
            if bank != nil && attempts < 4 {
                attempts += 1
                restart(after: Double(attempts))
            } else {
                onError?("Sound playback failed. " + error.localizedDescription)
            }
        }
    }

    private func restart(after seconds: TimeInterval) {
        retry?.cancel()
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.enabled else { return }
            self.update()
        }
        retry = task
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: task)
    }

    private func fade(_ g: Graph, starting: Bool = false) {
        // A single ramp follows the latest targets. Even a slider sending
        // events faster than the timer cannot keep restarting the envelope.
        guard starting || ramp?.isValid != true else { return }
        ramp?.invalidate()
        let start = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self, weak g] tick in
            guard let self, let g else { tick.invalidate(); return }
            let elapsed = ProcessInfo.processInfo.systemUptime - start
            let t = starting ? Float(min(1, elapsed / 1.2)) : 1
            let scale: Float = self.enabled ? t * t * (3 - 2 * t) : 0
            let station = self.stationLevel * scale, ocean = self.oceanLevel * scale
            func approach(_ x: Float, _ y: Float, by weight: Float) -> Float {
                abs(x-y) < 0.0001 ? y : x + (y - x) * weight
            }
            let a = approach(g.station.outputVolume, station, by: 0.37)
            let b = approach(g.ocean.outputVolume, ocean, by: 0.37)
            g.station.outputVolume = a
            g.ocean.outputVolume = b
            let muted = !self.enabled || (self.stationLevel == 0 && self.oceanLevel == 0)
            if a == station && b == ocean && (muted || t == 1) {
                tick.invalidate()
                if muted { g.engine.pause() }
            }
        }
        ramp = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private struct Bank {
        let loops, voices: [AVAudioPCMBuffer]

        init() throws {
            func read(_ name: String) throws -> AVAudioPCMBuffer {
                guard let url = Bundle.main.url(forResource: name, withExtension: "wav",
                                                subdirectory: "audio") else {
                    throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: name])
                }
                let file = try AVAudioFile(forReading: url)
                guard file.length > 0, file.length <= 60 * 16_000,
                      file.processingFormat.channelCount == 2, file.processingFormat.sampleRate == 16_000,
                      let audio = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                                   frameCapacity: AVAudioFrameCount(file.length))
                else { throw CocoaError(.fileReadCorruptFile) }
                try file.read(into: audio)
                guard Int64(audio.frameLength) == file.length else { throw CocoaError(.fileReadCorruptFile) }
                return audio
            }
            loops = try ["air", "hull", "drift", "hydrophone"].map(read)
            voices = try (1...6).map { try read("echo-\($0)") }
        }
    }

    private final class Graph {
        let engine = AVAudioEngine()
        let station = AVAudioMixerNode()
        let ocean = AVAudioMixerNode()
        private let caller = AVAudioPlayerNode()
        private var bag = [Int]()
        private var recent: Int?
        private var completed = 0
        private let players: [AVAudioPlayerNode]
        private let bank: Bank
        private var started = false
        private var meter: Meter?

        init(bank: Bank, metering: Bool) throws {
            self.bank = bank
            players = bank.loops.map { _ in AVAudioPlayerNode() }
            let output = engine.outputNode.outputFormat(forBus: 0)
            guard output.sampleRate > 0, output.channelCount > 0
            else { throw NSError(domain: "StationAudio", code: 1, userInfo:
                                    [NSLocalizedDescriptionKey: "No sound output is available."]) }
            let main = engine.mainMixerNode
            [station, ocean, caller].forEach { engine.attach($0) }
            let format = bank.loops[0].format
            for (index, player) in players.enumerated() {
                engine.attach(player)
                engine.connect(player, to: index < 2 ? station : ocean, format: format)
            }
            engine.connect(caller, to: ocean, format: format)
            engine.connect(station, to: main, format: format)
            engine.connect(ocean, to: main, format: format)
            station.outputVolume = 0
            ocean.outputVolume = 0
            if metering {
                let meter = Meter()
                self.meter = meter
                main.installTap(onBus: 0, bufferSize: 2048, format: nil) { buffer, _ in
                    meter.record(buffer)
                }
            }
        }

        func start() throws {
            try engine.start()
            if started { return }
            started = true
            for (player, track) in zip(players, bank.loops) {
                player.scheduleBuffer(track, at: nil, options: .loops)
                player.play()
            }
            schedule(after: 5.7)
            caller.play()
        }

        func stop() {
            started = false
            if meter != nil { engine.mainMixerNode.removeTap(onBus: 0) }
            engine.stop()
        }

        private func clock(_ node: AVAudioPlayerNode) -> Double {
            guard let render = node.lastRenderTime, render.isSampleTimeValid || render.isHostTimeValid,
                  let time = node.playerTime(forNodeTime: render),
                  time.isSampleTimeValid else { return 0 }
            return Double(time.sampleTime) / time.sampleRate
        }

        // Scatter short phrases over the continuous beds without an obvious cycle.
        // The caller shares the mixer's clock, so pause preserves the gaps too.
        private func schedule(after interval: Double) {
            if bag.isEmpty {
                bag = Array(bank.voices.indices).shuffled()
                if recent == nil {
                    bag.swapAt(bag.firstIndex(of: 0)!, bag.count - 1)
                } else if bag.last == recent {
                    bag.swapAt(0, bag.count - 1)
                }
            }
            let index = bag.removeLast()
            recent = index
            let clip = bank.voices[index]
            let rate = clip.format.sampleRate
            let now = completed == 0 ? 0 : clock(caller)
            let when = AVAudioFramePosition((now + interval) * rate)
            let start = AVAudioTime(sampleTime: when, atRate: rate)
            caller.volume = completed == 0 ? 1 : .random(in: 0.76...1)
            caller.scheduleBuffer(clip, at: start, options: [], completionCallbackType: .dataConsumed) {
                [weak self] _ in
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.started else { return }
                    self.completed += 1
                    self.schedule(after: .random(in: 27...67))
                }
            }
        }

        var status: String {
            let state = engine.isRunning ? "running" : "paused"
            return String(format:
                "%@ loops=%d stationTime=%.2f oceanTime=%.2f echoes=%d station=%.2f ocean=%.2f",
                state, bank.loops.count, clock(players[1]), clock(players[3]), completed,
                station.outputVolume, ocean.outputVolume) + (meter?.report ?? "")
        }
    }

    // Test-only output tap. Never accesses a microphone or the system mixer.
    private final class Meter {
        private let lock = NSLock()
        private var frames: UInt64 = 0
        private var rms: Float = 0
        private var peak: Float = 0
        func record(_ buffer: AVAudioPCMBuffer) {
            guard let samples = buffer.floatChannelData, buffer.frameLength > 0 else { return }
            var sum: Float = 0, highest: Float = 0
            for channel in 0..<Int(buffer.format.channelCount) {
                for frame in 0..<Int(buffer.frameLength) {
                    let v = samples[channel][frame]
                    sum += v * v
                    highest = max(highest, abs(v))
                }
            }
            guard lock.try() else { return }
            frames += UInt64(buffer.frameLength)
            rms = sqrt(sum / Float(buffer.frameLength * buffer.format.channelCount))
            peak = max(peak, highest)
            lock.unlock()
        }

        var report: String {
            lock.lock()
            let values = (frames, rms, peak)
            lock.unlock()
            return String(format: " frames=%llu rms=%.5f peak=%.5f", values.0, values.1, values.2)
        }
    }
}
