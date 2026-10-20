import BiteDesignSystem
import BiteDomain
import PhotosUI
import SwiftUI

/// The capture sheet (PRD CAP-1 to CAP-8): every way to log a meal, in one sheet.
///
/// It opens in the mode of the entry point that presented it. One camera session serves
/// Photo, Barcode and Label, so switching between them is instant (Photo swaps to the LiDAR
/// camera on Pro iPhones, for depth); the camera stops in
/// Describe and Recent, when a draft is being confirmed, in the background, and when the
/// sheet closes.
struct CaptureView: View {
    let initialMode: CaptureMode

    @Environment(\.mealAnalyzer) private var analyzer
    @Environment(\.cameraFactory) private var cameraFactory
    @Environment(\.dismiss) private var dismiss
    @State private var model: CaptureViewModel?
    @State private var camera: (any CameraControlling)?

    var body: some View {
        NavigationStack {
            if let model, let camera {
                CaptureContent(model: model, camera: camera) { dismiss() }
            } else {
                Color.clear
            }
        }
        .task {
            guard model == nil else { return }
            model = CaptureViewModel(mode: initialMode, analyzer: analyzer)
            camera = cameraFactory.make()
            analyzer.prewarm()
        }
        .accessibilityIdentifier("capture-sheet")
    }
}

private struct CaptureContent: View {
    @Bindable var model: CaptureViewModel
    let camera: any CameraControlling
    /// Closes the sheet.
    let onFinish: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var pickedItem: PhotosPickerItem?
    @State private var loader = LibraryPhotoLoader()
    @Environment(AppPreferences.self) private var preferences
    @State private var showsGeminiConsent = false
    @State private var pendingPhoto: (DraftPhoto, MealSource)?

    private var showsCamera: Bool {
        guard model.mode.usesCamera else { return false }
        switch model.phase {
        case .capturing, .analyzing: return true
        case .selecting, .confirming, .failed: return false
        }
    }

    private var wantsCameraRunning: Bool {
        showsCamera && scenePhase == .active
    }

