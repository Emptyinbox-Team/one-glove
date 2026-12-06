import Foundation
import Vision
import CoreLocation
import UIKit
import Observation

/// On-device analysis of a glove photo: which hand, and a feature-print embedding for matching.
enum GloveVision {
    struct Analysis { var hand: Hand?; var embedding: [Float]; var isolated: UIImage }

    static func analyze(_ image: UIImage) async throws -> Analysis {
        guard let cg = image.cgImage else { throw NSError(domain: "vision", code: 1) }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        // 1. Subject lift: drop the background so the embedding sees the glove, not the floor.
        let isolated = (try? liftSubject(cg, orientation)) ?? image

        // 2. Hand pose: a glove on (or shaped like) a hand reports chirality. Mirrors a glove photographed palm-down.
        let hand = try? detectHand(cg, orientation)

        // 3. Feature print (768-d, revision 2) of the isolated image.
        let embedding = try featurePrint(isolated.cgImage ?? cg)
        return Analysis(hand: hand, embedding: embedding, isolated: isolated)
    }

    static func detectHand(_ cg: CGImage, _ o: CGImagePropertyOrientation) throws -> Hand? {
        let req = VNDetectHumanHandPoseRequest(); req.maximumHandCount = 1
        try VNImageRequestHandler(cgImage: cg, orientation: o).perform([req])
        guard let obs = req.results?.first else { return nil }
        switch obs.chirality { case .left: return .L; case .right: return .R; default: return nil }
    }

    static func featurePrint(_ cg: CGImage) throws -> [Float] {
        let req = VNGenerateImageFeaturePrintRequest()
        req.revision = VNGenerateImageFeaturePrintRequestRevision2   // 768 floats
        try VNImageRequestHandler(cgImage: cg).perform([req])
        guard let fp = req.results?.first as? VNFeaturePrintObservation else { throw NSError(domain: "vision", code: 2) }
        var out = [Float](repeating: 0, count: fp.elementCount)
        fp.data.withUnsafeBytes { raw in
            let src = raw.bindMemory(to: Float.self)
            for i in 0..<fp.elementCount { out[i] = src[i] }
        }
        return out
    }

    /// Mirrors horizontally: a left glove photographed looks like a right glove flipped. The server compares
    /// against the stored vector; we store the un-mirrored print and rely on hand filtering first.
    static func liftSubject(_ cg: CGImage, _ o: CGImagePropertyOrientation) throws -> UIImage {
        let req = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cg, orientation: o)
        try handler.perform([req])
        guard let r = req.results?.first else { throw NSError(domain: "vision", code: 3) }
        let buf = try r.generateMaskedImage(ofInstances: r.allInstances, from: handler, croppedToInstancesExtent: true)
        let ci = CIImage(cvPixelBuffer: buf)
        guard let out = CIContext().createCGImage(ci, from: ci.extent) else { throw NSError(domain: "vision", code: 4) }
        return UIImage(cgImage: out)
    }

    static func vectorLiteral(_ v: [Float]) -> String { "[" + v.map { String(format: "%.5f", $0) }.joined(separator: ",") + "]" }
}

extension CGImagePropertyOrientation {
    init(_ o: UIImage.Orientation) {
        switch o {
        case .up: self = .up; case .down: self = .down; case .left: self = .left; case .right: self = .right
        case .upMirrored: self = .upMirrored; case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored; case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

// MARK: - Location

@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    var current: CLLocation?
    var placemark: String?
    private let mgr = CLLocationManager()

    override init() { super.init(); mgr.delegate = self; mgr.desiredAccuracy = kCLLocationAccuracyHundredMeters }

    func request() {
        if mgr.authorizationStatus == .notDetermined { mgr.requestWhenInUseAuthorization() } else { mgr.requestLocation() }
    }
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        if m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways { m.requestLocation() }
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        current = locs.last
        guard let l = locs.last else { return }
        Task {
            let marks = try? await CLGeocoder().reverseGeocodeLocation(l)
            if let p = marks?.first { placemark = [p.locality, p.isoCountryCode].compactMap { $0 }.joined(separator: ", ") }
        }
    }
    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { print("location", error) }
}
