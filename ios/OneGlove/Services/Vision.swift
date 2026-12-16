import Foundation
import Vision
import CoreLocation
import UIKit
import Observation

/// On-device feature print of the photo, stored in `og_sightings.embedding` for later glove-to-glove matching.
// ponytail: hand detection and subject lift dropped in v2; the photo is posted as it lies.
enum GloveVision {
    static func featurePrint(_ image: UIImage) -> [Float]? {
        guard let cg = image.cgImage else { return nil }
        let req = VNGenerateImageFeaturePrintRequest()
        req.revision = VNGenerateImageFeaturePrintRequestRevision2   // 768 floats
        try? VNImageRequestHandler(cgImage: cg, orientation: CGImagePropertyOrientation(image.imageOrientation)).perform([req])
        guard let fp = req.results?.first as? VNFeaturePrintObservation else { return nil }
        var out = [Float](repeating: 0, count: fp.elementCount)
        fp.data.withUnsafeBytes { raw in
            let src = raw.bindMemory(to: Float.self)
            for i in 0..<fp.elementCount { out[i] = src[i] }
        }
        return out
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
    var placeName: String?     // "Village Gondola" / street
    var city: String?
    var country: String?       // ISO code
    var unavailable = false    // permission denied/restricted, or Location Services off
    private let mgr = CLLocationManager()

    override init() { super.init(); mgr.delegate = self; mgr.desiredAccuracy = kCLLocationAccuracyNearestTenMeters }

    var summary: String? { [placeName, city].compactMap { $0 }.joined(separator: ", ").nilIfEmpty }

    func request() {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "ogShots") { return } // ponytail: screenshot runs skip the permission alert
        #endif
        if mgr.authorizationStatus == .notDetermined { mgr.requestWhenInUseAuthorization() } else { locationManagerDidChangeAuthorization(mgr) }
    }
    // ponytail: startUpdating, not one-shot requestLocation — a single kCLErrorLocationUnknown (indoors, weak GPS) left "Locating…" forever.
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        switch m.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: unavailable = false; m.startUpdatingLocation()
        case .denied, .restricted: unavailable = true
        default: break
        }
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.last else { return }
        current = l
        m.stopUpdatingLocation()
        Task {
            guard let p = try? await CLGeocoder().reverseGeocodeLocation(l).first else { return }
            placeName = p.areasOfInterest?.first ?? p.name ?? p.thoroughfare
            city = p.locality ?? p.subAdministrativeArea
            country = p.isoCountryCode
        }
    }
    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        print("location", error)  // locationUnknown is transient: the manager keeps trying
        if (error as? CLError)?.code == .denied { unavailable = true; m.stopUpdatingLocation() }
    }

    /// Forward geocode a typed place for the Lost search.
    static func geocode(_ text: String) async -> CLLocation? { await place(text)?.location }
    static func place(_ text: String) async -> CLPlacemark? { (try? await CLGeocoder().geocodeAddressString(text))?.first }
}

extension String { var nilIfEmpty: String? { isEmpty ? nil : self } }
