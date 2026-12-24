import SpriteKit

/// The same flow as page.html: dig out a chamber, play it, then choose the next one's difficulty.
final class Game: SKScene {
  enum Phase { case digging, ready, play, pause, over, card }
  private let T: CGFloat = 48
  private let art = Art(), digger = Digger(), world = World(), sound = Sound()
  private var prev = [Int32](repeating: 0, count: 900)
  private var phase = Phase.digging, room: Room?
  private var chamber: Int32 = 1, level: Int32 = 6, best: Int32 = 1, tries: Int32 = 0, total = 0
  private var held: UInt32 = 0, latch: UInt32 = 0, last = 0.0, spare = 0.0, now = 0.0, step = 0
  private var onGo: () -> Void = {}, goal = ""
  private let botPlays = ProcessInfo.processInfo.arguments.contains("-bot")

  private let field = SKNode(), backdrop = SKSpriteNode(), hero = SKSpriteNode(), dig = SKSpriteNode()
  private var tiles: [SKSpriteNode] = [], heals: [SKSpriteNode] = [], foes: [SKSpriteNode] = [], loot: [SKSpriteNode] = []
  private let title = SKLabelNode(), status = SKLabelNode(), hint = SKLabelNode()
  private let cardNode = SKNode(), big = SKLabelNode(), small = SKLabelNode(), button = SKLabelNode()

  /// Lets the Menu button leave the app when nothing is being played.
  var idle: Bool { phase == .card || phase == .pause || phase == .digging }

