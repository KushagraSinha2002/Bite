import AVFoundation
import BiteDomain
import CoreGraphics
import Observation

/// Whether the user let Bite use the camera.
nonisolated enum CameraAccess: Equatable {
    case notDetermined
    case authorized
    case denied
    /// Blocked by parental controls or device management; Settings can't change it.
    case restricted
}

/// Why the system paused the camera.
nonisolated enum CameraInterruption: Equatable {
    case inUseByAnotherApp
    case systemPressure
    case multitasking
    case other
}

/// What the camera is doing.
nonisolated enum CameraStatus: Equatable {
    case stopped
    case starting
    case running
    case interrupted(CameraInterruption)
    /// This device has no usable back camera, such as the simulator.
    case unavailable
    case failed
}

/// Why taking a photo failed.
nonisolated enum CameraError: Error, Equatable {
    case notRunning
    case captureFailed
}

/// The camera behind the capture sheet, so views and tests can use a fake.
///
/// One session serves Photo, Barcode and Label modes, so switching modes never restarts it.
@MainActor
protocol CameraControlling: AnyObject, Observable {
    var access: CameraAccess { get }
    var status: CameraStatus { get }
    var isTorchAvailable: Bool { get }
    var isTorchOn: Bool { get }
    /// The live session for the preview layer, or `nil` for a fake camera.
    var previewSession: CameraSession? { get }

    /// Asks for camera access if it hasn't been decided.
    func requestAccess() async
    /// Starts the session; does nothing without access.
    func start() async
    /// Stops the session and turns the torch off.
    func stop() async
    /// Takes a still photo and returns its encoded data.
    func capturePhoto() async throws(CameraError) -> Data
    func setTorch(_ isOn: Bool) async
    /// Focuses and exposes at a point in device coordinates (0...1, landscape-right).
    func focus(atDevicePoint point: CGPoint) async
    /// Barcodes read the same in two consecutive frames with a valid check digit.
    /// Scanning runs while the stream is consumed; a new call replaces the previous stream.
    func barcodes() -> AsyncStream<Barcode>
    /// Stops reading barcodes and ends the current stream.
    func stopBarcodes() async
    /// Uses the LiDAR camera, so photos carry depth for portions, where there is one. It has
    /// no macro lens, so barcode and label scanning turn this off.
    func setPrefersDepth(_ prefersDepth: Bool) async
}

/// The capture session, shareable with the preview layer on the main thread.
///
/// `AVCaptureSession` may be configured on one serial queue while a preview layer on the
/// main thread displays it; this box lets both hold it.
nonisolated final class CameraSession: @unchecked Sendable {
    let session = AVCaptureSession()
}
