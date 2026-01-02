//
//  AuthEntryView.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI
import AuthenticationServices

struct AuthEntryView: View {
    // MARK: - Constants
    private enum Layout {
        static let scrollThreshold: CGFloat = 700
        static let heroIconSize: CGFloat = 120
        static let iconSpacing: CGFloat = 32
        static let titleBottomSpacing: CGFloat = 12
        static let subtitleSpacing: CGFloat = 4
        static let buttonSpacing: CGFloat = 16
        static let buttonHeight: CGFloat = 50
        static let buttonCornerRadius: CGFloat = 25
        static let buttonHorizontalPadding: CGFloat = 20
        static let buttonsBottomSpacing: CGFloat = 24
        static let signInBottomSpacing: CGFloat = 10
        static let horizontalPadding: CGFloat = 24
        static let heroOffset: CGFloat = 20
    }
    
    private enum Typography {
        static let titleSize: CGFloat = 34
        static let bodySize: CGFloat = 17
        static let linkSize: CGFloat = 15
        static let footerSize: CGFloat = 12
        static let buttonSize: CGFloat = 17
        static let iconSize: CGFloat = 18
    }
    
    // MARK: - Body
    var body: some View {
        GeometryReader { geometry in
            let needsScrolling = geometry.size.height < Layout.scrollThreshold
            let bottomSafeArea = geometry.safeAreaInsets.bottom
            let bottomPadding = bottomSafeArea + 10
            let heroTopPadding = heroSectionTopPadding(for: geometry.size.height)
            
            ZStack {
                backgroundView
                glowView
                
                if needsScrolling {
                    scrollableContent(heroTopPadding: heroTopPadding, bottomPadding: bottomPadding)
                } else {
                    fullScreenContent(heroTopPadding: heroTopPadding)
                }
            }
        }
    }
    
    // MARK: - Background Views
    private var backgroundView: some View {
        LinearGradient(
            gradient: Gradient(colors: [BiteColors.backgroundPrimary, BiteColors.backgroundSecondary]),
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
    
    private var glowView: some View {
        Circle()
            .fill(
                RadialGradient(
                    gradient: Gradient(colors: [
                        BiteColors.glowColorStart,
                        BiteColors.glowColorEnd
                    ]),
                    center: .center,
                    startRadius: 50,
                    endRadius: 200
                )
            )
            .frame(width: 400, height: 400)
            .offset(y: -200)
            .blur(radius: 60)
    }
    
    // MARK: - Layout Helpers
    private func heroSectionTopPadding(for screenHeight: CGFloat) -> CGFloat {
        guard screenHeight > 0 else { return 100 }
        let glowCenterY = screenHeight / 2 - 200
        let heroSectionHeight: CGFloat = 238
        let basePadding = max(100, glowCenterY - (heroSectionHeight / 2))
        return basePadding + Layout.heroOffset
    }
    
    private func fullScreenContent(heroTopPadding: CGFloat) -> some View {
        VStack(spacing: 0) {
            topContentSection
                .padding(.top, heroTopPadding)
            
            Spacer()
            bottomCTAGroup
        }
        .padding(.horizontal, Layout.horizontalPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func scrollableContent(heroTopPadding: CGFloat, bottomPadding: CGFloat) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                topContentSection
                    .padding(.top, heroTopPadding)
                
                Color.clear
                    .frame(height: 40)
                
                bottomCTAGroup
                    .padding(.bottom, bottomPadding)
            }
            .padding(.horizontal, Layout.horizontalPadding)
        }
    }
    
    // MARK: - Content Sections
    private var topContentSection: some View {
        VStack(spacing: 0) {
            BiteMascotView()
                .padding(.bottom, Layout.iconSpacing)
            
            Text(L10n.welcomeTitle)
                .font(.system(size: Typography.titleSize, weight: .bold))
                .foregroundColor(BiteColors.textPrimary)
                .padding(.bottom, Layout.titleBottomSpacing)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
            subtitleView
        }
    }
    
    private var subtitleView: some View {
        VStack(spacing: Layout.subtitleSpacing) {
            Text(L10n.subtitleLine1)
                .font(.system(size: Typography.bodySize, weight: .regular))
                .foregroundColor(BiteColors.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            
            HStack(spacing: 0) {
                BiteInvisibleInkText(
                    text: L10n.subtitleBite,
                    font: .system(size: Typography.bodySize, weight: .bold),
                    color: BiteColors.accentPeachSubtitle
                )
                Text(L10n.subtitleLine2)
                    .font(.system(size: Typography.bodySize, weight: .regular))
                    .foregroundColor(BiteColors.textSecondary)
            }
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
        }
    }
    
    private var bottomCTAGroup: some View {
        VStack(spacing: 0) {
            VStack(spacing: Layout.buttonSpacing) {
                appleButton
                AuthButton(icon: "google_icon", text: L10n.signUpGoogle)
                AuthButton(icon: "envelope.fill", text: L10n.signUpEmail)
            }
            .padding(.bottom, Layout.buttonsBottomSpacing)
            
            signInLink
                .padding(.bottom, Layout.signInBottomSpacing)
            
            footerView
        }
    }
    
    private var appleButton: some View {
        SignInWithAppleButton(
            .signUp,
            onRequest: { _ in },
            onCompletion: { _ in }
        )
        .signInWithAppleButtonStyle(.white)
        .frame(height: Layout.buttonHeight)
        .cornerRadius(Layout.buttonCornerRadius)
    }
    
    private var signInLink: some View {
        HStack(spacing: 4) {
            Text(L10n.alreadyHaveAccount)
                .font(.system(size: Typography.linkSize, weight: .regular))
                .foregroundColor(BiteColors.textTertiary)
            Text(L10n.signIn)
                .font(.system(size: Typography.linkSize, weight: .regular))
                .foregroundColor(BiteColors.accentPeach)
        }
    }
    
    private var footerView: some View {
        HStack(spacing: 8) {
            footerText(L10n.termsOfService)
            footerText(L10n.footerSeparator)
            footerText(L10n.privacyPolicy)
        }
    }
    
    private func footerText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: Typography.footerSize, weight: .regular))
            .foregroundColor(BiteColors.textQuaternary)
    }
}

