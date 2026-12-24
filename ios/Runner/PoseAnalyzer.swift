// DD-003-023 骨格推定（FR-003-010, FR-003-011, FR-003-014, FR-003-016, NFR-003-020）
import AVFoundation
import CoreImage
import Vision
import simd

/// 関節の名前（specs/003-iphone-swing-app/data-model.md §2）と Vision の関節の対応。
/// 実機で左右が逆だと分かったら、この表だけを直す。
enum PoseNames {
  static let flat: [(String, VNHumanBodyPoseObservation.JointName)] = [
    ("nose", .nose),
    ("leftEar", .leftEar), ("rightEar", .rightEar),
    ("leftShoulder", .leftShoulder), ("rightShoulder", .rightShoulder),
    ("leftElbow", .leftElbow), ("rightElbow", .rightElbow),
    ("leftWrist", .leftWrist), ("rightWrist", .rightWrist),
    ("leftHip", .leftHip), ("rightHip", .rightHip),
    ("leftKnee", .leftKnee), ("rightKnee", .rightKnee),
    ("leftAnkle", .leftAnkle), ("rightAnkle", .rightAnkle),
  ]

  static let deep: [(String, VNHumanBodyPose3DObservation.JointName)] = [
    ("leftShoulder", .leftShoulder), ("rightShoulder", .rightShoulder),
    ("leftElbow", .leftElbow), ("rightElbow", .rightElbow),
    ("leftWrist", .leftWrist), ("rightWrist", .rightWrist),
    ("leftHip", .leftHip), ("rightHip", .rightHip),
    ("leftKnee", .leftKnee), ("rightKnee", .rightKnee),
    ("leftAnkle", .leftAnkle), ("rightAnkle", .rightAnkle),
  ]
}

/// 1 人分の 2 次元の骨格。座標は画像全体に対する 0〜1、左上が原点。
struct FlatPose {
  struct Point {
    let x: Double
    let y: Double
    let confidence: Double
  }

  static let minConfidence = 0.3

  var points: [String: Point] = [:]

  /// はっきり推定できた関節の数。
  var solid: Int {
    return points.values.filter { $0.confidence >= FlatPose.minConfidence }.count
  }

  /// はっきり推定できた関節を囲む範囲。
  var box: CGRect? {
    let good = points.values.filter { $0.confidence >= FlatPose.minConfidence }
    guard good.count >= 5 else { return nil }
    let xs = good.map { $0.x }
    let ys = good.map { $0.y }
    return CGRect(
      x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
  }
}

/// 2 次元の骨格推定。撮影前の全身の判定と、撮影後の解析の両方で使う。
enum FlatPoseDetector {
  /// [area] は推定にかけた範囲（全体に対する 0〜1、左上が原点）。結果は全体の座標に戻す。
  static func detect(_ handler: VNImageRequestHandler, area: CGRect) throws -> [FlatPose] {
    let request = VNDetectHumanBodyPoseRequest()
    try handler.perform([request])
    return (request.results ?? []).compactMap { observation in
      guard let found = try? observation.recognizedPoints(.all) else { return nil }
      var pose = FlatPose()
      for (name, joint) in PoseNames.flat {
        guard let p = found[joint], p.confidence > 0 else { continue }
        // Vision は左下が原点
        pose.points[name] = FlatPose.Point(
          x: Double(area.minX + p.location.x * area.width),
          y: Double(area.minY + (1 - p.location.y) * area.height),
          confidence: Double(p.confidence))
      }
      return pose.points.isEmpty ? nil : pose
    }
  }
}

final class PoseAnalyzer {
  private let video: URL
  private let output: URL
  private let maxFps: Double
  private let lock = NSLock()
  private var cancelled = false
  private let context = CIContext(options: [.cacheIntermediates: false])

  var onProgress: ((Double) -> Void)?

  init(video: URL, output: URL, maxFps: Double) {
    self.video = video
    self.output = output
    self.maxFps = maxFps
  }

  func cancel() {
    lock.lock()
    cancelled = true
    lock.unlock()
  }

  private var isCancelled: Bool {
    lock.lock()
    defer { lock.unlock() }
    return cancelled
  }

