import GameController

/// Controller, Siri Remote and keyboard state, read once per frame.
struct Input {
  static let left: UInt32 = 1, right: UInt32 = 2, up: UInt32 = 4, down: UInt32 = 8, digLeft: UInt32 = 16, digRight: UInt32 = 32
  static let go: UInt32 = 64, pause: UInt32 = 128, restart: UInt32 = 256, skip: UInt32 = 512, moves: UInt32 = 63

  /// What the `go` button is called on whatever is connected.
  static var goName: String {
    #if targetEnvironment(simulator)
    return "Enter"  // the simulator always reports a made-up gamepad
    #else
    if let pad = GCController.controllers().lazy.compactMap(\.extendedGamepad).first {
      return pad is GCDualSenseGamepad || pad is GCDualShockGamepad ? "✕" : "A"
    }
    return GCKeyboard.coalesced != nil ? "Enter" : "the clickpad"
    #endif
  }

  /// What the `skip` button is called.
  static var skipName: String {
    switch goName { case "✕": "△"; case "A": "Y"; case "Enter": "S"; default: "Play/Pause" }
  }

  private static func aim(_ pad: GCControllerDirectionPad) -> UInt32 {
    let x = pad.xAxis.value, y = pad.yAxis.value
    if hypotf(x, y) < 0.5 { return 0 }
    return abs(x) > abs(y) ? (x < 0 ? left : right) : (y < 0 ? down : up)
  }

  /// Set when Back is pressed on the Siri Remote. A quick press can fall between two frames, so it can't be polled.
  private static var back = false
  /// Which way Play/Pause is digging while held. Digging turns the thief around, so this can't follow `facing`.
  private static var behind: UInt32 = 0

  /// `facing` is -1 or 1. On the Siri Remote the center digs that way and Play/Pause digs the other way.
  static func read(facing: Int) -> UInt32 {
    var m: UInt32 = 0, turn = false
    for c in GCController.controllers() {
      if let p = c.extendedGamepad {
        m |= aim(p.dpad) | aim(p.leftThumbstick)
        if p.buttonX.isPressed || p.leftShoulder.isPressed || p.leftTrigger.isPressed { m |= digLeft }
        if p.buttonB.isPressed || p.rightShoulder.isPressed || p.rightTrigger.isPressed { m |= digRight }
        if p.buttonA.isPressed { m |= go }
        if p.buttonY.isPressed { m |= skip }
        if p.buttonMenu.isPressed { m |= pause }
        if p.buttonOptions?.isPressed == true { m |= restart }
      } else if let p = c.microGamepad {
        // Button A is a press anywhere, ring included. The first Siri Remote has no ring, so it moves by touch.
        let ring = p.dpads[GCInputDirectionalCardinalDpad], center = p.buttons[GCInputDirectionalCenterButton]
        m |= aim(ring ?? p.dpad)
        if p.buttonA.isPressed { m |= go }
        if (ring == nil ? p.buttonA : center)?.isPressed == true { m |= facing < 0 ? digLeft : digRight }
        if p.buttonX.isPressed { m |= skip; turn = true }
        if p.buttonMenu.pressedChangedHandler == nil { p.buttonMenu.pressedChangedHandler = { _, _, down in if down { back = true } } }
      }
    }
    behind = !turn ? 0 : behind != 0 ? behind : facing < 0 ? digRight : digLeft
    m |= behind
    if back { back = false; m |= pause }
    if let k = GCKeyboard.coalesced?.keyboardInput {
      let keys: [(GCKeyCode, UInt32)] = [(.leftArrow, left), (.rightArrow, right), (.upArrow, up), (.downArrow, down), (.keyZ, digLeft), (.keyX, digRight), (.returnOrEnter, go), (.keyP, pause), (.keyR, restart), (.keyS, skip)]
      for (code, bit) in keys where k.button(forKeyCode: code)?.isPressed == true { m |= bit }
    }
    return m
  }
}
