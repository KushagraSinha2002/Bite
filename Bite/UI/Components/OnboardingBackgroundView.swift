//
//  OnboardingBackgroundView.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

/// Reusable background view for onboarding screens.
/// Provides the gradient background and warm radial glow effect.
struct OnboardingBackgroundView: View {
    var body: some View {
        ZStack {
            gradientBackground
            glowEffect
        }
    }
    
    private var gradientBackground: some View {
        LinearGradient(
            gradient: Gradient(colors: [BiteColors.backgroundPrimary, BiteColors.backgroundSecondary]),
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
    
    private var glowEffect: some View {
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
}

#Preview {
    OnboardingBackgroundView()
        .frame(width: 400, height: 800)
        .preferredColorScheme(.dark)
}

#Preview {
    OnboardingBackgroundView()
        .frame(width: 400, height: 800)
        .preferredColorScheme(.light)
}