  /// 全コマを解析して pose.json を書く。
  func run() async throws -> [String: Any] {
    let started = Date()
    let info = try await MovieInfo.read(video)
    let asset = AVURLAsset(url: video)
    guard let track = try await asset.loadTracks(withMediaType: .video).first else {
      throw DeviceError("bad_video", "映像がありません")
    }
    let transform = try await track.load(.preferredTransform)

    let reader = try AVAssetReader(asset: asset)
    let source = AVAssetReaderTrackOutput(
      track: track,
      outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String:
          kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
      ])
    source.alwaysCopiesSampleData = false
    guard reader.canAdd(source) else { throw DeviceError("bad_video", "動画を読めない形式です") }
    reader.add(source)
    guard reader.startReading() else {
      throw DeviceError("bad_video", reader.error?.localizedDescription ?? "")
    }

    let tracker = PersonTracker(context: context)
    var frames: [[String: Any]] = []
    var firstTime: Double?
    var lastKept = -Double.infinity
    var last3D = -Double.infinity
    var lastReport = -Double.infinity
    // 間引くときの間隔。コマの時刻の揺れで 1 コマ余計に落とさないよう、少し短くする
    let interval = 1 / maxFps * 0.75

    while let sample = source.copyNextSampleBuffer() {
      if isCancelled {
        reader.cancelReading()
        throw DeviceError("cancelled")
      }
      let time = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
      guard time.isFinite, let pixels = CMSampleBufferGetImageBuffer(sample) else { continue }
      if firstTime == nil { firstTime = time }
      let t = time - firstTime!
      if t - lastKept < interval { continue }
      lastKept = t

      let with3D = t - last3D >= 1.0 / 30 - 0.002
      if with3D { last3D = t }
      let row = autoreleasepool { () -> [String: Any] in
        let image = PoseAnalyzer.upright(pixels, transform)
        return tracker.analyze(image, at: t, with3D: with3D)
      }
      frames.append(row)

      if t - lastReport >= 0.05 {
        lastReport = t
        onProgress?(min(0.99, t / info.duration))
      }
    }
    if isCancelled { throw DeviceError("cancelled") }
    guard reader.status == .completed else {
      throw DeviceError("bad_video", reader.error?.localizedDescription ?? "途中までしか読めません")
    }
    guard frames.count > 1 else { throw DeviceError("bad_video", "コマがありません") }

    let span = (frames.last!["t"] as! Double) - (frames.first!["t"] as! Double)
    let json: [String: Any] = [
      "format": "swing.pose",
      "version": 1,
      "estimator": [
        "name": "Apple Vision", "version": ProcessInfo.processInfo.operatingSystemVersionString,
      ],
      "video": [
        "width": info.width, "height": info.height,
        "fps": Double(frames.count - 1) / span, "durationSec": info.duration,
      ],
      "frames": frames,
    ]
    // .atomic: 別名で書き終えてから置き換える
    try JSONSerialization.data(withJSONObject: json).write(to: output, options: .atomic)
    onProgress?(1)
    return ["frames": frames.count, "seconds": Date().timeIntervalSince(started)]
  }

  /// 動画の向きの情報を当てはめ、原点を (0, 0) にそろえる。
  static func upright(_ pixels: CVPixelBuffer, _ transform: CGAffineTransform) -> CIImage {
    let raw = CIImage(cvPixelBuffer: pixels)
    // preferredTransform は左上が原点、CIImage は左下が原点。上下を返して当て、また返す
    let flip = CGAffineTransform(scaleX: 1, y: -1)
    let turned = raw.transformed(by: flip.concatenating(transform).concatenating(flip))
    return turned.transformed(
      by: CGAffineTransform(translationX: -turned.extent.minX, y: -turned.extent.minY))
  }
}

/// 1 人を追いかけ、その範囲を切り抜いて推定する。
private final class PersonTracker {
  private let context: CIContext
  private var box: CGRect?
  private var lastWhole = -Double.infinity
  private var bestSolid = 0

  init(context: CIContext) {
    self.context = context
  }

  private static let whole = CGRect(x: 0, y: 0, width: 1, height: 1)

