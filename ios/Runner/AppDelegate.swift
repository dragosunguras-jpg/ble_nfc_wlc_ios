import SceneKit
import Flutter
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
    let boardRegistrar: FlutterPluginRegistrar? = engineBridge.pluginRegistry.registrar(forPlugin: "RenesasBoard3D")
    if let registrar = boardRegistrar {
      registrar.register(Board3DFactory(registrar: registrar), withId: "renesas.board3d")
    }
  }
}

// MARK: - CAD board viewer (local asset, no external service)
private final class Board3DFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  private let assetKey: String

  init(registrar: FlutterPluginRegistrar) {
    messenger = registrar.messenger()
    assetKey = registrar.lookupKey(forAsset: "assets/board3d_mesh.bin")
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64,
              arguments args: Any?) -> FlutterPlatformView {
    return Board3DPlatformView(frame: frame, viewId: viewId, args: args,
                              messenger: messenger, assetKey: assetKey)
  }
}

private enum Board3DReadError: Error { case invalidData }

private struct Board3DBinary {
  let data: Data
  var offset = 0

  mutating func take(_ count: Int) throws -> Data {
    guard count >= 0, offset <= data.count, count <= data.count - offset else {
      throw Board3DReadError.invalidData
    }
    let bytes = data.subdata(in: offset..<(offset + count))
    offset += count
    return bytes
  }

  mutating func u32() throws -> UInt32 {
    let b = Array(try take(4))
    return UInt32(b[0]) | (UInt32(b[1]) << 8) | (UInt32(b[2]) << 16) | (UInt32(b[3]) << 24)
  }

  mutating func float() throws -> Float {
    return Float(bitPattern: try u32())
  }
}

private final class Board3DPlatformView: NSObject, FlutterPlatformView, UIGestureRecognizerDelegate {
  private let container: UIView
  private let sceneView: SCNView
  private let scene = SCNScene()
  private let camera = SCNNode()
  private let channel: FlutterMethodChannel
  private var ready = false
  private var active = [1: false, 2: false, 3: false]
  private var partMaterials: [Int: [SCNMaterial]] = [:]
  private var labelMaterials: [Int: SCNMaterial] = [:]
  private var antennaHalos: [Int: SCNNode] = [:]
  private var antennaLabelMaterials: [Int: SCNMaterial] = [:]

  // Coil outlines from GTL in the same normalized XY coordinates as PCB3.
  // The straight feed traces outside these rectangles remain selectable as meshes.
  private struct AntennaRegion {
    let part: Int
    let name: String
    let minX: Float
    let maxX: Float
    let minY: Float
    let maxY: Float
    var width: CGFloat { CGFloat(maxX - minX) }
    var height: CGFloat { CGFloat(maxY - minY) }
    var centerX: Float { (minX + maxX) / 2 }
    var centerY: Float { (minY + maxY) / 2 }
    func contains(_ point: SCNVector3) -> Bool {
      // Only select the component side, not the back of the PCB.
      return point.z >= 0.0045 && point.x >= minX && point.x <= maxX &&
        point.y >= minY && point.y <= maxY
    }
  }

  private let antennaRegions = [
    AntennaRegion(part: 1, name: "WLC", minX: -0.61625, maxX: -0.43375,
                  minY: 0.215805, maxY: 0.398305),
    AntennaRegion(part: 2, name: "NFC", minX: 0.23000, maxX: 0.61000,
                  minY: 0.014905, maxY: 0.395055)
  ]
  private let names = [1: "WLC", 2: "PTX205R", 3: "RA6B1"]
  private let actions = [1: "wlc", 2: "nfc", 3: "mcu"]
  // Anchored at the actual CAD references U8, U7 and U1, respectively.
  // U7/U1 identities must be checked against the electrical schematic.
  private let anchors: [Int: SCNVector3] = [
    1: SCNVector3(-0.516, 0.046, 0.078),
    2: SCNVector3(0.4115, -0.166, 0.078),
    3: SCNVector3(0.107, -0.337, 0.088)
  ]