// MARK: - Bite Invisible Ink Text
struct BiteInvisibleInkText: View {
    let text: String
    let font: Font
    let color: Color
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var showDots: Bool = true
    @State private var textOpacity: Double = 0
    @State private var textScale: CGFloat = 0.95
    @State private var textSize: CGSize = .zero
    @State private var dotPositions: [CGPoint] = []
    @State private var dotJitters: [CGSize] = []
    @State private var hapticTask: Task<Void, Never>?
    
    private enum Layout {
        static let dotCount: Int = 12
        static let dotSize: CGFloat = 2.5
        static let jitterAmplitude: CGFloat = 1.2
        static let dotsDuration: Double = 4.5 // Increased by +2 seconds
        static let revealDuration: Double = 0.4
        static let hapticInterval: Double = 0.2 // Fire every 0.2s during dot phase
    }
    
    var body: some View {
        ZStack {
            // Measure text size
            Text(text)
                .font(font)
                .background(
                    GeometryReader { geometry in
                        Color.clear.preference(
                            key: TextSizePreferenceKey.self,
                            value: geometry.size
                        )
                    }
                )
                .opacity(0)
            
            // Dots phase
            if showDots && !dotPositions.isEmpty {
                dotsView
                    .opacity(showDots ? 1 : 0)
            }
            
            // Text (always rendered, opacity/scale controlled)
            Text(text)
                .font(font)
                .foregroundColor(color)
                .opacity(textOpacity)
                .scaleEffect(textScale)
        }
        .onPreferenceChange(TextSizePreferenceKey.self) { size in
            if textSize != size && size.width > 0 {
                textSize = size
                setupDots()
            }
        }
        .onAppear {
            if reduceMotion {
                // Skip animation and show text instantly
                showDots = false
                textOpacity = 1.0
                textScale = 1.0
            } else {
                startAnimation()
            }
        }
        .onDisappear {
            // Cancel haptics if view disappears
            hapticTask?.cancel()
            hapticTask = nil
        }
    }
    
    private var dotsView: some View {
        TimelineView(.periodic(from: .now, by: 0.04)) { timeline in
            ZStack {
                ForEach(0..<Layout.dotCount, id: \.self) { index in
                    if dotPositions.indices.contains(index) && dotJitters.indices.contains(index) {
                        Circle()
                            .fill(color)
                            .frame(width: Layout.dotSize, height: Layout.dotSize)
                            .position(
                                x: dotPositions[index].x + dotJitters[index].width,
                                y: dotPositions[index].y + dotJitters[index].height
                            )
                            .blur(radius: 0.3)
                    }
                }
            }
            .frame(width: textSize.width, height: textSize.height)
            .onChange(of: timeline.date) { _ in
                updateJitters()
            }
        }
    }
    
    private func setupDots() {
        guard textSize.width > 0, dotPositions.isEmpty else { return }
        
        // Distribute dots horizontally across text width
        let spacing = textSize.width / CGFloat(Layout.dotCount + 1)
        let centerY = textSize.height / 2
        
        dotPositions = (0..<Layout.dotCount).map { index in
            let x = spacing * CGFloat(index + 1)
            let y = centerY + CGFloat.random(in: -textSize.height * 0.15...textSize.height * 0.15)
            return CGPoint(x: x, y: y)
        }
        
        // Initialize jitters to zero
        dotJitters = Array(repeating: .zero, count: Layout.dotCount)
    }
    
