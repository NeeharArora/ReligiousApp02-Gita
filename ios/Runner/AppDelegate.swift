import Flutter
import StoreKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    AppStoreChannel.connect(engineBridge.applicationRegistrar.messenger())
  }
}

/// Apple's side of the shop. The other end is `AppStoreShop` in shop.dart, which decides
/// what the answers mean.
@MainActor
enum AppStoreChannel {
  static func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "verse_app/shop", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      Task { await answer(call, result) }
    }
    // Runs as long as the app does. It reports purchases approved later or cut
    // short.
    Task {
      for await update in Transaction.updates {
        if case .verified(let transaction) = update { await transaction.finish() }
        channel.invokeMethod("changed", arguments: nil)
      }
    }
  }

  private static func answer(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) async {
    let id = call.arguments as? String ?? ""
    do {
      switch call.method {
      case "offer":
        let found = try await offer(id)
        result(found)
      case "buy":
        let outcome = try await buy(id)
        result(outcome)
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(
        FlutterError(code: code(of: error), message: error.localizedDescription, details: nil))
    }
  }

  private static func code(of error: Error) -> String {
    if let error = error as? StoreKitError {
      switch error {
      case .userCancelled: return "cancelled"
      case .networkError: return "no_answer"
      default: return "failed"
      }
    }
    if let error = error as? Product.PurchaseError, case .purchaseNotAllowed = error {
      return "not_allowed"
    }
    return "failed"
  }

  /// Without a price the App Store does not offer it.
  private static func offer(_ id: String) async throws -> [String: Any] {
    var offer: [String: Any] = ["canPay": AppStore.canMakePayments]
    if let product = try await Product.products(for: [id]).first {
      offer["price"] = product.displayPrice
    }
    return offer
  }

  /// A coffee unlocks nothing, so it is finished as soon as Apple confirms it.
  /// Only then can the person buy another.
  private static func buy(_ id: String) async throws -> String {
    let products = try await Product.products(for: [id])
    guard let product = products.first else { throw Product.PurchaseError.productUnavailable }
    guard let scene = currentScene else { throw StoreKitError.unknown }
    switch try await product.purchase(confirmIn: scene) {
    case .success(let verification):
      // Throws if Apple's signature is wrong.
      let transaction = try verification.payloadValue
      await transaction.finish()
      return "bought"
    case .pending:
      return "pending"
    case .userCancelled:
      return "cancelled"
    @unknown default:
      return "cancelled"
    }
  }

  /// The window that Apple's own sheets open on.
  private static var currentScene: UIWindowScene? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
  }
}
