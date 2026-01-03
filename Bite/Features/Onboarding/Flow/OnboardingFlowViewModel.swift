//
//  OnboardingFlowViewModel.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import Foundation
import Combine

/// ViewModel for the onboarding flow coordinator.
/// Manages navigation state and user actions.
final class OnboardingFlowViewModel: ObservableObject {
    @Published var currentStep: OnboardingStep = .auth
    
    // MARK: - User Actions
    
    /// Called when user taps Apple Sign In button.
    func didTapApple() {
        navigateToMeetBite()
    }
    
    /// Called when user taps Google Sign In button.
    func didTapGoogle() {
        navigateToMeetBite()
    }
    
    /// Called when user taps Email Sign In button.
    func didTapEmail() {
        navigateToMeetBite()
    }
    
    /// Called when user taps Continue on Meet Bite screen.
    func didTapContinue() {
        print("Next")
        // TODO: Navigate to next step
    }
    
    // MARK: - Private Helpers
    
    private func navigateToMeetBite() {
        currentStep = .meetBite
    }
}

