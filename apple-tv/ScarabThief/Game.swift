import SpriteKit

/// The same flow as page.html: dig out a chamber, play it, then choose the next one's difficulty.
final class Game: SKScene {
  enum Phase { case digging, ready, play, pause, over, card }
  private let T: CGFloat = 48
  private let art = Art(), digger = Digger(), world = World(), sound = Sound()
  private var prev = [Int32](repeating: 0, count: 900)
  private var phase = Phase.digging, room: Room?, dug: Room?
  private var chamber: Int32 = 1, level: Int32 = 6, best: Int32 = 1, tries: Int32 = 0, total = 0
  private var held: UInt32 = 0, latch: UInt32 = 0, last = 0.0, spare = 0.0, now = 0.0, step = 0
  private var onGo: () -> Void = {}, goal = ""
  private let botPlays = ProcessInfo.processInfo.arguments.contains("-bot")

  /// How much of the screen is left on each side of the chamber, in its units.
  private static let side: CGFloat = (1920 * 768 / 1080 - 1152) / 2
  private let wings = [SKSpriteNode(), SKSpriteNode()]
  private let field = SKNode(), backdrop = SKSpriteNode(), hero = SKSpriteNode(), dig = SKSpriteNode()
  private var tiles: [SKSpriteNode] = [], heals: [SKSpriteNode] = [], foes: [SKSpriteNode] = [], loot: [SKSpriteNode] = []
  private let title = SKLabelNode(), status = SKLabelNode(), hint = SKLabelNode(), policy = SKLabelNode()
  private let cardNode = SKNode(), big = SKLabelNode(), small = SKLabelNode(), button = SKLabelNode()

  private let sand = SKSpriteNode(), crest = SKSpriteNode(color: UIColor(red: 0.95, green: 0.8, blue: 0.52, alpha: 0.45), size: CGSize(width: 1152, height: 4)), shade = SKSpriteNode(), curse = SKSpriteNode()
  private var eyes: [SKSpriteNode] = []
  private var plates: [(SKLabelNode, SKShapeNode)] = []
  /// By twist: 1 dark, 2 cursed scarab, 4 rising sand, 8 sleepers, 16 sprinter, 32 Pharaoh. The same words as page.html.
  private static let twists: [Int32: (String, String)] = [
    1: ("Lights out", "Look around, then move"), 2: ("One scarab is cursed", "Take the red one and the mummies speed up"),
    3: ("Lights out, and one scarab is cursed", "Look around, then move"), 4: ("The sand is rising", "Get the low scarabs before the sand does"),
    5: ("Lights out, and the sand is rising", "Look around, then move"), 6: ("Rising sand and a cursed scarab", "Start low, and mind the red one"),
    8: ("Some mummies are asleep", "Digging wakes them, and so does walking by"), 16: ("One mummy is a sprinter", "The red headband charges in a straight line"),
    32: ("The Pharaoh walks", "Walls won’t stop him. Taking a scarab will, for a moment"), 9: ("Lights out, and something is asleep", "Remember where they lie"),
    24: ("Sleepers and a sprinter", "Tread lightly, and mind the red headband"), 10: ("Sleepers and a cursed scarab", "Tread lightly, and mind the red one"),
    33: ("The Pharaoh walks in the dark", "Taking a scarab stuns him for a moment"),
  ]

  /// Lets the Menu button leave the app when nothing is being played.
  var idle: Bool { phase == .card || phase == .pause || phase == .digging }

