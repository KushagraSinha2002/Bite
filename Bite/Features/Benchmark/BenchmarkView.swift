#if DEBUG
    import BiteDesignSystem
    import BiteDomain
    import SwiftUI

    /// The weighed-meal benchmark kit (PRD REC-9). Debug builds only.
    ///
    /// Each saved meal is a folder under `Documents/Benchmark`, visible in the Files app.
    /// The protocol is in `docs/testing/phase-2-benchmark-protocol.md`.
    struct BenchmarkView: View {
        /// Meals per cuisine group in the pilot; the full benchmark needs about 40 per group.
        static let pilotTarget = 10

        @Environment(\.dismiss) private var dismiss
        @Environment(\.benchmarkStore) private var library
        @State private var meals: [BenchmarkMeal] = []
        @State private var editing: BenchmarkMeal?
        @State private var manifestURL: URL?

        var body: some View {
            NavigationStack {
                List {
                    Section {
                        ForEach(CuisineGroup.allCases, id: \.self) { group in
                            LabeledContent {
                                Text(verbatim: "\(meals.count { $0.cuisine == group }) / \(Self.pilotTarget)")
                                    .monospacedDigit()
                            } label: {
                                Text(verbatim: group.benchmarkTitle)
                            }
                        }
                    } header: {
                        Text(verbatim: "Pilot progress")
                    }

                    Section {
                        Button {
                            editing = BenchmarkMeal(capturedAt: .now, cuisine: .indian, device: Self.deviceModel)
                        } label: {
                            Label {
                                Text(verbatim: "New weighed meal")
                            } icon: {
                                Image(systemName: "plus.circle.fill")
                            }
                        }
                        .accessibilityIdentifier("benchmark-new")
                        NavigationLink {
                            BenchmarkRunView()
                        } label: {
                            Label {
                                Text(verbatim: "Run a recognizer")
                            } icon: {
                                Image(systemName: "gauge.with.dots.needle.67percent")
                            }
                        }
                        .disabled(meals.isEmpty)
                    }

                    Section {
                        ForEach(meals.reversed()) { meal in
                            Button {
                                editing = meal
                            } label: {
                                BenchmarkRow(meal: meal)
                            }
                            .tint(.primary)
                        }
                        .onDelete { offsets in
                            let reversed = Array(meals.reversed())
                            for index in offsets {
                                try? library.delete(reversed[index].id)
                            }
                            reload()
                        }
                    } header: {
                        Text(verbatim: "Meals (\(meals.count))")
                    }
                }
                .navigationTitle(Text(verbatim: "Benchmark"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        if let manifestURL {
                            ShareLink(item: manifestURL) {
                                Image(systemName: "square.and.arrow.up")
                            }
                            .accessibilityLabel(Text(verbatim: "Share manifest"))
                        }
                    }
                }
                .sheet(item: $editing, onDismiss: reload) { meal in
                    BenchmarkMealForm(meal: meal, library: library)
                }
                .onAppear(perform: reload)
            }
        }

        private func reload() {
            meals = (try? library.meals()) ?? []
            manifestURL = try? library.writeManifest()
        }

        /// The model identifier, for example `iPhone16,2`.
        static var deviceModel: String {
            var info = utsname()
            uname(&info)
            return withUnsafeBytes(of: &info.machine) { buffer in
                String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
            }
        }
    }

    private struct BenchmarkRow: View {
        let meal: BenchmarkMeal

        var body: some View {
            VStack(alignment: .leading, spacing: BiteSpacing.xxSmall) {
                HStack {
                    Text(verbatim: meal.items.map(\.name).formatted(.list(type: .and)))
                        .font(.biteBody.weight(.semibold))
                        .lineLimit(2)
                    Spacer()
                    if meal.photos.contains(where: \.hasDepth) {
                        Image(systemName: "cube.transparent")
                            .accessibilityLabel(Text(verbatim: "Has depth"))
                    }
                }
                Text(
                    verbatim:
                        "\(meal.cuisine.benchmarkTitle) · \(meal.totalGrams.formatted(.number.precision(.fractionLength(0)))) g · \(meal.photos.count) photos · \(meal.capturedAt.formatted(date: .abbreviated, time: .shortened))"
                )
                .font(.biteCaption)
                .foregroundStyle(.secondary)
            }
        }
    }

    extension CuisineGroup {
        /// The group's name in the benchmark screens.
        var benchmarkTitle: String {
            switch self {
            case .indian: "Indian"
            case .continental: "Continental"
            case .salad: "Salads"
            case .coffee: "Coffee"
            }
        }
    }
#endif
