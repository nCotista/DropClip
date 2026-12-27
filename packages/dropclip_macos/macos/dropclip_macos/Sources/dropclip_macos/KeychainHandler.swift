import Cocoa
import FlutterMacOS

/// Serves `dropclip/keychain` via `Security.framework` (`KeychainStore`) so
/// private-key wrapping secrets never cross CLI arguments.
final class KeychainHandler: NSObject, FlutterPlugin {
    static let shared = KeychainHandler()
    private let store = KeychainStore()

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "dropclip/keychain", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(shared, channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
            let key = args["key"] as? String,
            !key.isEmpty
        else {
            result(
                FlutterError(
                    code: "BAD_ARGS", message: "keychain call requires non-empty key", details: nil)
            )
            return
        }
        do {
            switch call.method {
            case "read":
                if let bytes = try store.read(service: key) {
                    result(FlutterStandardTypedData(bytes: bytes))
                } else {
                    result(nil)
                }
            case "write":
                guard let payload = args["value"] as? FlutterStandardTypedData else {
                    result(
                        FlutterError(
                            code: "BAD_ARGS", message: "write requires Uint8List value",
                            details: nil))
                    return
                }
                try store.write(service: key, value: payload.data)
                result(nil)
            case "delete":
                try store.delete(service: key)
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        } catch let KeychainStoreError.unexpectedStatus(status) {
            result(
                FlutterError(
                    code: "KEYCHAIN_ERROR", message: "OSStatus \(status)", details: status))
        } catch {
            result(
                FlutterError(
                    code: "KEYCHAIN_ERROR", message: error.localizedDescription, details: nil))
        }
    }
}
