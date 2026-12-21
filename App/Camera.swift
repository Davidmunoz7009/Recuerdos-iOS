import AVFoundation
import Photos
import UIKit
import SwiftUI

final class Camera: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "cam")
    private var device: AVCaptureDevice?
    private var front = false
    private var caption = ""
    @Published var message = ""
    var onSaved: () -> Void = {}

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            guard ok else { return self.say("Activa la cámara en Ajustes") }
            self.queue.async {
                if self.device == nil { self.configure() }
                self.session.startRunning()
            }
        }
    }
    func stop() { queue.async { self.session.stopRunning() } }
    func flip() { queue.async { self.front.toggle(); self.configure() } }

    private func configure() {
        session.beginConfiguration()
        session.sessionPreset = .photo
        session.inputs.forEach { session.removeInput($0) }
        device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back)
        if let d = device, let i = try? AVCaptureDeviceInput(device: d), session.canAddInput(i) { session.addInput(i) }
        if session.outputs.isEmpty, session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
    }
    func zoom(_ z: Double) {
        queue.async {
            guard let d = self.device, (try? d.lockForConfiguration()) != nil else { return }
            d.videoZoomFactor = min(max(z, 1), d.activeFormat.videoMaxZoomFactor)
            d.unlockForConfiguration()
        }
    }
    func shoot(flash: Bool, text: String) {
        queue.async {
            guard self.session.isRunning, let c = self.output.connection(with: .video) else { return }
            self.caption = text
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = self.front }
            let s = AVCapturePhotoSettings()
            if flash, self.output.supportedFlashModes.contains(.on) { s.flashMode = .on }
            self.output.capturePhoto(with: s, delegate: self)
        }
    }
    func photoOutput(_ o: AVCapturePhotoOutput, didFinishProcessingPhoto p: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = p.fileDataRepresentation(), let img = UIImage(data: data) else { return say("No se pudo hacer la foto") }
        save(caption.isEmpty ? img : draw(caption, on: img))
    }
    private func draw(_ t: String, on img: UIImage) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: img.size, format: f).image { _ in
            img.draw(at: .zero)
            let p = NSMutableParagraphStyle(); p.alignment = .center
            let shadow = NSShadow(); shadow.shadowBlurRadius = 12; shadow.shadowColor = UIColor.black
            (t as NSString).draw(in: CGRect(x: 40, y: img.size.height * 0.8, width: img.size.width - 80, height: img.size.height * 0.18),
                withAttributes: [.font: UIFont.boldSystemFont(ofSize: img.size.width / 18), .foregroundColor: UIColor.white, .paragraphStyle: p, .shadow: shadow])
        }
    }
    private func save(_ img: UIImage) {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            guard status == .authorized else { return self.say("Da acceso TOTAL a Fotos en Ajustes") }
            let o = PHFetchOptions(); o.predicate = NSPredicate(format: "title = %@", "Recuerdos")
            let album = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: o).firstObject
            PHPhotoLibrary.shared().performChanges {
                let asset = PHAssetChangeRequest.creationRequestForAsset(from: img)
                let request = album.flatMap { PHAssetCollectionChangeRequest(for: $0) }
                    ?? PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: "Recuerdos")
                if let ph = asset.placeholderForCreatedAsset { request.addAssets([ph] as NSArray) }
            } completionHandler: { ok, _ in
                DispatchQueue.main.async { if ok { self.onSaved() } }
                self.say(ok ? "Guardado en Recuerdos ✨" : "No se pudo guardar")
            }
        }
    }
    private func say(_ m: String) {
        DispatchQueue.main.async {
            self.message = m
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.message = "" }
        }
    }
}

struct Preview: UIViewRepresentable {
    let session: AVCaptureSession
    final class V: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self } }
    func makeUIView(context: Context) -> V {
        let v = V(); let l = v.layer as! AVCaptureVideoPreviewLayer
        l.session = session; l.videoGravity = .resizeAspectFill
        return v
    }
    func updateUIView(_ v: V, context: Context) {}
}
