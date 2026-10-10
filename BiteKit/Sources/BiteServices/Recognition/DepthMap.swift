import AVFoundation
import CoreVideo
import Foundation
import ImageIO

/// An absolute depth map embedded in a photo by the LiDAR camera, with the intrinsics to
/// turn pixels into metres.
struct DepthMap: Sendable {
    var width: Int
    var height: Int
    /// Metres from the camera, row-major; non-finite where unknown.
    var depths: [Float]
    /// Focal lengths and principal point in depth-map pixels.
    var fx: Double
    var fy: Double
    var cx: Double
    var cy: Double

    /// The depth map in `photo`, or `nil` when it has none or only relative depth (portrait
    /// mode's disparity), which can't measure volume.
    static func read(from photo: Data) -> DepthMap? {
        guard let source = CGImageSourceCreateWithData(photo as CFData, nil) else { return nil }
        for type in [kCGImageAuxiliaryDataTypeDepth, kCGImageAuxiliaryDataTypeDisparity] {
            guard let info = CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, 0, type) as? [AnyHashable: Any],
                let original = try? AVDepthData(fromDictionaryRepresentation: info),
                original.depthDataAccuracy == .absolute,
                let calibration = original.cameraCalibrationData
            else { continue }
            let depth = original.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32)
            return DepthMap(buffer: depth.depthDataMap, calibration: calibration)
        }
        return nil
    }

    init(width: Int, height: Int, depths: [Float], fx: Double, fy: Double, cx: Double, cy: Double) {
        self.width = width
        self.height = height
        self.depths = depths
        self.fx = fx
        self.fy = fy
        self.cx = cx
        self.cy = cy
    }

    private init?(buffer: CVPixelBuffer, calibration: AVCameraCalibrationData) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        var depths = [Float](repeating: .nan, count: width * height)
        for row in 0..<height {
            let line = base.advanced(by: row * rowBytes).assumingMemoryBound(to: Float.self)
            for column in 0..<width {
                depths[row * width + column] = line[column]
            }
        }
        let intrinsics = calibration.intrinsicMatrix
        let scale = Double(width) / Double(calibration.intrinsicMatrixReferenceDimensions.width)
        self.init(
            width: width, height: height, depths: depths, fx: Double(intrinsics.columns.0.x) * scale,
            fy: Double(intrinsics.columns.1.y) * scale, cx: Double(intrinsics.columns.2.x) * scale,
            cy: Double(intrinsics.columns.2.y) * scale)
    }

    /// Millilitres of everything standing more than `minimumHeight` metres above the table,
    /// which is the plane most points lie on. Plates are thinner than the default, so they
    /// don't count; bowls and cups count from the outside. Most accurate from straight above.
    ///
    /// `nil` when no plane fits most of the photo, for example a close-up with no table.
    func volumeAboveTable(minimumHeight: Double = 0.015) -> Double? {
        let points = points(step: 2)
        guard points.count >= 100, let plane = Plane.fit(points, tolerance: 0.006) else { return nil }
        var volume = 0.0
        for point in points {
            let height = plane.height(of: point.position)
            if height > minimumHeight {
                volume += height * point.area
            }
        }
        return volume * 1_000_000
    }

    private struct Point {
        var position: SIMD3<Double>
        /// The patch of surface this sample stands for, in square metres.
        var area: Double
    }

    /// Every `step`th valid pixel in each direction, as a camera-space point in metres.
    private func points(step: Int) -> [Point] {
        var points: [Point] = []
        for row in stride(from: 0, to: height, by: step) {
            for column in stride(from: 0, to: width, by: step) {
                let z = Double(depths[row * width + column])
                guard z.isFinite, z > 0.05, z < 3 else { continue }
                let position = SIMD3((Double(column) - cx) * z / fx, (Double(row) - cy) * z / fy, z)
                points.append(Point(position: position, area: Double(step * step) * z * z / (fx * fy)))
            }
        }
        return points
    }

    /// A plane `normal · p = offset`, with the normal pointing towards the camera.
    private struct Plane {
        var normal: SIMD3<Double>
        var offset: Double

        /// How far `point` is above the plane, towards the camera.
        func height(of point: SIMD3<Double>) -> Double {
            (normal * point).sum() - offset
        }

        /// The plane through the most points within `tolerance` metres (RANSAC), refined
        /// by least squares, or `nil` when it holds under 30% of them.
        static func fit(_ points: [Point], tolerance: Double) -> Plane? {
            var generator = SeededGenerator(seed: 0x0B17E)
            var best: (plane: Plane, inliers: Int)?
            for _ in 0..<200 {
                let a = points[Int.random(in: points.indices, using: &generator)].position
                let b = points[Int.random(in: points.indices, using: &generator)].position
                let c = points[Int.random(in: points.indices, using: &generator)].position
                guard let plane = Plane(a, b, c) else { continue }
                let inliers = points.count { abs(plane.height(of: $0.position)) < tolerance }
                if inliers > best?.inliers ?? 0 {
                    best = (plane, inliers)
                }
            }
            guard let best, Double(best.inliers) >= 0.3 * Double(points.count) else { return nil }
            return best.plane
        }

        private init?(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) {
            let cross = Self.cross(b - a, c - a)
            let length = (cross * cross).sum().squareRoot()
            guard length > 1e-9 else { return nil }
            var normal = cross / length
            if normal.z > 0 {
                normal = -normal
            }
            self.normal = normal
            offset = (normal * a).sum()
        }

        private static func cross(_ u: SIMD3<Double>, _ v: SIMD3<Double>) -> SIMD3<Double> {
            SIMD3(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x)
        }
    }
}

/// SplitMix64, so plane fitting gives the same answer for the same photo.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
