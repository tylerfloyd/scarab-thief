import GameController
import SpriteKit

@main
final class App: UIResponder, UIApplicationDelegate {
  override init() {
    if CommandLine.arguments.contains("-fingerprint") { print(fingerprint()); exit(0) }
    super.init()
  }

  func application(_ app: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
    let config = UISceneConfiguration(name: nil, sessionRole: session.role)
    config.delegateClass = Screen.self
    return config
  }
}

final class Screen: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  private let stage = Stage()

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let scene = scene as? UIWindowScene else { return }
    window = UIWindow(windowScene: scene)
    window?.rootViewController = stage
    window?.makeKeyAndVisible()
    UIApplication.shared.isIdleTimerDisabled = true
  }

  func sceneWillResignActive(_ scene: UIScene) { stage.game.suspend() }
  func sceneDidBecomeActive(_ scene: UIScene) { stage.game.resume() }
}

/// Keeps controller buttons for the game, so B digs instead of leaving the app.
final class Stage: GCEventViewController, SKSceneDelegate {
  let game = Game(size: CGSize(width: 1920, height: 1080))

  override func loadView() { view = SKView(frame: UIScreen.main.bounds) }

  override func viewDidLoad() {
    super.viewDidLoad()
    controllerUserInteractionEnabled = false
    game.scaleMode = .aspectFit
    game.delegate = self
    (view as! SKView).ignoresSiblingOrder = true
    (view as! SKView).presentScene(game)
  }

  func didFinishUpdate(for scene: SKScene) {
    if controllerUserInteractionEnabled != game.idle { controllerUserInteractionEnabled = game.idle }
  }
}
