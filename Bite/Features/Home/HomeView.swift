import BiteDesignSystem
import SwiftUI

/// Home: Bite at the top centre (PRD HOM-1), a greeting, today's summary, and the capture button.
struct HomeView: View {
    @Environment(AppRouter.self) private var router
    @Namespace private var transitionNamespace

    private static let captureTransitionID = "capture"

    var body: some View {
        @Bindable var router = router

        ScrollView {
            VStack(spacing: BiteSpacing.large) {
                VStack(spacing: BiteSpacing.small) {
                    MascotView(expression: .happy)
                    SpeechBubble {
                        Text(.homeGreeting)
                    }
                    .frame(maxWidth: 320)
                }
                .padding(.top, BiteSpacing.medium)

                TodaySection()
            }
            .padding(.horizontal, BiteSpacing.medium)
            .padding(.bottom, BiteSpacing.xxLarge)
        }
        .background(.biteBackground)
        .navigationTitle(Text(.appName))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    router.present(.capture)
                } label: {
                    Label {
                        Text(.captureButton)
                    } icon: {
                        Image(systemName: "camera.fill")
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(BiteColor.prominentFill)
                .accessibilityIdentifier("capture-button")
            }
            .matchedTransitionSource(id: Self.captureTransitionID, in: transitionNamespace)
        }
        .sheet(item: $router.sheet) { sheet in
            switch sheet {
            case .capture:
                CaptureView()
                    .navigationTransition(.zoom(sourceID: Self.captureTransitionID, in: transitionNamespace))
            }
        }
    }
}

/// Today's meals on Home. Phase 0 shows the empty state only; Phase 1 adds the totals.
private struct TodaySection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            Text(.homeTodayTitle)
                .font(.biteTitle)
                .foregroundStyle(.biteTextPrimary)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: BiteSpacing.xxSmall) {
                Text(.homeTodayEmptyTitle)
                    .font(.biteHeadline)
                    .foregroundStyle(.biteTextPrimary)
                Text(.homeTodayEmptyMessage)
                    .font(.biteCallout)
                    .foregroundStyle(.biteTextSecondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(BiteSpacing.large)
            .background(.biteSurface, in: BiteRadius.shape(BiteRadius.medium))
            .accessibilityElement(children: .combine)
        }
    }
}

#Preview("Light", traits: .seededDependencies) {
    NavigationStack {
        HomeView()
    }
}

#Preview("Dark", traits: .seededDependencies) {
    NavigationStack {
        HomeView()
    }
    .preferredColorScheme(.dark)
}
