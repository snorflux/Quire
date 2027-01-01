import Flutter
import UIKit
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pendingFiles: [String] = []
  private var shareSink: FlutterEventSink?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.isFileURL {
      if let sink = shareSink {
        sink([url.path])
      } else {
        pendingFiles.append(url.path)
      }
      return true
    }
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()

    // iOS prohibits repurposing hardware volume buttons for page turns.
    FlutterMethodChannel(name: "dev.sunreader/hardware_keys", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "isSupported": result(false)
        case "setVolumeKeyInterception": result(false)
        default: result(FlutterMethodNotImplemented)
        }
      }

    // iOS enforces app sandboxing; broad background folder scanning is unsupported.
    FlutterMethodChannel(name: "dev.sunreader/folder_watcher", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "isSupported": result(false)
        default: result(FlutterMethodNotImplemented)
        }
      }

    FlutterMethodChannel(name: "dev.sunreader/share_intent", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "consumeInitialFiles" else {
          result(FlutterMethodNotImplemented)
          return
        }
        let items = self?.pendingFiles ?? []
        self?.pendingFiles.removeAll()
        result(items)
      }

    FlutterEventChannel(name: "dev.sunreader/share_intent_events", binaryMessenger: messenger)
      .setStreamHandler(ShareStreamHandler(onListen: { sink in
        self.shareSink = sink
      }, onCancel: {
        self.shareSink = nil
      }))

    FlutterMethodChannel(name: "dev.sunreader/reader_css", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        if call.method == "injectCss", let args = call.arguments as? [String: Any] {
          let css = args["css"] as? String ?? ""
          let family = args["fontFamily"] as? String
          let b64 = args["fontBase64"] as? String
          let fmt = args["fontFormat"] as? String ?? "truetype"
          Self.injectIntoWebViews(css: css, fontFamily: family, fontBase64: b64, fontFormat: fmt)
          result(nil)
        } else if call.method == "clearCss" {
          Self.evaluateInWebViews("var el=document.getElementById('sun-reader-user-css');if(el)el.remove();")
          result(nil)
        } else if call.method == "isHardwareAccelerationSupported" {
          result(false)
        } else if call.method == "setHardwareAcceleration" {
          result(nil)
        } else if call.method == "setReaderEffectsConfig" {
          result(nil)
        } else if call.method == "turnPage" {
          result(false)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
  }

  private static func injectIntoWebViews(css: String, fontFamily: String?, fontBase64: String?, fontFormat: String) {
    var fontCss = ""
    if let family = fontFamily, let b64 = fontBase64, !family.isEmpty, !b64.isEmpty {
      let mime = fontFormat == "opentype" ? "font/otf" : "font/ttf"
      fontCss = "@font-face { font-family: \"\(family)\"; src: url(\"data:\(mime);base64,\(b64)\") format(\"\(fontFormat)\"); }\n"
    }
    guard let jsonData = try? JSONSerialization.data(withJSONObject: [fontCss + css]),
          let jsonArr = String(data: jsonData, encoding: .utf8) else { return }
    let js = """
      (function(){
        var style = document.getElementById('sun-reader-user-css');
        if (!style) {
          style = document.createElement('style');
          style.id = 'sun-reader-user-css';
          (document.head || document.documentElement).appendChild(style);
        }
        style.textContent = \(jsonArr)[0];
      })();
    """
    evaluateInWebViews(js)
  }

  private static func evaluateInWebViews(_ js: String) {
    DispatchQueue.main.async {
      for scene in UIApplication.shared.connectedScenes {
        guard let windowScene = scene as? UIWindowScene else { continue }
        for window in windowScene.windows {
          var queue: [UIView] = [window]
          while !queue.isEmpty {
            let v = queue.removeFirst()
            if let webView = v as? WKWebView {
              webView.evaluateJavaScript(js, completionHandler: nil)
            } else {
              queue.append(contentsOf: v.subviews)
            }
          }
        }
      }
    }
  }
}

private final class ShareStreamHandler: NSObject, FlutterStreamHandler {
  private let _onListen: (FlutterEventSink?) -> Void
  private let _onCancel: () -> Void

  init(onListen: @escaping (FlutterEventSink?) -> Void, onCancel: @escaping () -> Void) {
    _onListen = onListen
    _onCancel = onCancel
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    _onListen(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    _onCancel()
    return nil
  }
}
