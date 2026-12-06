import AVFoundation

/// Plays the short synthesized gavel and tick tones from the web game.
@MainActor
final class SoundPlayer {
    private enum Waveform {
        case sine
        case triangle
    }

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var isConfigured = false

    func playGavel(_ outcome: Outcome) {
        switch outcome {
        case .correct: play(frequency: 440, duration: 0.25, waveform: .triangle, volume: 0.15)
        case .wrong: play(frequency: 110, duration: 0.25, waveform: .triangle, volume: 0.15)
        case .split: play(frequency: 330, duration: 0.25, waveform: .triangle, volume: 0.15)
        }
    }

    func playTick() {
        play(frequency: 1200, duration: 0.04, waveform: .sine, volume: 0.04)
    }

    private func play(frequency: Double, duration: Double, waveform: Waveform, volume: Float) {
        guard configureIfNeeded() else { return }
        let key = "\(frequency)-\(duration)-\(waveform)-\(volume)"
        let buffer = buffers[key] ?? makeBuffer(frequency: frequency, duration: duration, waveform: waveform, volume: volume)
        buffers[key] = buffer
        guard let buffer else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
    }

    private func configureIfNeeded() -> Bool {
        if isConfigured { return engine.isRunning || (try? engine.start()) != nil }
        guard let format else { return false }
        #if os(iOS)
        // Ambient respects the Ring/Silent switch and mixes with the player's music.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        isConfigured = true
        return (try? engine.start()) != nil
    }

    /// Renders a tone with an exponential fade, like the web version's gain ramp.
    private func makeBuffer(frequency: Double, duration: Double, waveform: Waveform, volume: Float) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let frames = AVAudioFrameCount(format.sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        let decay = log(0.0001 / Double(volume)) / Double(frames)
        for frame in 0..<Int(frames) {
            let phase = (Double(frame) * frequency / format.sampleRate).truncatingRemainder(dividingBy: 1)
            let wave: Double = switch waveform {
            case .sine: sin(2 * .pi * phase)
            case .triangle: 1 - 4 * abs(phase - 0.5)
            }
            samples[frame] = Float(wave * Double(volume) * exp(decay * Double(frame)))
        }
        return buffer
    }
}
