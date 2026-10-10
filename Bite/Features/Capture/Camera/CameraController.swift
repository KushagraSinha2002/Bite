import AVFoundation
import BiteDomain
import OSLog
import Observation

/// The device camera (ADR-008): one session with a photo output and a barcode output.
///
/// The session runs on its own serial queue inside ``CaptureService``, so starting it
/// never blocks the interface. It uses the back virtual camera where there is one, so
/// close-up barcodes switch to the macro lens automatically, and the LiDAR camera for meal
/// photos when depth is preferred (ADR-009).
@Observable
final class CameraController: CameraControlling {
    private(set) var access: CameraAccess = CameraController.currentAccess()
    private(set) var status: CameraStatus = .stopped
    private(set) var isTorchAvailable = false
    private(set) var isTorchOn = false
    let previewSession: CameraSession?

    @ObservationIgnored private let service: CaptureService
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []

    /// Creates the camera.
    ///
    /// - Parameter prefersDepth: Use the LiDAR depth camera where there is one and embed
    ///   its depth map and calibration in each photo. It has no macro lens, so barcode and
    ///   label scanning keep the default camera.
    init(prefersDepth: Bool = false) {
        let session = CameraSession()
        previewSession = session
        service = CaptureService(session: session, prefersDepth: prefersDepth)
        observe(session.session)
    }

    /// Whether photos carry a depth map, known once the camera has started.
    var deliversDepth: Bool {
        get async { await service.deliversDepth }
    }

    func setPrefersDepth(_ prefersDepth: Bool) async {
        isTorchOn = false
        await service.setPrefersDepth(prefersDepth)
    }

    isolated deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func requestAccess() async {
        if Self.currentAccess() == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        access = Self.currentAccess()
    }

    func start() async {
        access = Self.currentAccess()
        guard access == .authorized, status == .stopped || status == .failed else { return }
        status = .starting
        do {
            isTorchAvailable = try await service.start()
            if status == .starting {
                status = .running
            }
        } catch {
            Log.capture.error("Camera failed to start: \(String(describing: error))")
            status = error == .unavailable ? .unavailable : .failed
        }
    }

    func stop() async {
        isTorchOn = false
        if status != .unavailable {
            status = .stopped
        }
        await service.stop()
    }

    func capturePhoto() async throws(CameraError) -> Data {
        guard status == .running else { throw .notRunning }
        return try await service.capturePhoto()
    }

    func setTorch(_ isOn: Bool) async {
        isTorchOn = await service.setTorch(isOn)
    }

    func focus(atDevicePoint point: CGPoint) async {
        await service.focus(at: point)
    }

    func barcodes() -> AsyncStream<Barcode> {
        let (stream, continuation) = AsyncStream.makeStream(of: Barcode.self, bufferingPolicy: .bufferingNewest(1))
        let service = service
        Task { await service.startBarcodes(continuation) }
        return stream
    }

    func stopBarcodes() async {
        await service.stopBarcodes()
    }

    // MARK: Session events

    private static func currentAccess() -> CameraAccess {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .authorized
        case .denied: .denied
        case .restricted: .restricted
        default: .notDetermined
        }
    }

    private func observe(_ session: AVCaptureSession) {
        let center = NotificationCenter.default
        observers.append(
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: .main) {
                [weak self] notification in
                let reason = (notification.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int)
                    .flatMap(AVCaptureSession.InterruptionReason.init(rawValue:))
                MainActor.assumeIsolated { self?.interrupted(reason) }
            })
        observers.append(
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated { self?.interruptionEnded() }
            })
        observers.append(
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: .main) {
                [weak self] notification in
                let code = (notification.userInfo?[AVCaptureSessionErrorKey] as? AVError)?.code
                MainActor.assumeIsolated { self?.failed(code) }
            })
        observers.append(
            center.addObserver(forName: AVCaptureDevice.subjectAreaDidChangeNotification, object: nil, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated { self?.subjectAreaChanged() }
            })
    }

    private func interrupted(_ reason: AVCaptureSession.InterruptionReason?) {
        guard status == .running || status == .starting else { return }
        isTorchOn = false
        switch reason {
        case .videoDeviceInUseByAnotherClient: status = .interrupted(.inUseByAnotherApp)
        case .videoDeviceNotAvailableDueToSystemPressure: status = .interrupted(.systemPressure)
        case .videoDeviceNotAvailableWithMultipleForegroundApps: status = .interrupted(.multitasking)
        default: status = .interrupted(.other)
        }
    }

    private func interruptionEnded() {
        if case .interrupted = status {
            status = .running
        }
    }

    private func failed(_ code: AVError.Code?) {
        guard status != .stopped else { return }
        Log.capture.error("Camera runtime error: \(String(describing: code))")
        isTorchOn = false
        status = .failed
        if code == .mediaServicesWereReset {
            Task { await start() }
        }
    }

    private func subjectAreaChanged() {
        let service = service
        Task { await service.resumeContinuousFocus() }
    }
}

