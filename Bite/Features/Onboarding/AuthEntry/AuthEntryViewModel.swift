//
//  AuthEntryViewModel.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import Foundation
import Combine

/// ViewModel for the Auth Entry screen.
/// Manages business logic and user intents for authentication entry.
final class AuthEntryViewModel: ObservableObject {
    // MARK: - Published Properties
    
    // Add any screen-specific state here if needed in the future
    // For now, this ViewModel primarily handles user intents
    
    // MARK: - Dependencies
    
    private let onAppleSignIn: () -> Void
    private let onGoogleSignIn: () -> Void
    private let onEmailSignIn: () -> Void
    
    // MARK: - Initialization
    
    init(
        onAppleSignIn: @escaping () -> Void,
        onGoogleSignIn: @escaping () -> Void,
        onEmailSignIn: @escaping () -> Void
    ) {
        self.onAppleSignIn = onAppleSignIn
        self.onGoogleSignIn = onGoogleSignIn
        self.onEmailSignIn = onEmailSignIn
    }
    
    // MARK: - User Intents
    
    /// Called when user taps Apple Sign In button.
    func didTapApple() {
        onAppleSignIn()
    }
    
    /// Called when user taps Google Sign In button.
    func didTapGoogle() {
        onGoogleSignIn()
    }
    
    /// Called when user taps Email Sign In button.
    func didTapEmail() {
        onEmailSignIn()
    }
}