  override func didMove(to view: SKView) {
    backgroundColor = UIColor(red: 0.227, green: 0.125, blue: 0.075, alpha: 1)
    field.setScale(1080 / 768)
    field.position = CGPoint(x: Self.side * 1080 / 768, y: 1080)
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
    // The chamber is 3:2, so solid rock and more sky fill the rest of the screen.
    for (i, wing) in wings.enumerated() {
      place(wing, z: 0); wing.size = CGSize(width: Self.side, height: 768); wing.xScale = -1
      wing.position.x = i == 0 ? 0 : 1152 + Self.side
    }
    for r in 3..<16 { for c in [-3, -2, -1, 24, 25, 26] {
      let rock = SKSpriteNode(texture: square("stone(0,0,\(abs(c + r) % 2))")); place(rock, z: 1)
      rock.size = CGSize(width: T, height: T); rock.position = CGPoint(x: CGFloat(c) * T, y: -CGFloat(r) * T)
    } }
    place(dig, z: 2)
    for _ in 0..<8 {
      let foe = SKSpriteNode(), gold = SKSpriteNode(texture: gold())
      place(foe, z: 3); foe.anchorPoint = Self.feet; foe.size = Self.body.size
      gold.size = CGSize(width: T * 0.6, height: T * 0.6); gold.position = CGPoint(x: -15.6, y: 24)
      foe.addChild(gold); foes.append(foe); loot.append(gold)
      let pair = SKSpriteNode(); pair.size = CGSize(width: 12, height: 6); pair.position = CGPoint(x: 5, y: 39); pair.zPosition = 3
      foe.addChild(pair); eyes.append(pair)
    }
    place(hero, z: 4); hero.anchorPoint = Self.feet; hero.size = Self.body.size

    place(curse, z: 0.5); curse.anchorPoint = CGPoint(x: 0.5, y: 0.5); curse.size = CGSize(width: 80, height: 80)
    curse.texture = Self.glow(80, from: 0, UIColor(red: 1, green: 0.24, blue: 0.12, alpha: 0.6), .clear)
    sand.anchorPoint = CGPoint(x: 0, y: 1); sand.texture = art.texture("sand()", CGRect(x: 0, y: -10, width: 1152, height: 650)); sand.size = CGSize(width: 1152, height: 650)
    // Sand and darkness are cut to the picture. The torch is a hole in a dark sheet that moves with the player.
    let frame = SKCropNode(), mask = SKSpriteNode(color: .white, size: CGSize(width: 1152 + 2 * Self.side, height: 768))
    mask.anchorPoint = CGPoint(x: 0, y: 1); mask.position.x = -Self.side; frame.maskNode = mask; frame.zPosition = 4.5; field.addChild(frame); frame.addChild(sand)
    let night = UIColor(red: 0.047, green: 0.024, blue: 0.055, alpha: 0.96)
    shade.texture = Self.glow(2700, from: 60, night.withAlphaComponent(0), night, to: 225); shade.size = CGSize(width: 2700, height: 2700); shade.zPosition = 0.5; frame.addChild(shade)
    crest.anchorPoint = CGPoint(x: 0, y: 1); crest.zPosition = 0.6; frame.addChild(crest)

    write(title, 40, CGPoint(x: 110, y: 1080 - 84), .left)
    write(status, 36, CGPoint(x: 1810, y: 1080 - 84), .right)
    write(hint, 40, CGPoint(x: 960, y: 76), .center)
    for n in [title, status, hint] {
      let plate = SKShapeNode(); plate.fillColor = UIColor(red: 0.1, green: 0.05, blue: 0.03, alpha: 0.72); plate.strokeColor = .clear; plate.zPosition = -0.1
      n.zPosition = n === hint ? 7 : 5.3; n.addChild(plate); plates.append((n, plate))  // the Pharaoh, at 5.6, walks in front of the top two
    }
    let shade = SKShapeNode(rect: CGRect(x: 0, y: 0, width: 1920, height: 1080))
    shade.fillColor = UIColor(red: 0.176, green: 0.086, blue: 0.043, alpha: 0.8); shade.strokeColor = .clear
    cardNode.addChild(shade); cardNode.zPosition = 10; addChild(cardNode)
    write(big, 96, CGPoint(x: 960, y: 600), .center, in: cardNode)
    write(small, 36, CGPoint(x: 960, y: 520), .center, in: cardNode)
    write(button, 44, CGPoint(x: 960, y: 420), .center, in: cardNode)
    write(policy, 28, CGPoint(x: 960, y: 70), .center, in: cardNode)
    policy.text = "Collects no data. Privacy and help: scarabthief.com/privacy"
    button.fontColor = UIColor(red: 1, green: 0.81, blue: 0.3, alpha: 1)
    if botPlays { chamber = Int32(max(1, UserDefaults.standard.integer(forKey: "chamber"))) }  // for testing: -bot -chamber 5
    if !botPlays, let saved = UserDefaults.standard.array(forKey: "progress") as? [Int] { chamber = Int32(saved[0]); level = Int32(saved[1]); best = Int32(saved[2]) }
    let again = chamber > 1
    show("Scarab Thief", again ? "You’re at chamber \(chamber). Your deepest is \(best)." : "Steal every scarab, then climb out the top. Dig holes to trap the mummies.", again ? "to keep going" : "to play") { [self] in next() }
    prepare()
    sound.music(chamber: chamber)
    if botPlays { onGo() }
  }