  init(frame: CGRect, viewId: Int64, args: Any?,
       messenger: FlutterBinaryMessenger, assetKey: String) {
    container = UIView(frame: frame)
    sceneView = SCNView(frame: container.bounds)
    channel = FlutterMethodChannel(name: "renesas.board3d/\(viewId)", binaryMessenger: messenger)
    super.init()
    container.backgroundColor = UIColor(red: 0.94, green: 0.96, blue: 0.99, alpha: 1)
    sceneView.backgroundColor = container.backgroundColor
    sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    sceneView.scene = scene
    sceneView.antialiasingMode = .multisampling4X
    sceneView.allowsCameraControl = true
    sceneView.cameraControlConfiguration.allowsTranslation = false
    sceneView.autoenablesDefaultLighting = false
    container.addSubview(sceneView)

    if let url = assetURL(assetKey) {
      do {
        try loadMesh(from: url)
        setupCamera()
        setupLights()
        for part in 1...3 { addLabel(part) }
        for region in antennaRegions { addAntennaEffects(region) }
        applyStatus(args as? [String: Any] ?? [:])
        let tap = UITapGestureRecognizer(target: self, action: #selector(selected(_:)))
        tap.delegate = self
        tap.cancelsTouchesInView = false
        sceneView.addGestureRecognizer(tap)
        ready = true
      } catch {
        NSLog("Board3D mesh could not be loaded: %@", String(describing: error))
      }
    }
    if !ready {
      let label = UILabel(frame: container.bounds)
      label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      label.numberOfLines = 0
      label.textAlignment = .center
      label.text = "3D model unavailable"
      container.addSubview(label)
    }

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      switch call.method {
      case "ready": result(self.ready)
      case "status":
        self.applyStatus(call.arguments as? [String: Any] ?? [:])
        result(nil)
      case "reset":
        self.resetCamera()
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
    sceneView.isPlaying = false
    sceneView.scene = nil
  }

  func view() -> UIView { return container }

  private func assetURL(_ key: String) -> URL? {
    if let url = Bundle.main.url(forResource: key, withExtension: nil) { return url }
    let candidates = [
      Bundle.main.bundleURL.appendingPathComponent(key),
      Bundle.main.bundleURL.appendingPathComponent("Frameworks/App.framework/flutter_assets/assets/board3d_mesh.bin")
    ]
    return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
  }

  private func loadMesh(from url: URL) throws {
    var reader = Board3DBinary(data: try Data(contentsOf: url, options: .mappedIfSafe))
    guard try reader.take(4) == Data([0x50, 0x43, 0x42, 0x33]) else {
      throw Board3DReadError.invalidData
    }
    let count = Int(try reader.u32())
    guard count > 0, count <= 1000 else { throw Board3DReadError.invalidData }
    for _ in 0..<count {
      let part = Int(try reader.u32())
      let vertexCount = Int(try reader.u32())
      let indexCount = Int(try reader.u32())
      guard (0...3).contains(part), vertexCount > 0, vertexCount <= 2_000_000,
            indexCount > 0, indexCount <= 6_000_000, indexCount % 3 == 0 else {
        throw Board3DReadError.invalidData
      }
      let r = CGFloat(try reader.float())
      let g = CGFloat(try reader.float())
      let b = CGFloat(try reader.float())
      let a = CGFloat(try reader.float())
      let vertices = try reader.take(vertexCount * 12)
      let normals = try reader.take(vertexCount * 12)
      let indices = try reader.take(indexCount * 4)
      let sources = [
        SCNGeometrySource(data: vertices, semantic: .vertex, vectorCount: vertexCount,
          usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
          dataOffset: 0, dataStride: 12),
        SCNGeometrySource(data: normals, semantic: .normal, vectorCount: vertexCount,
          usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
          dataOffset: 0, dataStride: 12)
      ]
      let element = SCNGeometryElement(data: indices, primitiveType: .triangles,
        primitiveCount: indexCount / 3, bytesPerIndex: 4)
      let geometry = SCNGeometry(sources: sources, elements: [element])
      let material = SCNMaterial()
      material.diffuse.contents = UIColor(red: r, green: g, blue: b, alpha: a)
      material.lightingModel = .blinn
      material.shininess = 25
      material.specular.contents = UIColor(white: 0.22, alpha: 1)
      material.isDoubleSided = true
      geometry.materials = [material]
      let node = SCNNode(geometry: geometry)
      if part != 0 {
        node.name = "part:\(part)"
        partMaterials[part, default: []].append(material)
      }
      node.categoryBitMask = 1
      scene.rootNode.addChildNode(node)
    }
    guard reader.offset == reader.data.count else { throw Board3DReadError.invalidData }
  }

  private func setupCamera() {
    camera.camera = SCNCamera()
    camera.camera?.fieldOfView = 42
    camera.camera?.zNear = 0.01
    camera.camera?.zFar = 30
    scene.rootNode.addChildNode(camera)
    resetCamera()
  }

  private func resetCamera() {
    camera.position = SCNVector3(0.13, -0.28, 2.55)
    camera.look(at: SCNVector3(0, 0, 0))
    sceneView.pointOfView = camera
    sceneView.defaultCameraController.target = SCNVector3(0, 0, 0)
  }

  private func setupLights() {
    let ambient = SCNLight()
    ambient.type = .ambient
    ambient.intensity = 440
    ambient.color = UIColor(white: 0.96, alpha: 1)
    let ambientNode = SCNNode()
    ambientNode.light = ambient
    scene.rootNode.addChildNode(ambientNode)
    let positions = [SCNVector3(-1, -0.5, 2), SCNVector3(1, 1, 1.2), SCNVector3(0, 0, -2)]
    for (i, position) in positions.enumerated() {
      let light = SCNLight()
      light.type = .directional
      light.intensity = i == 0 ? 730 : 380
      let node = SCNNode()
      node.light = light
      node.position = position
      node.look(at: SCNVector3(0, 0, 0))
      scene.rootNode.addChildNode(node)
    }
  }

  private func addLabel(_ part: Int) {
    guard let anchor = anchors[part] else { return }
    let plane = SCNPlane(width: part == 2 ? 0.27 : 0.23, height: 0.072)
    let m = SCNMaterial()
    m.lightingModel = .constant
    m.isDoubleSided = true
    m.readsFromDepthBuffer = false
    m.writesToDepthBuffer = false
    plane.materials = [m]
    let node = SCNNode(geometry: plane)
    node.position = anchor
    node.name = "label:\(part)"
    node.categoryBitMask = 1
    node.constraints = [SCNBillboardConstraint()]
    node.renderingOrder = 100
    scene.rootNode.addChildNode(node)
    labelMaterials[part] = m
    refreshLabel(part)
  }

  private func refreshLabel(_ part: Int) {
    guard let m = labelMaterials[part], let name = names[part] else { return }
    let isActive = active[part] == true
    let size = CGSize(width: 420, height: 120)
    let renderer = UIGraphicsImageRenderer(size: size)
    m.diffuse.contents = renderer.image { ctx in
      let rect = CGRect(origin: .zero, size: size)
      let fill = isActive
        ? statusColor(part, dark: true)
        : UIColor(red: 0.14, green: 0.15, blue: 0.49, alpha: 1)
      fill.setFill()
      UIBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), cornerRadius: 28).fill()
      let style = NSMutableParagraphStyle()
      style.alignment = .center
      (name as NSString).draw(in: CGRect(x: 8, y: 29, width: 404, height: 78),
        withAttributes: [.font: UIFont.systemFont(ofSize: 52, weight: .semibold),
                         .foregroundColor: UIColor.white,
                         .paragraphStyle: style])
    }
  }

