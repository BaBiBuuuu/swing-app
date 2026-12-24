// DD-003-020 端末の受け口 / DD-003-024 動画選びと共有
// 約束: specs/003-iphone-swing-app/contracts/device-channel.md
import AVFoundation
import Flutter
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// Dart に返す失敗。code は約束の符号。
struct DeviceError: Error {
  let code: String
  let detail: String

  init(_ code: String, _ detail: String = "") {
    self.code = code
    self.detail = detail
  }

  static func from(_ error: Error) -> DeviceError {
    if let e = error as? DeviceError { return e }
    return DeviceError("failed", error.localizedDescription)
  }

  var flutter: FlutterError {
    return FlutterError(code: code, message: detail, details: nil)
  }
}

/// 動画の大きさ（向きを直したあと）・コマ数・長さ。
struct MovieInfo {
  let width: Int
  let height: Int
  let fps: Double
  let duration: Double

  var map: [String: Any] {
    return ["width": width, "height": height, "fps": fps, "durationSec": duration]
  }

  static func read(_ url: URL) async throws -> MovieInfo {
    let asset = AVURLAsset(url: url)
    guard let track = try await asset.loadTracks(withMediaType: .video).first else {
      throw DeviceError("bad_video", "映像がありません")
    }
    let (size, transform, rate) = try await track.load(
      .naturalSize, .preferredTransform, .nominalFrameRate)
    let duration = CMTimeGetSeconds(try await asset.load(.duration))
    let box = CGRect(origin: .zero, size: size).applying(transform)
    guard box.width >= 1, box.height >= 1, rate > 0, duration.isFinite, duration > 0 else {
      throw DeviceError("bad_video", "動画の大きさか長さを読めません")
    }
    return MovieInfo(
      width: Int(box.width.rounded()), height: Int(box.height.rounded()),
      fps: Double(rate), duration: duration)
  }
}