  // MARK: Chambers

  /// Starts on the next chamber while a card is up, so it's ready when the player is.
  private func prepare() {
    digger.ask(t_wave(level, chamber), kinds: t_twists(chamber), seconds: 0.8) { [self] found in
      guard let found else { prepare(); return }
      dug = found
      if phase == .digging { enter() }
    }
  }

  private func next() {
    phase = .digging; cardNode.isHidden = true; tries = 0; hint.text = "Digging out the next chamber"
    if dug != nil { enter() }
  }

  private func enter() {
    room = dug; dug = nil
    begin()
  }

  /// Whether to offer a way past a chamber.
  private var stuck: Bool { world[1] == 2 && tries >= 3 }

  /// Moves on to a new chamber of the same number, a little easier.
  private func skip() {
    level = t_adjust(level, room!.par * 9, room!.par, 3, 0)
    if !botPlays { UserDefaults.standard.set([Int(chamber), Int(level), Int(best)], forKey: "progress") }
    prepare(); next()
  }

  private func begin() {
    guard let room else { return }
    let ease = botPlays ? 0 : max(0, tries - 2) * 2
    world.begin(seed: room.seed, d: room.d, pace: max(11, room.pace - ease), kinds: room.kinds, fill: room.fill)
    for i in 0..<900 { prev[i] = world.w[i] }
    total = world[2]; latch = 0; step = 0; spare = 0
    let wall = art.texture("bg(\((chamber - 1) % 4))", CGRect(x: 0, y: 0, width: 1152, height: 768)), strip = Self.side / 1152
    backdrop.texture = wall
    for (i, wing) in wings.enumerated() { wing.texture = SKTexture(rect: CGRect(x: i == 0 ? 0 : 1 - strip, y: 0, width: strip, height: 1), in: wall) }
    title.text = "Chamber \(chamber)" + (Self.twists[room.kinds].map { "   \($0.0)" } ?? "")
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
        show(room!.kinds & 32 != 0 ? "You robbed the Pharaoh" : "Chamber \(chamber - 1) cleared", "\(mine) s. The bot took \(bots) s.", "to go deeper") { [self] in next() }
        prepare()
      } else {
        tries += 1
        let sunk = world[6] & 3072
        show(sunk != 0 ? "Buried" : "Caught", sunk & 2048 != 0 ? "The sand caught up with you." : sunk != 0 ? "The sand took a scarab. Get the low ones first." : world[2] > 0 ? "\(world[2]) to go." : "The way out was open.", "to try again") { [self] in begin() }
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
    if phase == .card { if hit & Input.go != 0 { onGo(); held |= Input.moves } else if hit & Input.skip != 0, stuck { skip() } }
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
    case .ready: hint.text = Self.twists[room!.kinds]?.1 ?? (Input.goName == "the clickpad" ? "Press the ring to move, the center to dig ahead, Play/Pause to dig behind" : "Move to start")
    case .pause: hint.text = "Paused"
    case .play, .over: hint.text = botPlays ? "Bot playing" : ""
    case .card: hint.text = ""; policy.isHidden = room != nil; button.text = "Press \(Input.goName) \(goal)" + (stuck ? ", or \(Input.skipName) to skip this chamber" : "")
    case .digging: break
    }
    for (n, plate) in plates {
      let w = n.frame.width, left = n === title ? 0 : n === status ? -w : -w / 2
      plate.isHidden = n.text?.isEmpty != false
      if plate.userData?["w"] as? CGFloat != w { plate.userData = ["w": w]; plate.path = CGPath(roundedRect: CGRect(x: left - 20, y: -16, width: w + 40, height: 60), cornerWidth: 18, cornerHeight: 18, transform: nil) }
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
  private func gold(cursed: Bool = false) -> SKTexture { square("gold(24,27,0,\(cursed))") }

  /// A round fade from `a` inside to `b` outside.
  private static func glow(_ size: CGFloat, from: CGFloat, _ a: UIColor, _ b: UIColor, to: CGFloat? = nil) -> SKTexture {
    let format = UIGraphicsImageRendererFormat()
    format.scale = size > 1000 ? 0.4 : 1
    return SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image { r in
      let blend = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [a.cgColor, b.cgColor] as CFArray, locations: [0, 1])!, mid = CGPoint(x: size / 2, y: size / 2)
      r.cgContext.drawRadialGradient(blend, startCenter: mid, startRadius: from, endCenter: mid, endRadius: to ?? size / 2, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    })
  }

