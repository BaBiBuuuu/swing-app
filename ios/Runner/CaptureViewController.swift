// DD-003-022 撮影画面（FR-003-001, FR-003-003, FR-003-004, NFR-003-023）
import AVFoundation
import UIKit
import Vision

final class CaptureViewController: UIViewController {
  enum Outcome {
    case saved(URL)
    case cancelled
    case failed(DeviceError)
  }

  private enum Stage {
    case preparing, waiting, countdown, recording, finishing
  }

  var onFinish: ((Outcome) -> Void)?

  private let output: URL
  private let seconds: Int
  private let countdown: Int

  private let session = AVCaptureSession()
  private let sessionQueue = DispatchQueue(label: "swing_app.capture")
  private let bodyQueue = DispatchQueue(label: "swing_app.body")
  private let movie = AVCaptureMovieFileOutput()
  private let frames = AVCaptureVideoDataOutput()
  private var preview: AVCaptureVideoPreviewLayer?
  private let voice = AVSpeechSynthesizer()

  private var stage = Stage.preparing
  private var timer: Timer?
  private var left = 0
  private var finished = false
  private var interrupted = false

  // 全身の判定（bodyQueue だけで触る）
  private var lastCheck = Date.distantPast
  private var checking = true
  // 全身の判定（画面のスレッドだけで触る）
  private var bodyInside: Bool?
  private var candidate: Bool?
  private var candidateSince = Date()

  private let bigLabel = UILabel()
  private let guideLabel = UILabel()
  private let infoLabel = UILabel()
  private let startButton = UIButton(type: .system)
  private let closeButton = UIButton(type: .system)

  init(output: URL, seconds: Int, countdown: Int) {
    self.output = output
    self.seconds = seconds
    self.countdown = countdown
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("使わない")
  }

  override var supportedInterfaceOrientations: UIInterfaceOrientationMask { return .portrait }
  override var prefersStatusBarHidden: Bool { return true }

  // MARK: 画面

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    let layer = AVCaptureVideoPreviewLayer(session: session)
    layer.videoGravity = .resizeAspect
    view.layer.addSublayer(layer)
    preview = layer
    view.layer.borderWidth = 14
    view.layer.borderColor = UIColor.systemOrange.cgColor

    bigLabel.font = .monospacedDigitSystemFont(ofSize: 220, weight: .heavy)
    bigLabel.textColor = .white
    bigLabel.textAlignment = .center
    bigLabel.adjustsFontSizeToFitWidth = true
    bigLabel.shadowColor = .black
    bigLabel.shadowOffset = CGSize(width: 3, height: 3)

    guideLabel.font = .systemFont(ofSize: 40, weight: .bold)
    guideLabel.textColor = .white
    guideLabel.backgroundColor = UIColor.black.withAlphaComponent(0.6)
    guideLabel.textAlignment = .center
    guideLabel.numberOfLines = 0
    guideLabel.text = "カメラを準備しています"

    infoLabel.font = .systemFont(ofSize: 15)
    infoLabel.textColor = .white
    infoLabel.textAlignment = .center