  func analyze(_ image: CIImage, at t: Double, with3D: Bool) -> [String: Any] {
    var pose: FlatPose?
    var used = PersonTracker.whole
    if let area = box.map(PersonTracker.grow), t - lastWhole < 0.5 {
      pose = pick(detect(image, area))
      used = area
    }
    // 範囲で見つからない・足りないとき、0.5 秒ごとに、全体で見直す
    if pose == nil || pose!.solid < min(bestSolid - 3, 10) {
      lastWhole = t
      if let again = pick(detect(image, PersonTracker.whole)),
        again.solid > (pose?.solid ?? 0)
      {
        pose = again
        used = PersonTracker.whole
        // 全体で見つけた人の範囲を拡大して、もう一度推定する
        if let area = again.box.map(PersonTracker.grow),
          let closer = pick(detect(image, area), near: again.box), closer.solid >= again.solid
        {
          pose = closer
          used = area
        }
      }
    }

    var row: [String: Any] = ["t": t]
    guard let found = pose else {
      box = nil
      bestSolid = 0
      row["j2"] = [String: Any]()
      return row
    }
    box = found.box
    bestSolid = max(bestSolid, found.solid)
    var flat: [String: [Double]] = [:]
    for (name, p) in found.points {
      flat[name] = [rounded(p.x), rounded(p.y), rounded(p.confidence)]
    }
    row["j2"] = flat
    if with3D, let deep = detect3D(image, used) { row["j3"] = deep }
    return row
  }

  private func rounded(_ v: Double) -> Double {
    return (v * 100000).rounded() / 100000
  }

  /// 関節を囲む範囲を、縦横 25 % ずつ広げる。画面の外には出さない。
  private static func grow(_ b: CGRect) -> CGRect {
    let margin = max(b.width, b.height) * 0.25
    return b.insetBy(dx: -margin, dy: -margin).intersection(whole)
  }

  /// 追っている人（いなければ最も大きい人）を選ぶ。
  private func pick(_ all: [FlatPose], near: CGRect? = nil) -> FlatPose? {
    let people = all.compactMap { p in p.box.map { (p, $0) } }
    if let target = near ?? box {
      return people.min {
        PersonTracker.distance($0.1, target) < PersonTracker.distance($1.1, target)
      }?.0
    }
    return people.max { $0.1.width * $0.1.height < $1.1.width * $1.1.height }?.0
  }

  private static func distance(_ a: CGRect, _ b: CGRect) -> CGFloat {
    return hypot(a.midX - b.midX, a.midY - b.midY)
  }

  /// 範囲を切り抜いた画像。CIImage は左下が原点。
  private func crop(_ image: CIImage, _ area: CGRect) -> CGImage? {
    let e = image.extent
    let rect = CGRect(
      x: area.minX * e.width, y: (1 - area.maxY) * e.height,
      width: area.width * e.width, height: area.height * e.height
    ).integral.intersection(e)
    guard rect.width >= 32, rect.height >= 32 else { return nil }
    return context.createCGImage(image, from: rect)
  }

  /// 切り抜きは画素の境目にそろうため、実際に切り抜いた範囲を計算し直して使う。
  private func exact(_ image: CIImage, _ area: CGRect) -> CGRect {
    let e = image.extent
    let rect = CGRect(
      x: area.minX * e.width, y: (1 - area.maxY) * e.height,
      width: area.width * e.width, height: area.height * e.height
    ).integral.intersection(e)
    return CGRect(
      x: rect.minX / e.width, y: 1 - rect.maxY / e.height,
      width: rect.width / e.width, height: rect.height / e.height)
  }

  private func detect(_ image: CIImage, _ area: CGRect) -> [FlatPose] {
    guard let cut = crop(image, area) else { return [] }
    let handler = VNImageRequestHandler(cgImage: cut, options: [:])
    return (try? FlatPoseDetector.detect(handler, area: exact(image, area))) ?? []
  }

  /// 奥行きを含む推定。失敗しても 2 次元の解析は続ける。
  private func detect3D(_ image: CIImage, _ area: CGRect) -> [String: [Double]]? {
    guard let cut = crop(image, area) else { return nil }
    let request = VNDetectHumanBodyPose3DRequest()
    let handler = VNImageRequestHandler(cgImage: cut, options: [:])
    guard (try? handler.perform([request])) != nil,
      let observation = request.results?.first
    else { return nil }
    var out: [String: [Double]] = [:]
    for (name, joint) in PoseNames.deep {
      guard let p = try? observation.recognizedPoint(joint) else { continue }
      let c = p.position.columns.3
      let values = [Double(c.x), Double(c.y), Double(c.z)]
      guard values.allSatisfy({ $0.isFinite }) else { continue }
      out[name] = values.map(rounded)
    }
    return out.isEmpty ? nil : out
  }
}
