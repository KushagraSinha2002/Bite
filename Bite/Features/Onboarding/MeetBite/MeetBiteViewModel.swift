//
//  MeetBiteViewModel.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import Foundation
import Combine

/// ViewModel for the Meet Bite screen.
/// Manages business logic and user intents for the Meet Bite onboarding step.
final class MeetBiteViewModel: ObservableObject {
    // MARK: - Published Properties
    
    // Add any screen-specific state here if needed in the future
    // For now, this ViewModel primarily handles user intents
    
    // MARK: - Dependencies
    
    private let onContinue: () -> Void
    
    // MARK: - Initialization
    
    init(onContinue: @escaping () -> Void) {
        self.onContinue = onContinue
    }
    
    // MARK: - User Intents
    
    /// Called when user taps Continue button.
    func didTapContinue() {
        onContinue()
    }
}