  // MARK: - Gerber antenna effects v18

  private func statusColor(_ part: Int, dark: Bool = false) -> UIColor {
    if part == 2 {
      return dark ? UIColor(red: 0.04, green: 0.33, blue: 0.68, alpha: 1)
                  : UIColor(red: 0.12, green: 0.65, blue: 1.0, alpha: 1)
    }
    return dark ? UIColor(red: 0.05, green: 0.43, blue: 0.19, alpha: 1)
                : UIColor(red: 0.10, green: 0.92, blue: 0.36, alpha: 1)
  }

  private func makeHaloTexture(_ part: Int) -> UIImage {
    let size = CGSize(width: 384, height: 384)
    let format = UIGraphicsImageRendererFormat()
    format.opaque = false
    format.scale = 1
    let color = statusColor(part)
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in
      let bounds = CGRect(origin: .zero, size: size)
      // Soft edge built from nested, translucent rounded rectangles.
      // No post-processing or scene-wide lighting changes are required.
      for i in 0..<18 {
        let inset = 5 + CGFloat(i) * 1.5
        let path = UIBezierPath(roundedRect: bounds.insetBy(dx: inset, dy: inset),
                                cornerRadius: 30)
        color.withAlphaComponent(0.018).setFill()
        path.fill()
      }
      let rim = UIBezierPath(roundedRect: bounds.insetBy(dx: 20, dy: 20),
                             cornerRadius: 30)
      color.withAlphaComponent(0.28).setStroke()
      rim.lineWidth = 9
      rim.stroke()
      color.withAlphaComponent(0.65).setStroke()
      rim.lineWidth = 2.5
      rim.stroke()
    }
  }

  private func addAntennaEffects(_ region: AntennaRegion) {
    // The effect covers the full winding footprint, not just its copper.
    let plane = SCNPlane(width: region.width * 1.10, height: region.height * 1.10)
    let haloMaterial = SCNMaterial()
    haloMaterial.lightingModel = .constant
    haloMaterial.diffuse.contents = makeHaloTexture(region.part)
    haloMaterial.blendMode = .alpha
    haloMaterial.isDoubleSided = false
    haloMaterial.readsFromDepthBuffer = true
    haloMaterial.writesToDepthBuffer = false
    plane.materials = [haloMaterial]
    let halo = SCNNode(geometry: plane)
    halo.name = "antennaHalo:\(region.part)"
    halo.categoryBitMask = 2 // Excluded from picking; the real board is picked.
    halo.position = SCNVector3(region.centerX, region.centerY, 0.011)
    halo.renderingOrder = 20
    halo.opacity = 0
    halo.isHidden = true
    scene.rootNode.addChildNode(halo)
    antennaHalos[region.part] = halo

    // Distinct billboard on each antenna; available even while inactive.
    let labelPlane = SCNPlane(width: region.part == 1 ? 0.135 : 0.17,
                              height: 0.052)
    let material = SCNMaterial()
    material.lightingModel = .constant
    material.isDoubleSided = true
    material.readsFromDepthBuffer = true
    material.writesToDepthBuffer = false
    labelPlane.materials = [material]
    let label = SCNNode(geometry: labelPlane)
    label.name = "antennaLabel:\(region.part)"
    label.position = SCNVector3(region.centerX, region.centerY, 0.045)
    label.constraints = [SCNBillboardConstraint()]
    label.categoryBitMask = 1
    label.renderingOrder = 90
    scene.rootNode.addChildNode(label)
    antennaLabelMaterials[region.part] = material
    refreshAntennaLabel(region.part)
  }

  private func refreshAntennaLabel(_ part: Int) {
    guard let material = antennaLabelMaterials[part],
          let region = antennaRegions.first(where: { $0.part == part }) else { return }
    let size = CGSize(width: 320, height: 120)
    let format = UIGraphicsImageRendererFormat()
    format.opaque = false
    format.scale = 1
    material.diffuse.contents = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      let enabled = active[part] == true
      let pill = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size)
        .insetBy(dx: 4, dy: 4), cornerRadius: 28)
      (enabled ? statusColor(part, dark: true) :
        UIColor(red: 0.09, green: 0.14, blue: 0.24, alpha: 0.92)).setFill()
      pill.fill()
      statusColor(part).withAlphaComponent(enabled ? 1 : 0.70).setStroke()
      pill.lineWidth = 5
      pill.stroke()
      let attributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 64, weight: .bold),
        .foregroundColor: UIColor.white
      ]
      let text = region.name as NSString
      let textSize = text.size(withAttributes: attributes)
      text.draw(at: CGPoint(x: (size.width - textSize.width) / 2,
                           y: (size.height - textSize.height) / 2),
                withAttributes: attributes)
    }
  }

  private func setAntennaHalo(_ part: Int, on: Bool) {
    guard let halo = antennaHalos[part] else { return }
    halo.removeAllActions()
    halo.isHidden = !on
    halo.opacity = on ? 0.42 : 0
    guard on else { return }
    let brighten = SCNAction.fadeOpacity(to: 1.0, duration: 0.85)
    let dim = SCNAction.fadeOpacity(to: 0.42, duration: 0.85)
    brighten.timingMode = .easeInEaseOut
    dim.timingMode = .easeInEaseOut
    halo.runAction(.repeatForever(.sequence([brighten, dim])), forKey: "antennaPulse")
  }

  private func applyStatus(_ flags: [String: Any]) {
    // Retain the application's existing indications:
    // WLC = rfFieldDetected, NFC = card present (not an RF-field measurement).
    let next = [1: flags["wlcActive"] as? Bool ?? false,
                2: flags["cardActive"] as? Bool ?? false, 3: false]
    for part in 1...3 {
      guard active[part] != next[part] else { continue }
      active[part] = next[part]
      let on = next[part] == true
      for m in partMaterials[part] ?? [] {
        m.emission.contents = on ? statusColor(part) : UIColor.black
        m.emission.intensity = on ? 0.8 : 0
      }
      refreshLabel(part)
      refreshAntennaLabel(part)
      setAntennaHalo(part, on: on)
    }
    // Keep SceneKit's animation clock running only while an antenna pulses.
    sceneView.isPlaying = next[1] == true || next[2] == true
  }

  @objc private func selected(_ recognizer: UITapGestureRecognizer) {
    guard recognizer.state == .ended else { return }
    let point = recognizer.location(in: sceneView)
    let hits = sceneView.hitTest(point, options: [
      .categoryBitMask: 1,
      .searchMode: SCNHitTestSearchMode.all.rawValue
    ]).sorted { $0.distance < $1.distance }
    // Preserve the original interactive component labels. The new antenna
    // labels and copper/board surfaces are picked with nearest-hit ordering.
    guard let hit = hits.first(where: { $0.node.name?.hasPrefix("label:") == true })
      ?? hits.first else { return }
    let name = hit.node.name ?? ""
    var part: Int?
    if name.hasPrefix("label:") || name.hasPrefix("part:") ||
       name.hasPrefix("antennaLabel:") {
      part = Int(name.split(separator: ":").last ?? "")
    } else {
      // The visible soldermask within the winding selects the whole antenna.
      // Use the nearest real surface in world coordinates, so this follows
      // SceneKit rotation, zoom and perspective without a screen-space overlay.
      part = antennaRegions.first(where: { $0.contains(hit.worldCoordinates) })?.part
    }
    guard let selectedPart = part, let action = actions[selectedPart] else { return }
    channel.invokeMethod("part", arguments: action)
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                         shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    return true
  }
}