    var start = UIButton.Configuration.filled()
    start.baseBackgroundColor = .systemRed
    start.cornerStyle = .capsule
    startButton.configuration = start
    setStartTitle("撮影を始める")
    startButton.isEnabled = false
    startButton.addTarget(self, action: #selector(tapStart), for: .touchUpInside)

    var close = UIButton.Configuration.gray()
    close.title = "やめる"
    close.cornerStyle = .capsule
    closeButton.configuration = close
    closeButton.addTarget(self, action: #selector(tapClose), for: .touchUpInside)

    for v in [bigLabel, guideLabel, infoLabel, startButton, closeButton] {
      v.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(v)
    }
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      closeButton.topAnchor.constraint(equalTo: safe.topAnchor, constant: 20),
      closeButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 28),
      guideLabel.topAnchor.constraint(equalTo: closeButton.bottomAnchor, constant: 12),
      guideLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
      guideLabel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
      bigLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      bigLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
      bigLabel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
      startButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 32),
      startButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -32),
      startButton.heightAnchor.constraint(equalToConstant: 84),
      startButton.bottomAnchor.constraint(equalTo: infoLabel.topAnchor, constant: -10),
      infoLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
      infoLabel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
      infoLabel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -20),
    ])

    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(sessionStopped),
      name: .AVCaptureSessionWasInterrupted, object: session)
    center.addObserver(
      self, selector: #selector(sessionStopped),
      name: .AVCaptureSessionRuntimeError, object: session)
    center.addObserver(
      self, selector: #selector(sessionStopped),
      name: UIApplication.didEnterBackgroundNotification, object: nil)

    UIApplication.shared.isIdleTimerDisabled = true
    prepareVoice()
    sessionQueue.async { self.configure() }
  }

  private func setStartTitle(_ text: String) {
    var title = AttributedString(text)
    title.font = UIFont.systemFont(ofSize: 28, weight: .bold)
    startButton.configuration?.attributedTitle = title
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    preview?.frame = view.bounds
  }

  // MARK: カメラ

  /// 1920×1080 で 120 コマ以上のうち、120 に最も近い形式。無ければ出せる最大のコマ数。
  private static func chooseFormat(_ device: AVCaptureDevice) -> (AVCaptureDevice.Format, Double)? {
    var best: (format: AVCaptureDevice.Format, fps: Double, score: Double)?
    for format in device.formats {
      let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
      guard size.width == 1920, size.height == 1080 else { continue }
      let top = format.videoSupportedFrameRateRanges.map { $0.maxFrameRate }.max() ?? 0
      guard top > 0 else { continue }
      let type = CMFormatDescriptionGetMediaSubType(format.formatDescription)
      // 120 まで出せるかを最優先し、同じなら余計に高速でないもの、8 ビットのもの
      var score = min(top, 120) * 1000 - max(0, top - 120)
      if type == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange { score += 0.5 }
      if type != kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        && type != kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
      {
        score -= 500
      }
      if best == nil || score > best!.score {
        best = (format, min(top, 120), score)
      }
    }
    return best.map { ($0.format, $0.fps) }
  }

  private func configure() {
    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
      let input = try? AVCaptureDeviceInput(device: device),
      let (format, fps) = CaptureViewController.chooseFormat(device)
    else {
      finish(.failed(DeviceError("no_camera")))
      return
    }
    session.beginConfiguration()
    session.sessionPreset = .inputPriority
    guard session.canAddInput(input) else {
      session.commitConfiguration()
      finish(.failed(DeviceError("no_camera")))
      return
    }
    session.addInput(input)
    guard session.canAddOutput(movie) else {
      session.commitConfiguration()
      finish(.failed(DeviceError("no_camera", "録画できません")))
      return
    }
    session.addOutput(movie)
    // 全身の判定用。同時に使えない機種では、判定なしで撮影だけを行う
    frames.alwaysDiscardsLateVideoFrames = true
    frames.setSampleBufferDelegate(self, queue: bodyQueue)
    let canCheck = session.canAddOutput(frames)
    if canCheck { session.addOutput(frames) }

    do {
      try device.lockForConfiguration()
      device.activeFormat = format
      let frame = CMTime(value: 1, timescale: CMTimeScale(fps.rounded()))
      device.activeVideoMinFrameDuration = frame
      device.activeVideoMaxFrameDuration = frame
      // ぶれを減らすため、露光を 1/500 秒までにする。暗いぶんは感度が上がる
      let limit = CMTime(value: 1, timescale: 500)
      if CMTimeCompare(limit, format.minExposureDuration) > 0 {
        device.activeMaxExposureDuration = limit
      }
      if device.isFocusModeSupported(.continuousAutoFocus) {
        device.focusMode = .continuousAutoFocus
      }
      device.unlockForConfiguration()
    } catch {
      session.commitConfiguration()
      finish(.failed(DeviceError("no_camera", error.localizedDescription)))
      return
    }
    for connection in [movie.connection(with: .video), frames.connection(with: .video)] {
      // 縦向き
      if let c = connection, c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
      if let c = connection, c.isVideoStabilizationSupported {
        c.preferredVideoStabilizationMode = .off
      }
    }
    session.commitConfiguration()
    session.startRunning()

    DispatchQueue.main.async {
      guard self.stage == .preparing else { return }
      if let c = self.preview?.connection, c.isVideoRotationAngleSupported(90) {
        c.videoRotationAngle = 90
      }
      self.stage = .waiting
      self.startButton.isEnabled = true
      self.infoLabel.text =
        "1920×1080・毎秒 \(Int(fps.rounded())) コマ・\(self.seconds) 秒で自動で終わります"
      self.guideLabel.text = canCheck ? "全身が入る所に立つ" : "全身が入るように置く"
    }
  }

  @objc private func sessionStopped() {
    DispatchQueue.main.async {
      guard !self.finished else { return }
      self.timer?.invalidate()
      self.interrupted = true
      if self.stage == .recording || self.stage == .finishing {
        // 録画の終わりの知らせ（fileOutput）で、残せるかを決める
        self.stage = .finishing
        self.sessionQueue.async {
          if self.movie.isRecording {
            self.movie.stopRecording()
          } else {
            self.finish(.failed(DeviceError("interrupted")))
          }
        }
      } else {
        self.finish(.failed(DeviceError("interrupted")))
      }
    }
  }

  // MARK: 操作

  @objc private func tapStart() {
    switch stage {
    case .waiting:
      beginCountdown()
    case .recording:
      stopRecording()
    default:
      break
    }
  }

  @objc private func tapClose() {
    switch stage {
    case .countdown:
      timer?.invalidate()
      stage = .waiting
      bigLabel.text = nil
      setStartTitle("撮影を始める")
      startButton.isEnabled = true
      say("中止しました")
    case .preparing, .waiting:
      finish(.cancelled)
    case .recording, .finishing:
      break
    }
  }

  private func beginCountdown() {
    stage = .countdown
    startButton.isEnabled = false
    left = countdown
    bigLabel.text = "\(left)"
    say("\(left)秒後に始めます")
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      self?.tickCountdown()
    }
  }

  private func tickCountdown() {
    left -= 1
    if left > 0 {
      bigLabel.text = "\(left)"
      if left <= 3 { say("\(left)") }
      return
    }
    timer?.invalidate()
    bodyQueue.async { self.checking = false }
    stage = .recording
    left = seconds
    view.layer.borderColor = UIColor.systemRed.cgColor
    guideLabel.text = "撮影中"
    bigLabel.text = "\(left)"
    closeButton.isHidden = true
    setStartTitle("ここで終える")
    startButton.isEnabled = false
    say("どうぞ")
    sessionQueue.async {
      self.movie.startRecording(to: self.output, recordingDelegate: self)
    }
  }

  private func tickRecording() {
    left -= 1
    bigLabel.text = "\(max(0, left))"
    if left <= 0 { stopRecording() }
  }

  private func stopRecording() {
    guard stage == .recording else { return }
    stage = .finishing
    timer?.invalidate()
    startButton.isEnabled = false
    bigLabel.text = nil
    guideLabel.text = "保存しています"
    say("終わりです")
    sessionQueue.async { self.movie.stopRecording() }
  }

  private func finish(_ outcome: Outcome) {
    DispatchQueue.main.async {
      guard !self.finished else { return }
      self.finished = true
      self.timer?.invalidate()
      NotificationCenter.default.removeObserver(self)
      UIApplication.shared.isIdleTimerDisabled = false
      self.sessionQueue.async {
        if self.session.isRunning { self.session.stopRunning() }
      }
      // 「終わりです」を言い終えてから、ほかのアプリの音量を戻す
      let voice = self.voice
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
        voice.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setActive(
          false, options: .notifyOthersOnDeactivation)
      }
      self.onFinish?(outcome)
      self.onFinish = nil
    }
  }

  // MARK: 声

  private func prepareVoice() {
    // 消音の設定でも聞こえるようにする。録音はしない
    let audio = AVAudioSession.sharedInstance()
    try? audio.setCategory(.playback, mode: .default, options: [.duckOthers])
    try? audio.setActive(true)
    session.automaticallyConfiguresApplicationAudioSession = false
  }

  private func say(_ text: String) {
    voice.stopSpeaking(at: .immediate)
    let words = AVSpeechUtterance(string: text)
    words.voice = AVSpeechSynthesisVoice(language: "ja-JP")
    voice.speak(words)
  }

  // MARK: 全身の判定

  /// 1 秒続いて変わったときだけ、色と声で知らせる。
  private func report(inside: Bool) {
    guard stage == .waiting || stage == .countdown else { return }
    if candidate != inside {
      candidate = inside
      candidateSince = Date()
    }
    guard bodyInside != inside, Date().timeIntervalSince(candidateSince) >= 1 else { return }
    bodyInside = inside
    view.layer.borderColor = (inside ? UIColor.systemGreen : UIColor.systemOrange).cgColor
    guideLabel.text = inside ? "全身が映っています" : "全身が入っていません"
    // カウントダウンの数字の声は遮らない
    if stage == .waiting || left > 4 {
      say(inside ? "全身が映っています" : "全身が入っていません。離れてください")
    }
  }

  fileprivate static func isInside(_ pose: FlatPose) -> Bool {
    for name in ["nose", "leftAnkle", "rightAnkle"] {
      guard let p = pose.points[name], p.confidence >= FlatPose.minConfidence,
        p.x > 0.02, p.x < 0.98, p.y > 0.02, p.y < 0.98
      else { return false }
    }
    return true
  }
}

