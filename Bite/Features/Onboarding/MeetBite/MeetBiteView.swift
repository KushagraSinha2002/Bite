//
//  MeetBiteView.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

/// Screen 2 of onboarding: Meet Bite
/// Emotional bonding screen that establishes non-judgmental tone.
struct MeetBiteView: View {
    let onContinue: () -> Void
    
    // MARK: - Layout Constants
    private enum Layout {
        static let scrollThreshold: CGFloat = 700
        static let mascotSize: CGFloat = 180
        static let mascotBottomSpacing: CGFloat = 40
        static let titleBottomSpacing: CGFloat = 12
        static let subtitleBottomSpacing: CGFloat = 16
        static let bodyBottomSpacing: CGFloat = 48
        static let buttonBottomPadding: CGFloat = 10
        static let horizontalPadding: CGFloat = 24
        static let heroTopPadding: CGFloat = 120
    }
    
    // MARK: - Typography
    private enum Typography {
        static let titleSize: CGFloat = 34
        static let subtitleSize: CGFloat = 20
        static let bodySize: CGFloat = 17
        static let buttonSize: CGFloat = 17
    }
    
    // MARK: - Body
    var body: some View {
        GeometryReader { geometry in
            let needsScrolling = geometry.size.height < Layout.scrollThreshold
            let bottomSafeArea = geometry.safeAreaInsets.bottom
            let bottomPadding = bottomSafeArea + Layout.buttonBottomPadding
            
            ZStack {
                OnboardingBackgroundView()
                
                if needsScrolling {
                    scrollableContent(bottomPadding: bottomPadding)
                } else {
                    fullScreenContent()
                }
            }
        }
    }
    
    // MARK: - Layout Helpers
    private func fullScreenContent() -> some View {
        VStack(spacing: 0) {
            heroSection
                .padding(.top, Layout.heroTopPadding)
            
            Spacer()
            
            ctaSection
        }
        .padding(.horizontal, Layout.horizontalPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func scrollableContent(bottomPadding: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                heroSection
                    .padding(.top, Layout.heroTopPadding)
                
                Color.clear
                    .frame(height: 40)
                
                ctaSection
                    .padding(.bottom, bottomPadding)
            }
            .padding(.horizontal, Layout.horizontalPadding)
        }
    }
    
    // MARK: - Content Sections
    private var heroSection: some View {
        VStack(spacing: 0) {
            mascotView
                .padding(.bottom, Layout.mascotBottomSpacing)
            
            titleView
                .padding(.bottom, Layout.titleBottomSpacing)
            
            subtitleView
                .padding(.bottom, Layout.subtitleBottomSpacing)
            
            bodyView
                .padding(.bottom, Layout.bodyBottomSpacing)
        }
    }
    
    private var mascotView: some View {
        Image("bite_mascot_v2_happy")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: Layout.mascotSize, height: Layout.mascotSize)
            .biteIdleAnimation()
    }
    
    private var titleView: some View {
        Text(L10n.meetBiteTitle)
            .font(.system(size: Typography.titleSize, weight: .bold))
            .foregroundColor(BiteColors.textPrimary)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
    
    private var subtitleView: some View {
        Text(L10n.meetBiteSubtitle)
            .font(.system(size: Typography.subtitleSize, weight: .medium))
            .foregroundColor(BiteColors.textSecondary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
    }
    
    private var bodyView: some View {
        Text(L10n.meetBiteBody)
            .font(.system(size: Typography.bodySize, weight: .regular))
            .foregroundColor(BiteColors.textSecondary)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.85)
    }
    
    private var ctaSection: some View {
        PrimaryPillButton(title: L10n.meetBiteContinue, action: onContinue)
    }
}

// MARK: - Previews
#Preview("Dark Mode - iPhone 15 Pro") {
    MeetBiteView(onContinue: {})
        .preferredColorScheme(.dark)
}

#Preview("Light Mode - iPhone 15 Pro") {
    MeetBiteView(onContinue: {})
        .preferredColorScheme(.light)
}

#Preview("Dark Mode - iPhone SE") {
    MeetBiteView(onContinue: {})
        .preferredColorScheme(.dark)
        .previewDevice("iPhone SE (3rd generation)")
}

#Preview("Light Mode - iPhone SE") {
    MeetBiteView(onContinue: {})
        .preferredColorScheme(.light)
        .previewDevice("iPhone SE (3rd generation)")
}

