# ADR-008: Capture stack

- Status: Accepted
- Date: 2026-10-09

## Context

The capture sheet offers Photo, Barcode, Label, Describe and Recent modes. CAP-1 requires a live camera within 1 second; CAP-8 requires mode switches under 300 ms with no lost state. Labels must be read offline (CAP-6) and voice must be transcribed on-device without storing audio (CAP-4). The roadmap originally named VisionKit for barcodes and labels.

## Options considered

1. **VisionKit `DataScannerViewController`** for barcodes and text, plus a separate `AVCaptureSession` for photos. Least code for scanning, but each scanner owns its own camera session, so switching modes tears down and restarts the camera (well over 300 ms), and its UI is hard to match to Bite's.
2. **One `AVCaptureSession`** with a photo output and a barcode metadata output, Vision for label text, and SpeechAnalyzer for voice. More code, but one camera session serves every camera mode.
3. **Third-party scanning SDKs.** Need an ADR each, add size, and send nothing useful that Apple frameworks don't already provide.

## Decision

Option 2.

- **Camera:** one `AVCaptureSession` with `AVCapturePhotoOutput` and `AVCaptureMetadataOutput` for EAN-13, EAN-8 and UPC-E. The metadata output is enabled only in Barcode mode. The session uses the virtual (multi-camera) device where available so close-up barcodes switch to the macro camera automatically. It starts on a background queue and stops when the sheet closes or the app goes to the background.
- **Barcode acceptance:** a code must be read identically in two consecutive frames and pass its GTIN check digit, which rejects most misreads.
- **Labels:** a still photo is read on-device with Vision's `RecognizeDocumentsRequest`, which understands tables, falling back to `RecognizeTextRequest`. A pure parser turns the text into values. The label photo is discarded after reading.
- **Voice:** `SpeechAnalyzer` with `SpeechTranscriber`, fed from `AVAudioEngine` buffers. Audio is never written to disk. The on-device model is installed through `AssetInventory` with visible progress. Unsupported locales fall back to `SFSpeechRecognizer` with on-device recognition required.
- **Library:** the system `PhotosPicker`, which needs no photo library permission (CAP-2).
- **Testing:** the camera sits behind a `CameraControlling` protocol with a fake for the simulator, previews and UI tests.

## Consequences

- Mode switches change outputs and overlays on a running session instead of restarting the camera.
- Bite owns interruption handling (phone calls, camera in use, thermal pressure) and permission states.
- Purpose strings are needed for the camera, the microphone and speech recognition (fallback only).
- Label parsing is deterministic and unit-tested against recorded OCR output.

## Revisit when

- VisionKit's scanner can share a session or meet the 300 ms switch budget.
- Phase 2 recognition needs frames from the same session (it can add a video data output).