  private func draw(_ a: CGFloat) {
    let night = room!.kinds & 1 != 0 && !botPlays ? min(1, CGFloat(world[0]) / 90) : 0, torch = spot(16, a)
    func lit(_ p: CGPoint) -> Bool { hypot(p.x - torch.x, p.y - torch.y - 28) < 150 }
    shade.isHidden = night == 0; shade.alpha = night
    shade.position = CGPoint(x: torch.x, y: torch.y + 28)
    sand.isHidden = world[15] == 0 || world[0] <= 480
    sand.position.y = 10 - CGFloat(t_sand(world.w, 900)) / 10
    crest.isHidden = sand.isHidden || night == 0; crest.position.y = sand.position.y - 10
    curse.isHidden = world[14] <= 0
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
      case 5: 
        look = gold(cursed: world[14] == i + 1); tile.position.y = -CGFloat(r) * T - CGFloat(sin(now / 300 + Double(c)) * 2)
        if world[14] == i + 1 { curse.position = CGPoint(x: tile.position.x + 24, y: tile.position.y - 27); curse.setScale(1 + CGFloat(sin(now / 200)) * 0.12) }
      default: break
      }
      let glint = kind == 5 && night > 0 && !lit(CGPoint(x: tile.position.x + 24, y: tile.position.y - 27))
      tile.zPosition = glint ? 5.5 : 1; tile.alpha = glint ? 1 - 0.65 * night : 1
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
      let kind = world[88 + i], nerve = world[484 + i], out = world[o + 4] > 0
      foe.zPosition = kind == 3 ? 5.6 : 3; foe.zRotation = 0; foe.alpha = 1
      foe.xScale = world[o + 2] < 0 ? -1 : 1; foe.yScale = 1
      loot[i].isHidden = world[o + 5] == 0
      eyes[i].isHidden = night == 0 || kind == 3 || (kind == 1 && nerve == 0) || lit(spot(o, a))
      eyes[i].texture = art.texture("eyes(\(world[14] < 0))", CGRect(x: 0, y: 0, width: 12, height: 6))
      if kind == 3 {
        foe.texture = art.texture("king({out:\(out)})", Self.body, time: Double(Int(now / 260 / (2 * .pi) * 24) % 24) / 24 * 2 * .pi * 260)
        foe.position = spot(o, a); foe.xScale *= 1.15; foe.yScale = 1.15; foe.alpha = out ? 0.55 : 1
        continue
      }
      if kind == 1 {
        foe.texture = art.texture("sleeper({up:\(nerve == 0 ? 0 : Double(45 - nerve) / 45)})", Self.body, time: nerve == 0 ? Double(Int(now / 90) % 42) * 90 : 0)
        foe.position = spot(o, a)
        if nerve > 0 { foe.position.x += sin(now / 18) * 2 }
        continue
      }
      let beat = Int((now / 90 + Double(i * 2)) / (2 * .pi) * 12) % 12, swing = Double(beat) / 12 * 2 * .pi
      foe.texture = art.texture("foe({i:0,trap:\(trapped),swift:\(kind == 2),mad:\(world[14] < 0),up:\(climbing),s:\(trapped ? 0 : sin(swing))})", Self.body, time: swing * 90)
      foe.position = spot(o, a)
      if trapped { foe.position.y -= 5; if world[o + 4] < 60 { foe.position.x += sin(now / 25) * 3 } }
      if kind == 2, nerve > 0 {
        if nerve > 100 { foe.zRotation = -0.28 * foe.xScale } else { foe.position.x += sin(now / 18) * 2 }
      }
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