    private func updateJitters() {
        guard showDots else { return }
        
        dotJitters = dotJitters.map { _ in
            CGSize(
                width: CGFloat.random(in: -Layout.jitterAmplitude...Layout.jitterAmplitude),
                height: CGFloat.random(in: -Layout.jitterAmplitude...Layout.jitterAmplitude)
            )
        }
    }
    
    private func startAnimation() {
        // Start haptic feedback during dot phase
        startHapticFeedback()
        
        Task {
            // Show dots for specified duration
            try? await Task.sleep(nanoseconds: UInt64(Layout.dotsDuration * 1_000_000_000))
            
            // Stop haptics when dots phase ends
            stopHapticFeedback()
            
            // Fade out dots and reveal text simultaneously
            withAnimation(.easeOut(duration: Layout.revealDuration)) {
                showDots = false
                textOpacity = 1.0
                textScale = 1.0
            }
        }
    }
    
    private func startHapticFeedback() {
        // Cancel any existing haptic task
        hapticTask?.cancel()
        
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        
        hapticTask = Task {
            while !Task.isCancelled {
                generator.impactOccurred(intensity: 0.5) // Subtle intensity
                
                // Wait before next haptic (task will be cancelled when dots phase ends)
                try? await Task.sleep(nanoseconds: UInt64(Layout.hapticInterval * 1_000_000_000))
            }
        }
    }
    
    private func stopHapticFeedback() {
        hapticTask?.cancel()
        hapticTask = nil
    }
}

// MARK: - Text Size Preference Key
private struct TextSizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

// MARK: - Bite Mascot View
struct BiteMascotView: View {
    @State private var xOffset: CGFloat = 0
    @State private var yOffset: CGFloat = 0
    
    private enum Layout {
        static let iconSize: CGFloat = 180
        static let squareBoundary: CGFloat = 20 // Square boundary size (movement range)
        static let animationDuration: Double = 2.2 // Slightly faster movement
    }
    
    var body: some View {
        Image("bite_icon")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: Layout.iconSize, height: Layout.iconSize)
            .offset(x: xOffset, y: yOffset)
            .onAppear {
                startRandomMovement()
            }
    }
    
    private func startRandomMovement() {
        Task {
            while true {
                // Generate random position within square boundary
                let randomX = CGFloat.random(in: -Layout.squareBoundary...Layout.squareBoundary)
                let randomY = CGFloat.random(in: -Layout.squareBoundary...Layout.squareBoundary)
                
                // Animate to random position
                withAnimation(.easeInOut(duration: Layout.animationDuration)) {
                    xOffset = randomX
                    yOffset = randomY
                }
                
                // Wait for animation to complete
                try? await Task.sleep(nanoseconds: UInt64(Layout.animationDuration * 1_000_000_000))
            }
        }
    }
}

// MARK: - Auth Button
struct AuthButton: View {
    let icon: String
    let text: String
    
    private enum Layout {
        static let height: CGFloat = 50
        static let cornerRadius: CGFloat = 25
        static let horizontalPadding: CGFloat = 20
        static let spacing: CGFloat = 8
        static let iconSize: CGFloat = 18
        static let textSize: CGFloat = 17
    }
    
    var body: some View {
        Button(action: {}) {
            HStack(spacing: Layout.spacing) {
                Spacer()
                iconView
                Text(text)
                    .font(.system(size: Layout.textSize, weight: .medium))
                    .foregroundColor(BiteColors.textPrimary)
                Spacer()
            }
            .padding(.horizontal, Layout.horizontalPadding)
            .frame(height: Layout.height)
            .background(buttonBackground)
        }
    }
    
    private var iconView: some View {
        Group {
            if icon == "google_icon" {
                Image("g-logo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: Layout.iconSize, height: Layout.iconSize)
            } else if !icon.isEmpty {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(BiteColors.textPrimary)
                    .frame(width: Layout.iconSize, height: Layout.iconSize)
            }
        }
    }
    
    private var buttonBackground: some View {
        RoundedRectangle(cornerRadius: Layout.cornerRadius)
            .fill(BiteColors.buttonBackground)
            .overlay(
                RoundedRectangle(cornerRadius: Layout.cornerRadius)
                    .stroke(BiteColors.borderSubtle, lineWidth: 0.5)
            )
    }
}

#Preview("Dark Mode") {
    AuthEntryView()
        .preferredColorScheme(.dark)
}

#Preview("Light Mode") {
    AuthEntryView()
        .preferredColorScheme(.light)
}