/// Owns the capture session and runs every call on the session's serial queue.
actor CaptureService {
    enum StartError: Error {
        case unavailable
        case configurationFailed
    }

    private nonisolated let queue = DispatchSerialQueue(label: "com.kushagrasinha.Bite.camera", qos: .userInitiated)
    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    private let cameraSession: CameraSession
    private var session: AVCaptureSession { cameraSession.session }
    private var device: AVCaptureDevice?
    private let photoOutput = AVCapturePhotoOutput()
    private let metadataOutput = AVCaptureMetadataOutput()
    private var metadataDelegate: MetadataDelegate?
    private var photoDelegates: [Int64: PhotoCaptureDelegate] = [:]
    private var isConfigured = false
    private var prefersDepth: Bool
    private(set) var deliversDepth = false

    init(session: CameraSession, prefersDepth: Bool) {
        cameraSession = session
        self.prefersDepth = prefersDepth
    }

    /// Swaps between the LiDAR camera and the default camera once configured; otherwise
    /// remembers the preference for ``start()``.
    func setPrefersDepth(_ prefersDepth: Bool) {
        guard prefersDepth != self.prefersDepth else { return }
        self.prefersDepth = prefersDepth
        guard isConfigured, let current = session.inputs.first as? AVCaptureDeviceInput else { return }
        let device = Self.device(prefersDepth: prefersDepth)
        guard let device, device != current.device, let input = try? AVCaptureDeviceInput(device: device) else {
            return
        }
        _ = setTorch(false)
        session.beginConfiguration()
        session.removeInput(current)
        if session.canAddInput(input) {
            session.addInput(input)
            use(device)
        } else {
            session.addInput(current)
        }
        session.commitConfiguration()
    }

    /// Configures the session once and starts it. Returns whether the camera has a torch.
    func start() throws(StartError) -> Bool {
        if !isConfigured {
            try configure()
        }
        if !session.isRunning {
            session.startRunning()
        }
        return device?.hasTorch ?? false
    }

    func stop() {
        _ = setTorch(false)
        stopBarcodes()
        if session.isRunning {
            session.stopRunning()
        }
    }

    func capturePhoto() async throws(CameraError) -> Data {
        guard session.isRunning else { throw .notRunning }
        let settings =
            photoOutput.availablePhotoCodecTypes.contains(.hevc)
            ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            : AVCapturePhotoSettings()
        settings.photoQualityPrioritization = .balanced
        if deliversDepth {
            settings.isDepthDataDeliveryEnabled = true
            settings.embedsDepthDataInPhoto = true
            settings.isDepthDataFiltered = true
        }
        let id = settings.uniqueID
        let result = await withCheckedContinuation {
            (continuation: CheckedContinuation<Result<Data, CameraError>, Never>) in
            let delegate = PhotoCaptureDelegate { continuation.resume(returning: $0) }
            photoDelegates[id] = delegate
            photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
        photoDelegates[id] = nil
        return try result.get()
    }

    /// Turns the torch on or off and returns whether it is on.
    func setTorch(_ isOn: Bool) -> Bool {
        guard let device, device.hasTorch, (try? device.lockForConfiguration()) != nil else { return false }
        defer { device.unlockForConfiguration() }
        if isOn {
            try? device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
        } else {
            device.torchMode = .off
        }
        return device.torchMode == .on
    }

    func focus(at point: CGPoint) {
        guard let device, (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.autoFocus) {
            device.focusPointOfInterest = point
            device.focusMode = .autoFocus
        }
        if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(.autoExpose) {
            device.exposurePointOfInterest = point
            device.exposureMode = .autoExpose
        }
    }

    /// Returns to continuous focus after a tap-to-focus once the scene changes.
    func resumeContinuousFocus() {
        guard let device else { return }
        configureContinuousFocus(device, center: true)
    }

    func startBarcodes(_ continuation: AsyncStream<Barcode>.Continuation) {
        metadataDelegate?.finish()
        let delegate = MetadataDelegate(continuation: continuation)
        metadataDelegate = delegate
        let id = delegate.id
        continuation.onTermination = { [weak self] _ in
            Task { await self?.stopBarcodes(id: id) }
        }
        metadataOutput.setMetadataObjectsDelegate(delegate, queue: queue)
        applyBarcodeTypes()
    }

    func stopBarcodes() {
        metadataOutput.metadataObjectTypes = []
        metadataOutput.setMetadataObjectsDelegate(nil, queue: nil)
        metadataDelegate?.finish()
        metadataDelegate = nil
    }

    private func stopBarcodes(id: UUID) {
        if metadataDelegate?.id == id {
            stopBarcodes()
        }
    }

    // MARK: Configuration

    private func configure() throws(StartError) {
        guard let device = Self.device(prefersDepth: prefersDepth) else { throw .unavailable }
        guard let input = try? AVCaptureDeviceInput(device: device) else { throw .configurationFailed }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(photoOutput), session.canAddOutput(metadataOutput)
        else { throw .configurationFailed }
        session.addInput(input)
        session.addOutput(photoOutput)
        session.addOutput(metadataOutput)
        photoOutput.maxPhotoQualityPrioritization = .balanced
        use(device)
        isConfigured = true
        applyBarcodeTypes()
    }

    /// Sets up a newly added input's device: depth delivery, zoom and focus.
    private func use(_ device: AVCaptureDevice) {
        deliversDepth = device.deviceType == .builtInLiDARDepthCamera && photoOutput.isDepthDataDeliverySupported
        photoOutput.isDepthDataDeliveryEnabled = deliversDepth
        if (try? device.lockForConfiguration()) != nil {
            // A virtual camera starts on its widest lens; begin at the main lens's framing.
            if let mainLens = device.virtualDeviceSwitchOverVideoZoomFactors.first {
                device.videoZoomFactor = CGFloat(truncating: mainLens)
            }
            device.isSubjectAreaChangeMonitoringEnabled = true
            device.unlockForConfiguration()
        }
        configureContinuousFocus(device, center: false)
        self.device = device
    }

    private func configureContinuousFocus(_ device: AVCaptureDevice, center: Bool) {
        guard (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        let middle = CGPoint(x: 0.5, y: 0.5)
        if device.isFocusModeSupported(.continuousAutoFocus) {
            if center, device.isFocusPointOfInterestSupported {
                device.focusPointOfInterest = middle
            }
            device.focusMode = .continuousAutoFocus
        }
        if device.isExposureModeSupported(.continuousAutoExposure) {
            if center, device.isExposurePointOfInterestSupported {
                device.exposurePointOfInterest = middle
            }
            device.exposureMode = .continuousAutoExposure
        }
    }

    private func applyBarcodeTypes() {
        guard isConfigured, metadataDelegate != nil else { return }
        let wanted: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce]
        metadataOutput.metadataObjectTypes = wanted.filter(metadataOutput.availableMetadataObjectTypes.contains)
    }

    private static func device(prefersDepth: Bool) -> AVCaptureDevice? {
        (prefersDepth ? AVCaptureDevice.default(.builtInLiDARDepthCamera, for: .video, position: .back) : nil)
            ?? backCamera()
    }

    private static func backCamera() -> AVCaptureDevice? {
        let preferred: [AVCaptureDevice.DeviceType] = [
            .builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera,
        ]
        let devices = AVCaptureDevice.DiscoverySession(deviceTypes: preferred, mediaType: .video, position: .back)
            .devices
        for type in preferred {
            if let device = devices.first(where: { $0.deviceType == type }) {
                return device
            }
        }
        return nil
    }
}

/// Receives one photo and reports it once.
private nonisolated final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: @Sendable (Result<Data, CameraError>) -> Void

    init(completion: @escaping @Sendable (Result<Data, CameraError>) -> Void) {
        self.completion = completion
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?
    ) {
        if error == nil, let data = photo.fileDataRepresentation() {
            completion(.success(data))
        } else {
            completion(.failure(.captureFailed))
        }
    }
}

/// Turns metadata frames into confirmed barcodes. Called only on the session queue.
private nonisolated final class MetadataDelegate: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable
{
    let id = UUID()
    private let continuation: AsyncStream<Barcode>.Continuation
    private var confirmer = BarcodeConfirmer()

    init(continuation: AsyncStream<Barcode>.Continuation) {
        self.continuation = continuation
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        let code = metadataObjects.lazy.compactMap { $0 as? AVMetadataMachineReadableCodeObject }.first
        let symbology: Barcode.Symbology =
            switch code?.type {
            case .ean13?: .ean13
            case .ean8?: .ean8
            case .upce?: .upcE
            default: .unknown
            }
        if let barcode = confirmer.read(code?.stringValue, symbology: symbology) {
            continuation.yield(barcode)
        }
    }

    func finish() {
        continuation.finish()
    }
}
