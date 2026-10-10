#if DEBUG
    import BiteDesignSystem
    import BiteDomain
    import BiteServices
    import SwiftUI

    /// Photographs one meal from the top and at 45 degrees, then records each weighed item.
    struct BenchmarkMealForm: View {
        @Environment(\.dismiss) private var dismiss
        @State private var meal: BenchmarkMeal
        @State private var rows: [ItemRow]
        @State private var newPhotos: [BenchmarkMeal.Angle: Data] = [:]
        @State private var camera: any CameraControlling
        @State private var deliversDepth = false
        @State private var saveError: String?

        private let library: BenchmarkLibrary

        init(meal: BenchmarkMeal, library: BenchmarkLibrary) {
            _meal = State(initialValue: meal)
            _rows = State(initialValue: meal.items.map(ItemRow.init) + (meal.items.isEmpty ? [ItemRow()] : []))
            self.library = library
            #if targetEnvironment(simulator)
                _camera = State(initialValue: FakeCamera())
            #else
                _camera = State(initialValue: CameraController(prefersDepth: true))
            #endif
        }

        var body: some View {
            NavigationStack {
                Form {
                    Section {
                        ZStack(alignment: .bottom) {
                            CameraPreview(camera: camera)
                                .frame(height: 320)
                                .clipShape(BiteRadius.shape(BiteRadius.medium))
                            HStack(spacing: BiteSpacing.medium) {
                                ForEach(BenchmarkMeal.Angle.allCases, id: \.self) { angle in
                                    Button {
                                        Task { await capture(angle) }
                                    } label: {
                                        Label {
                                            Text(verbatim: angle.title)
                                        } icon: {
                                            Image(systemName: hasPhoto(angle) ? "checkmark.circle.fill" : "camera.fill")
                                        }
                                    }
                                    .buttonStyle(.glassProminent)
                                    .accessibilityIdentifier("benchmark-capture-\(angle.rawValue)")
                                }
                            }
                            .padding(.bottom, BiteSpacing.small)
                        }
                        .listRowInsets(EdgeInsets())
                    } footer: {
                        Text(
                            verbatim: deliversDepth
                                ? "LiDAR depth is saved inside each photo."
                                : "No LiDAR on this camera: photos have no depth."
                        )
                    }

                    Section {
                        Picker(selection: $meal.cuisine) {
                            ForEach(CuisineGroup.allCases, id: \.self) { group in
                                Text(verbatim: group.benchmarkTitle).tag(group)
                            }
                        } label: {
                            Text(verbatim: "Cuisine")
                        }
                        .pickerStyle(.segmented)
                    }

                    Section {
                        ForEach($rows) { $row in
                            VStack(alignment: .leading) {
                                TextField(text: $row.name) { Text(verbatim: "Item, e.g. Dal tadka") }
                                HStack {
                                    TextField(text: $row.grams) { Text(verbatim: "Grams") }
                                        .keyboardType(.decimalPad)
                                    TextField(text: $row.count) { Text(verbatim: "Pieces (optional)") }
                                        .keyboardType(.decimalPad)
                                }
                                .font(.biteCallout)
                            }
                        }
                        .onDelete { rows.remove(atOffsets: $0) }
                        Button {
                            rows.append(ItemRow())
                        } label: {
                            Text(verbatim: "Add item")
                        }
                    } header: {
                        Text(verbatim: "Weighed items")
                    } footer: {
                        Text(verbatim: "Weigh each component before eating; enter drinks in grams too.")
                    }

                    Section {
                        TextField(text: $meal.notes, axis: .vertical) {
                            Text(verbatim: "Notes: lighting, covered bowl, shared plate")
                        }
                    }

                    if let saveError {
                        Text(verbatim: saveError).foregroundStyle(.red)
                    }
                }
                .navigationTitle(Text(verbatim: "Weighed meal"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm, action: save)
                            .disabled(!canSave)
                            .accessibilityIdentifier("benchmark-save")
                    }
                }
                .task {
                    await camera.requestAccess()
                    await camera.start()
                    if let controller = camera as? CameraController {
                        deliversDepth = await controller.deliversDepth
                    }
                }
                .onDisappear {
                    Task { await camera.stop() }
                }
            }
        }

        private var items: [BenchmarkMeal.Item] {
            rows.compactMap(\.item)
        }

        private var canSave: Bool {
            !items.isEmpty && (!meal.photos.isEmpty || !newPhotos.isEmpty)
        }

        private func hasPhoto(_ angle: BenchmarkMeal.Angle) -> Bool {
            newPhotos[angle] != nil || meal.photos.contains { $0.angle == angle }
        }

        private func capture(_ angle: BenchmarkMeal.Angle) async {
            do {
                newPhotos[angle] = try await camera.capturePhoto()
                if meal.photos.isEmpty {
                    meal.capturedAt = .now
                }
            } catch {
                saveError = "The camera couldn't take a photo. Try again."
            }
        }

        private func save() {
            var saved = meal
            saved.items = items
            var files: [String: Data] = [:]
            for (angle, data) in newPhotos {
                let file = "\(angle.rawValue).heic"
                files[file] = data
                saved.photos.removeAll { $0.angle == angle }
                saved.photos.append(BenchmarkMeal.Photo(file: file, angle: angle, hasDepth: deliversDepth))
            }
            saved.photos.sort { $0.angle.rawValue > $1.angle.rawValue }
            do {
                try library.save(saved, photos: files)
                dismiss()
            } catch {
                saveError = "Couldn't save: \(error.localizedDescription)"
            }
        }
    }

    /// One editable item line.
    private struct ItemRow: Identifiable {
        let id = UUID()
        var name = ""
        var grams = ""
        var count = ""
        var foodID: String?

        init() {}

        init(_ item: BenchmarkMeal.Item) {
            name = item.name
            grams = item.grams.formatted(.number.grouping(.never))
            count = item.count?.formatted(.number.grouping(.never)) ?? ""
            foodID = item.foodID
        }

        var item: BenchmarkMeal.Item? {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let grams = Self.number(grams), grams > 0 else { return nil }
            return BenchmarkMeal.Item(name: trimmed, foodID: foodID, grams: grams, count: Self.number(count))
        }

        private static func number(_ text: String) -> Double? {
            Double(text.replacing(",", with: ".").trimmingCharacters(in: .whitespaces))
        }
    }

    extension BenchmarkMeal.Angle {
        fileprivate var title: String {
            switch self {
            case .top: "Top"
            case .angled: "45°"
            }
        }
    }
#endif
