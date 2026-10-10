#if DEBUG
    import BiteDesignSystem
    import BiteDomain
    import SwiftUI

    /// Runs a recognizer variant over the saved benchmark on this device. Debug builds only.
    ///
    /// Device runs give the exit-gate latency and are the only way to run the Core AI
    /// variants. Reports are saved under `Documents/Benchmark/results`.
    struct BenchmarkRunView: View {
        @Environment(\.benchmarkRunner) private var runner
        @State private var variant = "v1-fm-vision"
        @State private var angle = BenchmarkMeal.Angle.top
        @State private var progress: (done: Int, total: Int)?
        @State private var report: String?
        @State private var failure: String?
        @State private var task: Task<Void, Never>?

        var body: some View {
            Form {
                Section {
                    Picker(selection: $variant) {
                        ForEach(runner.variants, id: \.self) { Text(verbatim: $0).tag($0) }
                    } label: {
                        Text(verbatim: "Variant")
                    }
                    Picker(selection: $angle) {
                        ForEach(BenchmarkMeal.Angle.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
                    } label: {
                        Text(verbatim: "Photo")
                    }
                }

                Section {
                    if task == nil {
                        Button(action: run) {
                            Text(verbatim: "Run")
                        }
                        .accessibilityIdentifier("benchmark-run")
                    } else {
                        Button(role: .cancel) {
                            task?.cancel()
                        } label: {
                            Text(verbatim: "Stop")
                        }
                    }
                    if let progress {
                        ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1))) {
                            Text(verbatim: "\(progress.done) of \(progress.total) meals")
                        }
                    }
                }

                if let failure {
                    Section {
                        Text(verbatim: failure)
                            .foregroundStyle(.red)
                    }
                }

                if let report {
                    Section {
                        Text(verbatim: report)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    } header: {
                        Text(verbatim: "Report")
                    } footer: {
                        Text(verbatim: "Saved in Benchmark/results with rows.json for calibration.")
                    }
                }
            }
            .navigationTitle(Text(verbatim: "Run benchmark"))
            .toolbar {
                if let report {
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: report) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel(Text(verbatim: "Share report"))
                    }
                }
            }
            .onDisappear { task?.cancel() }
        }

        private func run() {
            report = nil
            failure = nil
            progress = nil
            task = Task {
                do {
                    report = try await runner.run(
                        variant: variant, angle: angle, device: BenchmarkView.deviceModel
                    ) { done, total in
                        Task { @MainActor in progress = (done, total) }
                    }
                } catch is CancellationError {
                    failure = "Stopped."
                } catch {
                    failure = String(describing: error)
                }
                task = nil
            }
        }
    }
#endif
