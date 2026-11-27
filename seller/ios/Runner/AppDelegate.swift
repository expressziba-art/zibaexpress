import Flutter
import UIKit
import Vision
import CoreImage
import ImageIO
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
  private var photoResult: FlutterResult?
  private var cleaning = false

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SellerPhoto") else { return }
    let channel = FlutterMethodChannel(name: "zibaexpress/seller_photo", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "backgroundRemovalAvailable":
        #if targetEnvironment(simulator)
        result(FlutterError(code: "unsupported", message: "Use a real iPhone or iPad", details: nil))
        #else
        if #available(iOS 17.0, *) { result(true) }
        else { result(FlutterError(code: "unsupported", message: "iOS 17 required", details: nil)) }
        #endif
      case "removeBackground":
        let args = call.arguments as? [String: Any]
        self.removeBackground(args?["bytes"] as? FlutterStandardTypedData, result: result)
      case "pick":
        self.pick(call.arguments as? [String: Any] ?? [:], result: result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func removeBackground(_ input: FlutterStandardTypedData?, result: @escaping FlutterResult) {
    guard #available(iOS 17.0, *) else {
      result(FlutterError(code: "unsupported", message: "iOS 17 required", details: nil)); return
    }
    #if targetEnvironment(simulator)
    result(FlutterError(code: "unsupported", message: "Use a real iPhone or iPad", details: nil)); return
    #else
    guard !cleaning else { result(FlutterError(code: "busy", message: "Processing a photo", details: nil)); return }
    guard let data = input?.data, !data.isEmpty, data.count <= 5242880 else {
      result(FlutterError(code: "photo", message: "Photo must be under 5 MB", details: nil)); return
    }
    cleaning = true
    DispatchQueue.global(qos: .userInitiated).async {
      let output: Any = autoreleasepool {
        do {
          guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 1600
                ] as CFDictionary) else {
            return FlutterError(code: "photo", message: "Cannot decode photo", details: nil)
          }
          // Thumbnail transform normalizes EXIF orientation without changing source bytes.
          let handler = VNImageRequestHandler(cgImage: image, options: [:])
          let request = VNGenerateForegroundInstanceMaskRequest()
          try handler.perform([request])
          guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
            return FlutterError(code: "no_subject", message: "No foreground product detected", details: nil)
          }
          let buffer = try observation.generateMaskedImage(ofInstances: observation.allInstances,
            from: handler, croppedToInstancesExtent: false)
          let ciImage = CIImage(cvPixelBuffer: buffer)
          let context = CIContext(options: [.cacheIntermediates: false])
          guard let png = context.pngRepresentation(of: ciImage, format: .RGBA8,
              colorSpace: CGColorSpaceCreateDeviceRGB(), options: [:]), png.count <= 5242880 else {
            return FlutterError(code: "segment", message: "Cannot export transparent PNG", details: nil)
          }
          return FlutterStandardTypedData(bytes: png)
        } catch {
          return FlutterError(code: "segment", message: error.localizedDescription, details: nil)
        }
      }
      DispatchQueue.main.async { self.cleaning = false; result(output) }
    }
    #endif
  }

  private func pick(_ args: [String: Any], result: @escaping FlutterResult) {
    guard photoResult == nil else { result(FlutterError(code: "busy", message: "Picker already open", details: nil)); return }
    let camera = args["camera"] as? Bool == true
    let source: UIImagePickerController.SourceType = camera ? .camera : .photoLibrary
    guard UIImagePickerController.isSourceTypeAvailable(source) else {
      result(FlutterError(code: "picker", message: "Camera or gallery unavailable", details: nil)); return
    }
    photoResult = result
    let present = {
      guard let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController else {
        self.finishPhoto(FlutterError(code: "picker", message: "No active screen", details: nil)); return
      }
      var presenter = root
      while let next = presenter.presentedViewController { presenter = next }
      let picker = UIImagePickerController()
      picker.delegate = self
      picker.sourceType = source
      picker.mediaTypes = args["video"] as? Bool == true ? ["public.movie"] : ["public.image"]
      picker.modalPresentationStyle = .fullScreen
      presenter.present(picker, animated: true)
    }
    if camera {
      AVCaptureDevice.requestAccess(for: .video) { granted in
        DispatchQueue.main.async {
          if granted { present() }
          else { self.finishPhoto(FlutterError(code: "permission", message: "Enable camera access in Settings", details: nil)) }
        }
      }
    } else { present() }
  }

  private func finishPhoto(_ value: Any?) {
    let callback = photoResult
    photoResult = nil
    callback?(value)
  }
  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    picker.dismiss(animated: true) { self.finishPhoto(nil) }
  }
  func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
    picker.dismiss(animated: true) {
      self.completePickedMedia(info)
    }
  }

  private func completePickedMedia(_ info: [UIImagePickerController.InfoKey: Any]) {
    if let url = info[.mediaURL] as? URL {
      // The existing uploader accepts MP4, not QuickTime MOV.
      guard url.pathExtension.lowercased() == "mp4",
            let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
            size <= 26214400, let data = try? Data(contentsOf: url) else {
        finishPhoto(FlutterError(code: "photo", message: "Choose an MP4 video under 25 MB", details: nil)); return
      }
      finishPhoto(["name": "product.mp4", "bytes": FlutterStandardTypedData(bytes: data)])
      return
    }
    guard let image = info[.originalImage] as? UIImage else {
      finishPhoto(FlutterError(code: "photo", message: "Cannot read photo", details: nil)); return
    }
    // Use JPEG for camera/opaque photos so detailed images fit the upload limit.
    // Preserve alpha for transparent gallery assets.
    let scale = min(1, 1600 / max(image.size.width, image.size.height))
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = false
    let normalized = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    let alpha = image.cgImage?.alphaInfo
    let transparent = alpha == .first || alpha == .last || alpha == .premultipliedFirst || alpha == .premultipliedLast
    var data = transparent ? normalized.pngData() : normalized.jpegData(compressionQuality: 0.88)
    let name = transparent ? "product.png" : "product.jpg"
    if data == nil || data!.count > 5242880 {
      if transparent {
        let smaller = CGSize(width: size.width * 0.65, height: size.height * 0.65)
        data = UIGraphicsImageRenderer(size: smaller, format: format).image { _ in
          normalized.draw(in: CGRect(origin: .zero, size: smaller))
        }.pngData()
      } else {
        data = normalized.jpegData(compressionQuality: 0.7)
      }
    }
    guard let bytes = data, bytes.count <= 5242880 else {
      finishPhoto(FlutterError(code: "photo", message: "Could not prepare photo under 5 MB", details: nil)); return
    }
    finishPhoto(["name": name, "bytes": FlutterStandardTypedData(bytes: bytes)])
  }
}