  override func didMove(to view: SKView) {
    backgroundColor = UIColor(red: 0.227, green: 0.125, blue: 0.075, alpha: 1)
    field.setScale(1.2)
    field.position = CGPoint(x: (1920 - 1152 * 1.2) / 2, y: 1080 - 124)
    addChild(field)
    place(backdrop, z: 0)
    backdrop.size = CGSize(width: 1152, height: 768)
    for i in 0..<384 {
      let tile = SKSpriteNode(), heal = SKSpriteNode()
      place(tile, z: 1); place(heal, z: 2)
      tile.position = CGPoint(x: CGFloat(i % 24) * T, y: -CGFloat(i / 24) * T)
      tile.size = CGSize(width: T, height: T)
      heal.anchorPoint = .zero
      heal.position = CGPoint(x: tile.position.x, y: tile.position.y - T)
      tiles.append(tile); heals.append(heal)
    }
    place(dig, z: 2)
    for _ in 0..<8 {
      let foe = SKSpriteNode(), gold = SKSpriteNode(texture: gold())
      place(foe, z: 3); foe.anchorPoint = Self.feet; foe.size = Self.body.size
      gold.size = CGSize(width: T * 0.6, height: T * 0.6); gold.position = CGPoint(x: -15.6, y: 24)
      foe.addChild(gold); foes.append(foe); loot.append(gold)
    }
    place(hero, z: 4); hero.anchorPoint = Self.feet; hero.size = Self.body.size

    write(title, 40, CGPoint(x: 270, y: 1080 - 104), .left)
    write(status, 36, CGPoint(x: 1650, y: 1080 - 104), .right)
    write(hint, 40, CGPoint(x: 960, y: 56), .center)
    hint.zPosition = 6
    let shade = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 1920, height: 1080))
    shade.fillColor = UIColor(red: 0.176, green: 0.086, blue: 0.043, alpha: 0.8); shade.strokeColor = .clear
    cardNode.addChild(shade); cardNode.zPosition = 10; addChild(cardNode)
    write(big, 96, CGPoint(x: 960, y: 600), .center, in: cardNode)
    write(small, 36, CGPoint(x: 960, y: 520), .center, in: cardNode)
    write(button, 44, CGPoint(x: 960, y: 420), .center, in: cardNode)
    button.fontColor = UIColor(red: 1, green: 0.81, blue: 0.3, alpha: 1)
    if !botPlays, let saved = UserDefaults.standard.array(forKey: "progress") as? [Int] { chamber = Int32(saved[0]); level = Int32(saved[1]); best = Int32(saved[2]) }
    let again = chamber > 1
    show("Scarab Thief", again ? "You’re at chamber \(chamber). Your deepest is \(best)." : "Steal every scarab, then climb out the top. Dig holes to trap the mummies.", again ? "to keep going" : "to play") { [self] in next() }
    sound.music(chamber: chamber)
    if botPlays { onGo() }
  }

  // MARK: Chambers

  private func next() {
    phase = .digging; cardNode.isHidden = true; tries = 0; hint.text = "Digging out the next chamber"
    digger.ask(t_wave(level, chamber), seconds: 0.8) { [self] found in
      guard let found else { next(); return }
      room = found
      begin()
    }
  }

  private func begin() {
    guard let room else { return }
    let ease = botPlays ? 0 : max(0, tries - 2) * 2
    world.begin(seed: room.seed, d: room.d, pace: max(11, room.pace - ease))
    for i in 0..<900 { prev[i] = world.w[i] }
    total = world[2]; latch = 0; step = 0; spare = 0
    backdrop.texture = art.texture("bg(\((chamber - 1) % 4))", CGRect(x: 0, y: 0, width: 1152, height: 768))
    title.text = "Chamber \(chamber)"
    sound.music(chamber: chamber)
    cardNode.isHidden = true
    phase = botPlays ? .play : .ready
  }

  private func show(_ a: String, _ b: String, _ c: String, then: @escaping () -> Void) {
    big.text = a; small.text = b; goal = c; onGo = then; cardNode.isHidden = false; phase = .card
  }

  private func tick() {
    for i in 0..<900 { prev[i] = world.w[i] }
    let input = botPlays ? UInt32(room!.path.indices.contains(step / 12) ? room!.path[step / 12] : 0) : (held & Input.moves) | latch
    latch = 0; step += 1
    world.tick(input)
    sound.effects(world[6], taken: total - world[2])
    guard world[1] != 0 else { return }
    phase = .over
    let won = world[1] == 1
    run(.wait(forDuration: 0.6)) { [self] in
      if won {
        level = t_adjust(level, world.w[0], room!.par, tries, world.w[10])
        chamber += 1; best = max(best, chamber)
        if !botPlays { UserDefaults.standard.set([Int(chamber), Int(level), Int(best)], forKey: "progress") }
        let mine = String(format: "%.1f", Double(world[0]) / 60), bots = String(format: "%.1f", Double(room!.par) / 60)
        show("Chamber \(chamber - 1) cleared", "\(mine) s. The bot took \(bots) s.", "to go deeper") { [self] in next() }
      } else {
        tries += 1
        show("Caught", world[2] > 0 ? "\(world[2]) to go." : "The way out was open.", "to try again") { [self] in begin() }
      }
      if botPlays { run(.wait(forDuration: 2)) { [self] in onGo() } }
    }
  }

  // MARK: Every frame

  override func update(_ time: TimeInterval) {
    let dt = min(0.06, time - last)
    last = time; now = time * 1000
    let input = Input.read(facing: world[18]), hit = input & ~held
    held = input
    if phase == .card { if hit & Input.go != 0 { onGo(); held |= Input.moves } }
    else if hit & Input.restart != 0, room != nil, phase != .over, phase != .digging { if phase == .play, world[0] > 120 { tries += 1 }; begin() }
    else if hit & Input.pause != 0 { phase = phase == .play ? .pause : phase == .pause ? .play : phase }
    else if hit & Input.moves != 0 { if phase == .pause { phase = .play }; latch |= hit & Input.moves }
    if phase == .ready, latch != 0 { phase = .play }
    sound.hush(phase == .pause)
    if phase == .play {
      spare += dt
      while spare >= 1.0 / 60, phase == .play { spare -= 1.0 / 60; tick() }
    }
    field.isHidden = room == nil
    if room != nil { draw(phase == .play ? CGFloat(spare * 60) : 1) }
    switch phase {
    case .ready: hint.text = "Move to start"
    case .pause: hint.text = "Paused"
    case .play, .over: hint.text = botPlays ? "Bot playing" : ""
    case .card: hint.text = ""; button.text = "Press \(Input.goName) \(goal)"
    case .digging: break
    }
  }

  func resume() { sound.resume() }
  func suspend() { sound.suspend(); if phase == .play, !botPlays { phase = .pause } }

  // MARK: Drawing

  private static let body = CGRect(x: -64, y: -96, width: 144, height: 128)
  private static let feet = CGPoint(x: 64.0 / 144, y: 32.0 / 128)

  private func place(_ n: SKSpriteNode, z: CGFloat) { n.anchorPoint = CGPoint(x: 0, y: 1); n.zPosition = z; field.addChild(n) }

  private func write(_ n: SKLabelNode, _ size: CGFloat, _ at: CGPoint, _ side: SKLabelHorizontalAlignmentMode, in parent: SKNode? = nil) {
    let base = UIFont.systemFont(ofSize: size, weight: .heavy)
    n.fontName = UIFont(descriptor: base.fontDescriptor.withDesign(.rounded)!, size: size).fontName
    n.fontSize = size; n.position = at; n.horizontalAlignmentMode = side; n.zPosition = 1
    n.fontColor = UIColor(red: 1, green: 0.94, blue: 0.76, alpha: 1)
    (parent ?? self).addChild(n)
  }

  private func square(_ call: String, time: Double = 0) -> SKTexture { art.texture(call, CGRect(x: 0, y: 0, width: T, height: T), time: time) }
  private func gold() -> SKTexture { square("gold(24,27)") }

  private func draw(_ a: CGFloat) {
    for i in 0..<384 {
      let kind = world[100 + i], hole = world[500 + i], c = i % 24, r = i / 24, tile = tiles[i], heal = heals[i]
      let full = kind == 7 ? "crumb(0,0,\(c % 5),\(r % 5),\(min(0, hole)))" : "brick(0,0,\((c * 3 + r) % 5 * 2 % 5),0)"
      var look: SKTexture?, rise: CGFloat = 0
      switch kind {
      case 1, 7:
        if hole > 0 { look = kind == 1 ? square("hole(0,0)") : nil; if hole < 70 { rise = CGFloat(70 - hole) / 70 } }
        else { look = square(kind == 7 ? "crumb(0,0,0,0,\(hole))" : full, time: hole < 0 ? Double(-hole % 2) * 28 : 0) }
      case 2: look = square("stone(0,0,\(c % 2))")
      case 3: look = square("ladder(0,0)")
      case 4: look = square("rope(0,0)")
      case 5: look = gold(); tile.position.y = -CGFloat(r) * T - CGFloat(sin(now / 300 + Double(c)) * 2)
      default: break
      }
      tile.isHidden = look == nil
      if let look, tile.texture !== look { tile.texture = look }
      if kind != 5 { tile.position.y = -CGFloat(r) * T }
      heal.isHidden = rise == 0
      if rise > 0 {
        heal.texture = SKTexture(rect: CGRect(x: 0, y: 0, width: 1, height: rise), in: square(kind == 7 ? "crumb(0,0,0,0,0)" : full))
        heal.size = CGSize(width: T, height: T * rise)
      }
    }
    dig.isHidden = world[8] == 0
    if world[8] > 0 {
      let deep = max(0.02, CGFloat(9 - world[8]) / 9), at = world[9]
      dig.texture = SKTexture(rect: CGRect(x: 0, y: 1 - deep, width: 1, height: deep), in: square("hole(0,0)"))
      dig.size = CGSize(width: T, height: T * deep)
      dig.position = CGPoint(x: CGFloat(at % 24) * T, y: -CGFloat(at / 24) * T)
    }
    for (i, foe) in foes.enumerated() {
      foe.isHidden = i >= world[4]
      if foe.isHidden { continue }
      let o = 24 + i * 8, mode = world[o + 3], trapped = mode == 2, climbing = mode == 4 || mode == 5
      let beat = Int((now / 90 + Double(i * 2)) / (2 * .pi) * 12) % 12, swing = Double(beat) / 12 * 2 * .pi
      foe.texture = art.texture("foe({i:0,trap:\(trapped),up:\(climbing),s:\(trapped ? 0 : sin(swing))})", Self.body, time: swing * 90)
      foe.position = spot(o, a)
      if trapped { foe.position.y -= 5; if world[o + 4] < 60 { foe.position.x += sin(now / 25) * 3 } }
      foe.xScale = world[o + 2] < 0 ? -1 : 1
      loot[i].isHidden = world[o + 5] == 0
    }
    hero.isHidden = world[1] == 2
    let mode = world[19], going = world[23] != 0 && phase == .play, beat = Int(now / 55 / (2 * .pi) * 12) % 12
    let swing = going ? sin(Double(beat) / 12 * 2 * .pi) : 0
    hero.texture = art.texture("hero({go:\(going),s:\(swing),up:\(mode == 4 || mode == 5),dig:\(world[8] > 0)})", Self.body, time: Double(beat % 6) * 60)
    hero.position = spot(16, a)
    hero.xScale = world[18] < 0 ? -1 : 1
    status.text = "\(total - world[2]) of \(total)    " + String(format: "%.1f", Double(world[0]) / 60)
  }

  /// Where an actor's feet are, eased between the last two ticks unless it jumped.
  private func spot(_ o: Int, _ a: CGFloat) -> CGPoint {
    let x0 = CGFloat(prev[o]), y0 = CGFloat(prev[o + 1]), x1 = CGFloat(world[o]), y1 = CGFloat(world[o + 1])
    let k = abs(x1 - x0) > 480 || abs(y1 - y0) > 480 ? 1 : a
    return CGPoint(x: (x0 + (x1 - x0) * k) / 10 + 24, y: -((y0 + (y1 - y0) * k) / 10 + 48))
  }
}