    var body: some View {
        Group {
            if case .confirming(let draft) = model.phase {
                MealEditorHost(mode: .create, draft: draft, onFinish: onFinish)
            } else if case .selecting(let draft) = model.phase {
                RecognitionSelectionView(draft: draft) { model.confirmSelection($0) }
            } else {
                capture
            }
        }
        .task(id: wantsCameraRunning) {
            guard wantsCameraRunning else {
                await camera.stop()
                return
            }
            if camera.access == .notDetermined {
                await camera.requestAccess()
            }
            await camera.setPrefersDepth(model.mode == .photo)
            await camera.start()
        }
        .onAppear { FlowSignpost.end(.captureOpen) }
        .onChange(of: model.mode) { _, mode in
            FlowSignpost.end(.modeSwitch)
            Task { await camera.setPrefersDepth(mode == .photo) }
        }
        .onDisappear {
            model.cancelAnalysis()
            loader.cancel()
            Task { await camera.stop() }
        }
        .photosPicker(
            isPresented: $model.isLibraryPickerPresented,
            selection: $pickedItem,
            matching: .images,
            preferredItemEncoding: .current
        )
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            Task { await loadLibraryPhoto(item) }
        }
        .sensoryFeedback(.success, trigger: model.barcodeConfirmations)
        .sheet(isPresented: $showsGeminiConsent) {
            GeminiConsentView(
                onAllow: { answerGeminiConsent(enabled: true) },
                onNotNow: {
                    answerGeminiConsent(enabled: false)
                })
        }
    }

    private func submitPhoto(_ photo: DraftPhoto, source: MealSource) {
        if !preferences.cloudRecognitionPrompted {
            pendingPhoto = (photo, source)
            showsGeminiConsent = true
        } else {
            model.analyze(.photo(photo, source: source))
        }
    }

    private func answerGeminiConsent(enabled: Bool) {
        preferences.cloudRecognitionPrompted = true
        preferences.cloudRecognitionEnabled = enabled
        showsGeminiConsent = false
        if let pending = pendingPhoto {
            pendingPhoto = nil
            model.analyze(.photo(pending.0, source: pending.1))
        }
    }

    private var capture: some View {
        ZStack {
            if showsCamera {
                CameraPreview(camera: camera)
            } else {
                Rectangle().fill(.biteBackground).ignoresSafeArea()
            }
            content
        }
        .safeAreaInset(edge: .bottom) {
            if model.phase == .capturing, loader.progress == nil, !model.isTypingDescription {
                CaptureModeBar(selection: model.mode) { mode in
                    FlowSignpost.begin(.modeSwitch)
                    withAnimation(.snappy(duration: 0.2)) { model.select(mode) }
                }
            }
        }
        .navigationTitle(Text(.captureTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close, action: onFinish)
                    .accessibilityIdentifier("capture-close")
            }
        }
    }

    @ViewBuilder private var content: some View {
        if let progress = loader.progress {
            AnalyzingView(message: .captureLoadingLibraryPhoto, progress: progress) { loader.cancel() }
        } else {
            switch model.phase {
            case .capturing:
                capturing
            case .analyzing(let input):
                AnalyzingView(
                    message: input.progressMessage,
                    detailSteps: input.progressDetails(cloudEnabled: preferences.cloudRecognitionEnabled)
                ) { model.cancelAnalysis() }
            case .selecting, .confirming:
                EmptyView()
            case .failed(let failure):
                CaptureFailureView(content: failure) { action in
                    withAnimation(.snappy(duration: 0.2)) { model.perform(action) }
                }
            }
        }
    }

    @ViewBuilder private var capturing: some View {
        if model.mode.usesCamera, let problem = CameraProblem(access: camera.access, status: camera.status) {
            CameraProblemView(
                problem: problem,
                onChooseLibrary: { model.isLibraryPickerPresented = true },
                onDescribe: { model.select(.describe) }
            )
        } else {
            switch model.mode {
            case .photo:
                PhotoModeView(
                    camera: camera, model: model, onPhoto: submitPhoto,
                    onRequestGeminiConsent: { showsGeminiConsent = true })
            case .barcode: BarcodeModeView(camera: camera, model: model)
            case .label: LabelModeView(camera: camera, model: model)
            case .describe: DescribeModeView(model: model)
            case .recent: RecentModeView(model: model)
            }
        }
    }

    private func loadLibraryPhoto(_ item: PhotosPickerItem) async {
        let isLabel = model.mode == .label
        guard let data = await loader.load(item) else {
            if !Task.isCancelled {
                model.fail(
                    isLabel ? .labelUnreadable : .imageUnreadable, input: isLabel ? .label : .photo(fromLibrary: true))
            }
            return
        }
        if isLabel {
            model.analyze(.label(imageData: data, barcode: model.pendingBarcode))
        } else {
            submitPhoto(DraftPhoto(data: data), source: .library)
        }
    }
}

#if DEBUG
    #Preview("Photo", traits: .seededDependencies) {
        CaptureView(initialMode: .photo)
    }

    #Preview("Barcode, dark", traits: .seededDependencies) {
        CaptureView(initialMode: .barcode)
            .preferredColorScheme(.dark)
    }

    #Preview("Label, AX5", traits: .seededDependencies) {
        CaptureView(initialMode: .label)
            .dynamicTypeSize(.accessibility5)
    }

    #Preview("Failure", traits: .seededDependencies) {
        CaptureFailurePreview()
    }

    #Preview("Camera denied", traits: .seededDependencies) {
        CameraProblemView(problem: .denied, onChooseLibrary: {}, onDescribe: {})
    }

    private struct CaptureFailurePreview: View {
        var body: some View {
            if let content = FailureContent(error: .productNotFound, input: .barcode) {
                CaptureFailureView(content: content) { _ in }
                    .background(.biteBackground)
            }
        }
    }
#endif
