import AVFoundation

/// The website's sound effects, made from the same tones, over recordings of its music (see render-music.mjs).
final class Sound {
  private enum Shape { case square, saw, triangle }
  private typealias Tone = (from: Double, to: Double, length: Double, shape: Shape, volume: Double, wait: Double)

  private let engine = AVAudioEngine(), band = AVAudioPlayerNode(), voices = (0..<8).map { _ in AVAudioPlayerNode() }
  private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
  private let loader = DispatchQueue(label: "music")
  private var song: AVAudioPCMBuffer?, key = -1, turn = 0, away = true

  init() {
    for node in [band] + voices {
      engine.attach(node)
      engine.connect(node, to: engine.mainMixerNode, format: format)
    }
    // Switching speakers stops the engine.
    NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in self?.start() }
  }

  func resume() { away = false; start() }
  func suspend() { away = true; engine.stop() }

  private func start() {
    guard !away, !engine.isRunning else { return }
    do { try engine.start() } catch { return print("sound: \(error)") }
    voices.forEach { $0.play() }
    playSong()
  }

  func music(chamber: Int32) {
    let k = Int(chamber - 1) % 4
    guard k != key else { return }
    key = k
    loader.async { [self] in
      let file = try! AVAudioFile(forReading: Bundle.main.url(forResource: "music\(k)", withExtension: "m4a")!)
      let whole = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
      try! file.read(into: whole)
      DispatchQueue.main.async { [self] in if key == k { song = whole; playSong() } }
    }
  }

  func hush(_ quiet: Bool) { band.volume = quiet ? 0.28 : 1 }

  private func playSong() {
    guard let song, engine.isRunning else { return }
    band.stop()
    band.scheduleBuffer(song, at: nil, options: .loops)
    band.play()
  }

  /// `events` is EVENTS in rules.blood; `taken` is how many scarabs are in the bag.
  func effects(_ events: Int, taken: Int) {
    let pitch = pow(1.06, Double(taken))
    if events & 1 != 0 { play([(440 * pitch, 660 * pitch, 0.09, .square, 0.05, 0), (660 * pitch, 880 * pitch, 0.14, .square, 0.05, 0.08)]) }
    if events & 512 != 0 { play([(233, 110, 0.5, .saw, 0.06, 0), (220, 52, 0.7, .saw, 0.06, 0.1)]) }
    if events & 4096 != 0 { play([(180, 260, 0.5, .triangle, 0.08, 0), (120, 170, 0.4, .saw, 0.03, 0.15)]) }
    if events & 8192 != 0 { play([(150, 420, 0.35, .saw, 0.06, 0), (520, 520, 0.12, .square, 0.04, 0.36)]) }
    if events & 16384 != 0 { play([(620, 90, 0.6, .triangle, 0.08, 0), (90, 45, 0.6, .saw, 0.05, 0.05)]) }
    if events & 2 != 0 { play([(140, 60, 0.12, .saw, 0.06, 0)]) }
    if events & 4 != 0 { play([(300, 90, 0.25, .triangle, 0.09, 0)]) }
    if events & 8 != 0 { play([(90, 40, 0.3, .saw, 0.07, 0)]) }
    if events & 256 != 0 { play([(110, 35, 0.35, .saw, 0.06, 0)]) }
    if events & 16 != 0 { play([392, 494, 587, 784].enumerated().map { ($1, $1, 0.18, .square, 0.05, Double($0) * 0.09) }) }
    if events & 32 != 0 { play([(400, 60, 0.5, .saw, 0.07, 0)]) }
    if events & 64 != 0 { play([392, 494, 587, 784, 988].enumerated().map { ($1, $1, 0.2, .square, 0.05, Double($0) * 0.1) }) }
  }

  private func play(_ tones: [Tone]) {
    guard engine.isRunning else { return }
    let rate = format.sampleRate, total = Int(tones.map { $0.wait + $0.length }.max()! * rate)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total))!
    buffer.frameLength = buffer.frameCapacity
    let out = buffer.floatChannelData![0]
    for i in 0..<total { out[i] = 0 }
    for tone in tones {
      let n = Int(tone.length * rate), start = Int(tone.wait * rate)
      let bend = pow(tone.to / tone.from, 1 / Double(n)), fade = pow(0.0001 / tone.volume, 1 / Double(n))
      var step = tone.from / rate, loud = tone.volume, phase = 0.0
      for i in start..<min(total, start + n) {
        let wave = switch tone.shape {
        case .square: phase < 0.5 ? 1.0 : -1
        case .saw: 2 * phase - 1
        case .triangle: 1 - 4 * abs(phase - 0.5)
        }
        out[i] += Float(wave * loud)
        phase += step; phase -= phase.rounded(.down); step *= bend; loud *= fade
      }
    }
    voices[turn].scheduleBuffer(buffer, at: nil, options: .interrupts)
    turn = (turn + 1) % voices.count
  }
}
