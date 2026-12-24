import JavaScriptCore
import SpriteKit

/// Runs the website's art.js against a stand-in canvas that records each shape, then paints
/// the shapes into textures. Both versions of the game share one set of drawings this way.
final class Art {
  private let js = JSContext()!
  private var cache: [String: SKTexture] = [:]

  init() {
    js.exceptionHandler = { _, e in fatalError("art.js: \(e!)") }
    js.evaluateScript("""
      const CALM=false;
      function recorder(){let path=[];const ops=[],paint=(kind,style,o)=>ops.push([kind,style,o.globalAlpha,path.slice(),o.lineWidth]);
        const grad=(...c)=>({c,s:[],addColorStop(a,b){this.s.push([a,b])}});
        return{ops,globalAlpha:1,lineWidth:1,beginPath(){path=[]},closePath(){path.push(['z'])},moveTo(...a){path.push(['m',...a])},lineTo(...a){path.push(['l',...a])},
          arc(x,y,r){path.push(['e',x,y,r,r,0])},ellipse(x,y,a,b,q){path.push(['e',x,y,a,b,q])},roundRect(...a){path.push(['r',...a])},
          fillRect(x,y,w,h){const p=path;path=[['r',x,y,w,h,0]];paint('fill',this.fillStyle,this);path=p},
          fill(){paint('fill',this.fillStyle,this)},stroke(){paint('stroke',this.strokeStyle,this)},createLinearGradient:grad,createRadialGradient:grad}}
      """)
    js.evaluateScript(try! String(contentsOf: Bundle.main.url(forResource: "art", withExtension: "js")!, encoding: .utf8))
  }

  /// Paints `call` into a texture that covers `area`, in the website's canvas units.
  func texture(_ call: String, _ area: CGRect, time: Double = 0) -> SKTexture {
    let key = "\(call)|\(time)"
    if let hit = cache[key] { return hit }
    let json = js.evaluateScript("g=recorder();now=\(time);TOMB.\(call);JSON.stringify(g.ops)")!.toString()!
    let ops = try! JSONSerialization.jsonObject(with: Data(json.utf8)) as! [[Any]]
    let format = UIGraphicsImageRendererFormat()
    format.scale = 2
    let image = UIGraphicsImageRenderer(size: area.size, format: format).image { r in
      r.cgContext.translateBy(x: -area.minX, y: -area.minY)
      for op in ops { paint(op, r.cgContext) }
    }
    let made = SKTexture(image: image)
    cache[key] = made
    return made
  }

  private func paint(_ op: [Any], _ c: CGContext) {
    let path = CGMutablePath()
    for step in op[3] as! [[Any]] {
      let n = step.dropFirst().map { CGFloat(truncating: $0 as! NSNumber) }
      switch step[0] as! String {
      case "m": path.move(to: CGPoint(x: n[0], y: n[1]))
      case "l": path.addLine(to: CGPoint(x: n[0], y: n[1]))
      case "z": path.closeSubpath()
      case "r": path.addPath(UIBezierPath(roundedRect: CGRect(x: n[0], y: n[1], width: n[2], height: n[3]), cornerRadius: n[4]).cgPath)
      default:
        let turn = CGAffineTransform(translationX: n[0], y: n[1]).rotated(by: n[4])
        path.addEllipse(in: CGRect(x: -n[2], y: -n[3], width: n[2] * 2, height: n[3] * 2), transform: turn)
      }
    }
    c.saveGState()
    defer { c.restoreGState() }
    c.setAlpha(CGFloat(truncating: op[2] as! NSNumber))
    c.addPath(path)
    if op[0] as! String == "stroke" {
      c.setLineWidth(CGFloat(truncating: op[4] as! NSNumber))
      c.setLineCap(.round); c.setLineJoin(.round)
      c.setStrokeColor(color(op[1] as! String)); c.strokePath()
    } else if let flat = op[1] as? String {
      c.setFillColor(color(flat)); c.fillPath()
    } else {
      let grad = op[1] as! [String: Any], at = (grad["c"] as! [NSNumber]).map { CGFloat(truncating: $0) }, stops = grad["s"] as! [[Any]]
      let blend = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops.map { color($0[1] as! String) } as CFArray, locations: stops.map { CGFloat(truncating: $0[0] as! NSNumber) })!
      c.clip()
      if at.count == 4 { c.drawLinearGradient(blend, start: CGPoint(x: at[0], y: at[1]), end: CGPoint(x: at[2], y: at[3]), options: [.drawsAfterEndLocation]) }
      else { c.drawRadialGradient(blend, startCenter: CGPoint(x: at[0], y: at[1]), startRadius: at[2], endCenter: CGPoint(x: at[3], y: at[4]), endRadius: at[5], options: []) }
    }
  }

  private func color(_ s: String) -> CGColor {
    if s.hasPrefix("#") {
      let v = Int(s.dropFirst(), radix: 16)!
      return UIColor(red: CGFloat(v >> 16) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1).cgColor
    }
    let n = s.split(whereSeparator: { "rgba(,) ".contains($0) }).map { CGFloat(Double($0)!) }
    return UIColor(red: n[0] / 255, green: n[1] / 255, blue: n[2] / 255, alpha: n[3]).cgColor
  }
}
