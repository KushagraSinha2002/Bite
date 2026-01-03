//
//  OnboardingFlowView.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

/// Root view for the onboarding flow.
/// Coordinates navigation between onboarding screens using MVVM pattern.
struct OnboardingFlowView: View {
    @StateObject private var viewModel = OnboardingFlowViewModel()
    
    var body: some View {
        ZStack {
            // Shared background (constant, prevents re-render)
            OnboardingBackgroundView()
            
            // Foreground content (changes per step)
            Group {
                switch viewModel.currentStep {
                case .auth:
                    AuthEntryView(
                        onAppleTap: {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                viewModel.didTapApple()
                            }
                        },
                        onGoogleTap: {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                viewModel.didTapGoogle()
                            }
                        },
                        onEmailTap: {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                viewModel.didTapEmail()
                            }
                        }
                    )
                    .transition(.opacity)
                case .meetBite:
                    MeetBiteView(
                        onContinue: {
                            viewModel.didTapContinue()
                        }
                    )
                    .transition(.opacity)
                }
            }
        }
    }
}

#Preview {
    OnboardingFlowView()
        .preferredColorScheme(.dark)
}

#Preview {
    OnboardingFlowView()
        .preferredColorScheme(.light)
}