extension CaptureViewController: AVCaptureVideoDataOutputSampleBufferDelegate {
  func captureOutput(
    _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    guard checking, Date().timeIntervalSince(lastCheck) >= 0.2,
      let pixels = CMSampleBufferGetImageBuffer(sampleBuffer)
    else { return }
    lastCheck = Date()
    // 接続で縦向きに回せた機種では画像がすでに縦、そうでなければ横のまま届く
    let wide = CVPixelBufferGetWidth(pixels) > CVPixelBufferGetHeight(pixels)
    let handler = VNImageRequestHandler(
      cvPixelBuffer: pixels, orientation: wide ? .right : .up, options: [:])
    let all =
      (try? FlatPoseDetector.detect(handler, area: CGRect(x: 0, y: 0, width: 1, height: 1))) ?? []
    let biggest = all.max {
      let a = $0.box ?? .zero
      let b = $1.box ?? .zero
      return a.width * a.height < b.width * b.height
    }
    let inside = biggest.map(CaptureViewController.isInside) ?? false
    DispatchQueue.main.async { self.report(inside: inside) }
  }
}

extension CaptureViewController: AVCaptureFileOutputRecordingDelegate {
  func fileOutput(
    _ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL,
    from connections: [AVCaptureConnection]
  ) {
    DispatchQueue.main.async {
      guard self.stage == .recording else { return }
      self.startButton.isEnabled = true
      self.timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
        self?.tickRecording()
      }
    }
  }

  func fileOutput(
    _ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
    from connections: [AVCaptureConnection], error: Error?
  ) {
    let usable =
      error == nil
      || (error! as NSError).userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool == true
    DispatchQueue.main.async {
      if usable {
        // 中断されても、読める動画なら残す
        self.finish(.saved(outputFileURL))
        return
      }
      // 壊れた動画を残さない
      try? FileManager.default.removeItem(at: outputFileURL)
      let full = (error as? AVError)?.code == .diskFull
      let code = full ? "low_space" : self.interrupted ? "interrupted" : "failed"
      self.finish(.failed(DeviceError(code, error?.localizedDescription ?? "")))
    }
  }
}