final class SwingDevicePlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var progressSink: FlutterEventSink?
  private var analyzer: PoseAnalyzer?
  private var picking: PickRequest?

  static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger()
    let instance = SwingDevicePlugin()
    let methods = FlutterMethodChannel(name: "swing_app/device", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(instance, channel: methods)
    let events = FlutterEventChannel(name: "swing_app/progress", binaryMessenger: messenger)
    events.setStreamHandler(instance)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    progressSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    progressSink = nil
    return nil
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "documentsPath":
      result(FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].path)
    case "freeBytes":
      result(freeBytes())
    case "capture":
      capture(args, result)
    case "pickVideo":
      pickVideo(args, result)
    case "analyze":
      analyze(args, result)
    case "cancelAnalyze":
      analyzer?.cancel()
      result(nil)
    case "share":
      share(args, result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func freeBytes() -> Int64 {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    return values?.volumeAvailableCapacityForImportantUsage ?? 0
  }

  /// いちばん手前の画面。
  private func topController() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let next = top?.presentedViewController {
      top = next
    }
    return top
  }

  // MARK: 撮影

  private func capture(_ args: [String: Any], _ result: @escaping FlutterResult) {
    guard let path = args["outputPath"] as? String,
      let seconds = args["seconds"] as? Int,
      let countdown = args["countdown"] as? Int
    else {
      result(DeviceError("failed", "撮影の引数が足りません").flutter)
      return
    }
    AVCaptureDevice.requestAccess(for: .video) { granted in
      DispatchQueue.main.async {
        guard granted else {
          result(DeviceError("camera_denied").flutter)
          return
        }
        guard let top = self.topController() else {
          result(DeviceError("failed", "画面を開けません").flutter)
          return
        }
        let page = CaptureViewController(
          output: URL(fileURLWithPath: path), seconds: seconds, countdown: countdown)
        page.modalPresentationStyle = .fullScreen
        page.onFinish = { outcome in
          top.dismiss(animated: true) {
            switch outcome {
            case .cancelled:
              result(nil)
            case .failed(let error):
              result(error.flutter)
            case .saved(let url):
              self.returnInfo(url, result)
            }
          }
        }
        top.present(page, animated: true)
      }
    }
  }

  private func returnInfo(_ url: URL, _ result: @escaping FlutterResult) {
    Task {
      do {
        let info = try await MovieInfo.read(url)
        await MainActor.run { result(info.map) }
      } catch {
        let e = DeviceError.from(error)
        await MainActor.run { result(DeviceError("bad_video", e.detail).flutter) }
      }
    }
  }

  // MARK: 動画選び

  private func pickVideo(_ args: [String: Any], _ result: @escaping FlutterResult) {
    guard let path = args["outputPath"] as? String, let top = topController() else {
      result(DeviceError("failed", "動画を選ぶ画面を開けません").flutter)
      return
    }
    let request = PickRequest(output: URL(fileURLWithPath: path)) { outcome in
      self.picking = nil
      switch outcome {
      case .success(let url?):
        self.returnInfo(url, result)
      case .success(nil):
        result(nil)
      case .failure(let error):
        result(error.flutter)
      }
    }
    picking = request
    top.present(request.makePicker(), animated: true)
  }

  // MARK: 解析

  private func analyze(_ args: [String: Any], _ result: @escaping FlutterResult) {
    guard let video = args["videoPath"] as? String,
      let output = args["outputPath"] as? String,
      let maxFps = args["maxFps"] as? Int
    else {
      result(DeviceError("failed", "解析の引数が足りません").flutter)
      return
    }
    guard analyzer == nil else {
      result(DeviceError("failed", "ほかの解析が動いています").flutter)
      return
    }
    let worker = PoseAnalyzer(
      video: URL(fileURLWithPath: video), output: URL(fileURLWithPath: output),
      maxFps: Double(maxFps))
    worker.onProgress = { value in
      DispatchQueue.main.async { self.progressSink?(value) }
    }
    analyzer = worker
    // 解析中に画面が消えて止まらないようにする
    UIApplication.shared.isIdleTimerDisabled = true
    Task.detached(priority: .userInitiated) {
      let answer: Any
      do {
        answer = try await worker.run()
      } catch {
        answer = DeviceError.from(error).flutter
      }
      await MainActor.run {
        UIApplication.shared.isIdleTimerDisabled = false
        self.analyzer = nil
        result(answer)
      }
    }
  }

  // MARK: 共有

  private func share(_ args: [String: Any], _ result: @escaping FlutterResult) {
    let paths = args["paths"] as? [String] ?? []
    let urls = paths.filter { FileManager.default.fileExists(atPath: $0) }
      .map { URL(fileURLWithPath: $0) }
    guard !urls.isEmpty, let top = topController() else {
      result(DeviceError("failed", "書き出すファイルがありません").flutter)
      return
    }
    let page = UIActivityViewController(activityItems: urls, applicationActivities: nil)
    // iPad では出す場所を決めないと落ちる
    page.popoverPresentationController?.sourceView = top.view
    page.popoverPresentationController?.sourceRect = CGRect(
      x: top.view.bounds.midX, y: 60, width: 1, height: 1)
    top.present(page, animated: true) { result(nil) }
  }
}

/// 写真ライブラリから動画を 1 本選び、収録のフォルダへ写す。元の動画は変えない。
private final class PickRequest: NSObject, PHPickerViewControllerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  private let output: URL
  private let done: (Result<URL?, DeviceError>) -> Void
  private var answered = false

  init(output: URL, done: @escaping (Result<URL?, DeviceError>) -> Void) {
    self.output = output
    self.done = done
  }

  func makePicker() -> UIViewController {
    var config = PHPickerConfiguration()
    config.filter = .videos
    config.selectionLimit = 1
    config.preferredAssetRepresentationMode = .current
    let picker = PHPickerViewController(configuration: config)
    picker.delegate = self
    picker.presentationController?.delegate = self
    return picker
  }

  private func answer(_ value: Result<URL?, DeviceError>) {
    DispatchQueue.main.async {
      guard !self.answered else { return }
      self.answered = true
      self.done(value)
    }
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    answer(.success(nil))
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let provider = results.first?.itemProvider else {
      answer(.success(nil))
      return
    }
    let type = UTType.movie.identifier
    guard provider.hasItemConformingToTypeIdentifier(type) else {
      answer(.failure(DeviceError("bad_video", "動画ではありません")))
      return
    }
    let output = self.output
    provider.loadFileRepresentation(forTypeIdentifier: type) { url, error in
      guard let url = url else {
        self.answer(
          .failure(DeviceError("bad_video", error?.localizedDescription ?? "動画を取り出せません")))
        return
      }
      do {
        // この処理を抜けると元の一時ファイルは消えるため、ここで写す
        try FileManager.default.copyItem(at: url, to: output)
        self.answer(.success(output))
      } catch {
        self.answer(.failure(DeviceError.from(error)))
      }
    }
  }
}
