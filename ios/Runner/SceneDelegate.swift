import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var privacyCover: UIView?

  override func sceneWillResignActive(_ scene: UIScene) {
    showPrivacyCover()
    super.sceneWillResignActive(scene)
  }

  override func sceneDidEnterBackground(_ scene: UIScene) {
    showPrivacyCover()
    super.sceneDidEnterBackground(scene)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    hidePrivacyCover()
  }

  func showPrivacyCover() {
    guard let window = window, privacyCover == nil else { return }

    let cover = UIView(frame: window.bounds)
    cover.backgroundColor = UIColor(red: 16 / 255, green: 37 / 255, blue: 30 / 255, alpha: 1)
    cover.isOpaque = true
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.accessibilityIdentifier = "native-privacy-cover"
    window.addSubview(cover)
    privacyCover = cover
  }

  func hidePrivacyCover() {
    privacyCover?.removeFromSuperview()
    privacyCover = nil
  }
}
