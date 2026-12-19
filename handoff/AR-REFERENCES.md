# AR references (owner 12-18: "don't build from scratch — use highly rated repos, latest tech, and look up UI references before any UI")

Rule for this lane: before writing any AR code or UI, read the matching reference below, name it in the commit message
("based on: …"), and reuse proven patterns/packages instead of inventing them. Check licences (MIT/Apache OK; copy
patterns, add packages via SPM only if licence-compatible and actively maintained).

## Latest Apple tech (iOS 26 SDK) — use these first
- WWDC25 "What's new in RealityKit" (session 287): https://developer.apple.com/videos/play/wwdc2025/287/
  ARKit data directly on `AnchorEntity`, scene mesh opt-in to collisions/physics, `ManipulationComponent`
  (grab/rotate — use instead of hand-rolled gestures), `GestureComponent`, `ViewAttachmentComponent` (SwiftUI labels on
  entities), post-processing (bloom) on iOS `RealityView`, Observable entities + SwiftUI-driven entity animation,
  load scenes/USD from network.
- WWDC25 "Bring your SceneKit project to RealityKit" (288): https://developer.apple.com/videos/play/wwdc2025/288/ —
  SceneKit is soft-deprecated; migrate `PlayKitSpatialRevealView` (ARKit+SceneKit today) to RealityKit.
- WWDC23 "Meet Object Capture for iOS" + Apple samples "Scanning objects using Object Capture" and "Capturing
  photographs for RealityKit Object Capture". On iOS only `PhotogrammetrySession.Request.Detail.reduced` exists.
  Needs LiDAR + A14+; keep `ObjectCaptureSession` alive (@State/@StateObject) until capture completes.

## GitHub repos to read
- sceneview/sceneview (SceneViewSwift, actively maintained, 59 iOS demos): tap-to-place USDZ on plane, occluder plane,
  LiDAR depth occlusion, people occlusion. https://sceneview.github.io/docs/samples-ios/ — also has
  `convert-usdz.sh` (Blender glTF importer, handles Draco) for server-side GLB→USDZ.
- ynagatomo/ARBasicApp — SwiftUI + ARKit + RealityKit, tap to place on plane, object/people occlusion toggles.
- marcshawco/MOMENTO — iOS 26 SwiftUI guided capture with ObjectCaptureSession + ObjectCaptureView (newest pattern).
- alfianlosari/USDZScanner — SPM wrapper of Apple's Object Capture sample (completion gives USDZ URL).
- behnammargan/ios-3d-scanner, selter2001/ObjectCraft (Feb 2026), littleossa/SuperSimpleObjectCapture (minimal).
- GLB in RealityKit: GLTFKit2 (already a dependency) has `GLTFRealityKitLoader.load(from:)` /
  `convert(scene:asset:)` — @MainActor, ~150 ms for a typical model; can fatalError on unusual files
  (KHR_mesh_quantization) → validate/guard, or convert server-side. Alternative: schwa/SwiftGLTF (subset only).
- dpearson2699/swift-ios-skills RealityKit skill: `AnchorEntity(.plane(...))`, `OcclusionMaterial`, `RealityView` patterns.

## UI references (Mobbin, iOS) — match these patterns, native look
- Apple Store "Placing an object": AR | Object segmented toggle top-centre, × top-left, share top-right, status pill
  ("More light required"), system coaching glyph + "Continue to move iPhone".
  https://mobbin.com/flows/31620620-6440-4eec-9e3f-bef7655257c3
- Sunlitt "Placing an object": coaching, bottom card "Choose an object" + Place pill, then placed object with orbit ring.
  https://mobbin.com/flows/d70cc8c4-31de-4608-a7c4-82a4ad5b4077
- IKEA "View in room": "View in 3D" / "View in room" entry buttons on the detail page, coaching, rotate button
  bottom-right. https://mobbin.com/flows/d11e87bc-df4f-45d5-9dd9-31ae313542d5
- Best Buy "Adding an item": 3D | AR toggle, selected object bounding box with Info / Replace / Remove chips,
  bottom bar More items · Photo (shutter) · Dimensions. https://mobbin.com/flows/78314d65-b432-45df-a988-a3eeb0f39236
- IKEA "Scanning a room": intro card → guided capture instructions → processing card with estimated time + steps →
  "Unable to process" error card with "Capture again". https://mobbin.com/flows/f6698e22-1ee6-4c36-a0a0-84df71c0c3bc
- CapWords "Taking a photo": object cut-out sticker result (good model for the scanned-object result card).
  https://mobbin.com/flows/64d167d2-7622-4104-838d-e0fdb471fe96

Mapping for us: creator 显形 settings → "在 AR 里试放" opens an Apple-Store-style AR | 3D viewer; player reveal uses the
system coaching overlay + Best-Buy-style tap-to-select; in-app scan follows IKEA's intro → capture → processing →
result/error cards (pop-up type E full-screen cover for capture, D tall sheet for the result).

## iOS 27 additions (coordinator research, Dec 2026). Next steps, not in v1
Gate anything iOS 27-only with `if #available(iOS 27, *)` and keep the iOS 26 path.
- WWDC26 "Explore advances in RealityKit": https://developer.apple.com/videos/play/wwdc2026/279/ (GaussianSplatComponent, navigation mesh, soft shadows, LOD, thermal-state handling)
- WWDC26 object tracking on iOS: https://developer.apple.com/videos/play/wwdc2026/283/ (Create ML reference objects: anchor a reveal to a real statue or sign, an upgrade for MARKER mode)
- WWDC25 Background Assets, for per-city model packs: https://developer.apple.com/videos/play/wwdc2025/325
- MetalSplatter (MIT), a Gaussian-splat fallback on iOS 26: https://github.com/scier/MetalSplatter
