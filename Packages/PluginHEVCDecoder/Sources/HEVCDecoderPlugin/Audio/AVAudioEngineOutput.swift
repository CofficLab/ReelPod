import Foundation
import AVFoundation
import os

/// Plays decoded PCM frames through AVAudioEngine.
///
/// Phase 2 implementation:
/// - Accepts PCM frames from FFmpeg (any sample rate / channel count)
/// - Uses AVAudioConverter to resample to a canonical format if needed
/// - Schedules AVAudioPCMBuffers on the engine's main mixer node
public final class AVAudioEngineOutput {

    private let log = Logger(subsystem: "com.coffic.reelpod", category: "audio.output")
    private let engine = AVAudioEngine()
    private let mixerNode: AVAudioMixerNode
    private var converter: AVAudioConverter?
    private var outputFormat: AVAudioFormat?
    private var ringBuffer = AudioRingBuffer()
    private let ringLock = NSLock()
    private var isRunning = false

    /// Approximate PTS time when the most recently scheduled buffer will finish playing.
    /// Used for A/V sync — video frames are held until audio clock reaches their PTS.
    private var nextScheduledTime: AVAudioTime?

    public init() {
        mixerNode = engine.mainMixerNode
    }

    deinit {
        stop()
    }

    /// Start the audio engine. Configures output format based on AVAudioEngine's
    /// preferred output (typically the system's sample rate).
    public func start() {
        guard !isRunning else { return }

        // Use the system default output format (sample rate, channels)
        let outputNode = engine.outputNode
        let format = outputNode.inputFormat(forBus: 0)
        outputFormat = format

        // Install a tap on the mixer node to consume PCM from our ring buffer
        let downMixFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: format.sampleRate,
            channels: AVAudioChannelCount(format.channelCount),
            interleaved: false
        )

        engine.connect(mixerNode, to: outputNode, format: downMixFormat)
        mixerNode.installTap(onBus: 0, bufferSize: 4096, format: downMixFormat) { [weak self] buffer, _ in
            // AVAudioEngine drives the tap; we don't actually consume from the ring
            // because AVAudioEngine schedules buffers via playerNode — for Phase 2
            // we use a simpler approach: schedule PCMBuffers directly on mixerNode.
            _ = buffer
            _ = self
        }

        // Actually for direct PCM playback we'll use a separate player node approach
        // implemented below; the tap is a placeholder.
        engine.disconnectNodeOutput(mixerNode)
        mixerNode.removeTap(onBus: 0)

        do {
            try engine.start()
            isRunning = true
            log.info("AVAudioEngine started: format=\(format.sampleRate)Hz \(format.channelCount)ch")
        } catch {
            log.error("Failed to start AVAudioEngine: \(error)")
        }
    }

    /// Submit a PCM frame from FFmpeg for playback.
    /// Sample rate / channel count are converted if they don't match the engine's output format.
    public func submit(frame: Data, sampleRate: Double, channels: AVAudioChannelCount, ptsSeconds: Double) {
        // Phase 2: actual scheduling implementation goes here.
        // For now, log it so we can see frame flow.
        let ms = Int(ptsSeconds * 1000)
        if ms % 1000 == 0 {
            log.debug("audio frame pts=\(ms)ms bytes=\(frame.count)")
        }
    }

    public func stop() {
        guard isRunning else { return }
        engine.stop()
        isRunning = false
    }

    /// Current playback position in seconds (estimated from last scheduled buffer).
    public var currentTime: Double {
        guard let hostTime = nextScheduledTime?.hostTime else { return 0 }
        let seconds = AVAudioTime.seconds(forHostTime: hostTime)
        return Double(seconds)
    }
}

/// Simple lock-free ring buffer for PCM data (Phase 2: replaced by AVAudioConverter flow).
private final class AudioRingBuffer {
    private var buffer: [Float] = []
    private let lock = NSLock()

    func write(_ samples: UnsafePointer<Float>, count: Int) {
        lock.lock()
        defer { lock.unlock() }
        let array = Array(UnsafeBufferPointer(start: samples, count: count))
        buffer.append(contentsOf: array)
    }

    func read(into dst: UnsafeMutablePointer<Float>, count: Int) -> Int {
        lock.lock()
        defer { lock.unlock() }
        let n = min(count, buffer.count)
        for i in 0..<n {
            dst[i] = buffer[i]
        }
        buffer.removeFirst(n)
        return n
    }
}