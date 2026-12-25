import Foundation

typealias Cells = UnsafeMutablePointer<Int32>

/// A chamber the bot has already beaten.
struct Room {
  let seed: UInt32, d: Int32, pace: Int32, grade: Int32, par: Int32, path: [UInt8], kinds: Int32, fill: Int32
}

func cells(_ n: Int) -> Cells {
  let p = Cells.allocate(capacity: n)
  p.initialize(repeating: 0, count: n)
  return p
}

/// One world, laid out as rules.blood describes.
final class World {
  static let size = 900
  let w = cells(size)
  let map = UnsafeMutablePointer<UInt8>.allocate(capacity: 384)

  subscript(i: Int) -> Int { Int(w[i]) }

  @discardableResult
  func begin(seed: UInt32, d: Int32, pace: Int32? = nil, kinds: Int32 = 0, fill: Int32 = 0) -> Int32 {
    let carved = t_carve(seed, d, map, 384)
    t_begin(w, Self.size, map, 384, pace ?? carved, Int32(bitPattern: seed))
    t_twist(w, Self.size, kinds, fill)
    return carved
  }

  func tick(_ input: UInt32) { t_tick(w, Self.size, input) }
}

/// Plays chambers with the bot. Use one per thread.
final class Hunter {
  static let width = 30
  let world = World(), out = cells(8), path = UnsafeMutablePointer<UInt8>.allocate(capacity: 700)
  private let scratch = cells(900), beam = cells(900 * width), pool = cells(900 * width * 7), log = cells(700 * width)

  func hunt(seed: UInt32, d: Int32, kinds: Int32) -> Room? {
    let pace = world.begin(seed: seed, d: d, kinds: kinds), foes = world.w[4], v = Self.width
    guard t_hunt(world.w, 900, UInt32(v), scratch, 900, beam, 900 * v, pool, 900 * v * 7, log, 700 * v, path, 700, out, 8) == 1 else { return nil }
    let moves = Array(UnsafeBufferPointer(start: path, count: Int(out[4])))
    let fill = kinds & 4 != 0 ? t_fill(world.w, 900, scratch, 900, path, 700, out[4]) : 0
    return Room(seed: seed, d: d, pace: pace, grade: t_grade(out, 8, foes, pace), par: out[0], path: moves, kinds: kinds, fill: fill)
  }
}

/// Digs out chambers on its own thread and keeps the one nearest the wanted difficulty.
final class Digger {
  private var jobs: [(want: Int32, kinds: Int32, seconds: Double, done: (Room?) -> Void)] = []
  private let lock = NSCondition()

  init() {
    let thread = Thread { [self] in run() }
    thread.stackSize = 8 << 20
    thread.qualityOfService = .userInitiated
    thread.start()
  }

  func ask(_ want: Int32, kinds: Int32, seconds: Double, done: @escaping (Room?) -> Void) {
    lock.lock(); jobs.append((want, kinds, seconds, done)); lock.signal(); lock.unlock()
  }

  private func run() {
    _ = blood_thread_enter()
    let hunter = Hunter()
    while true {
      lock.lock()
      while jobs.isEmpty { lock.wait() }
      let job = jobs.removeFirst()
      lock.unlock()
      var best: Room?
      let start = Date()
      for _ in 0..<400 {
        let d = max(0, min(100, job.want + Int32.random(in: -8...8)))
        guard let room = hunter.hunt(seed: .random(in: 0..<(1 << 31)), d: d, kinds: job.kinds), job.kinds & 4 == 0 || room.fill > 0 else { continue }
        if best == nil || abs(room.grade - job.want) < abs(best!.grade - job.want) { best = room }
        if abs(best!.grade - job.want) <= 2 || Date().timeIntervalSince(start) > job.seconds { break }
      }
      DispatchQueue.main.async { [best] in job.done(best) }
    }
  }
}

/// A fingerprint of many chambers and bot runs, to compare with the web build (see parity.mjs).
func fingerprint() -> String {
  var h: UInt32 = 2166136261
  func mix(_ v: Int32) { h = (h ^ UInt32(bitPattern: v)) &* 16777619 }
  let hunter = Hunter(), again = World()
  var won = 0
  for s in 1...24 {
    let seed = UInt32(s * 104729), d = Int32(s * 4), kinds = Int32(s * 5 % 64)
    let room = hunter.hunt(seed: seed, d: d, kinds: kinds), fill = room?.fill ?? 0
    mix(fill)
    mix(again.begin(seed: seed, d: d, kinds: kinds, fill: fill))
    for i in 0..<384 { mix(Int32(again.map[i])) }
    guard let room else { mix(-1); continue }
    won += 1
    mix(room.par); mix(room.grade)
    for i in 0..<(room.path.count * 12) {
      again.tick(UInt32(room.path[i / 12]))
      if i % 60 == 0 { for k in 0..<900 { mix(again.w[k]) } }
    }
    for k in 0..<900 { mix(again.w[k]) }
  }
  return "won \(won) of 24, fingerprint \(String(h, radix: 16))"
}
