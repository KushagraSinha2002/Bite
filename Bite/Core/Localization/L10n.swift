//
//  L10n.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

enum L10n {
    // MARK: - Auth Entry
    static let welcomeTitle = String(localized: "auth.welcome.title", defaultValue: "Welcome to Bite")
    static let subtitleLine1 = String(localized: "auth.subtitle.line1", defaultValue: "Track food without guilt.")
    static let subtitleBite = String(localized: "auth.subtitle.bite", defaultValue: "Bite")
    static let subtitleLine2 = String(localized: "auth.subtitle.line2", defaultValue: " makes it effortless.")
    
    // MARK: - Buttons
    static let signUpGoogle = String(localized: "auth.button.signup.google", defaultValue: "Sign up with Google")
    static let signUpEmail = String(localized: "auth.button.signup.email", defaultValue: "Sign up with Email")
    
    // MARK: - Sign In Link
    static let alreadyHaveAccount = String(localized: "auth.link.alreadyHaveAccount", defaultValue: "Already have an account?")
    static let signIn = String(localized: "auth.link.signIn", defaultValue: "Sign in")
    
    // MARK: - Footer
    static let termsOfService = String(localized: "auth.footer.termsOfService", defaultValue: "Terms of Service")
    static let privacyPolicy = String(localized: "auth.footer.privacyPolicy", defaultValue: "Privacy Policy")
    static let footerSeparator = String(localized: "auth.footer.separator", defaultValue: "•")
    
    // MARK: - Meet Bite
    static let meetBiteTitle = String(localized: "onboarding.meetBite.title", defaultValue: "Meet Bite")
    static let meetBiteSubtitle = String(localized: "onboarding.meetBite.subtitle", defaultValue: "Your calm, judgment-free food buddy.")
    static let meetBiteBody = String(localized: "onboarding.meetBite.body", defaultValue: "I'm here to help you notice your food habits — without guilt, rules, or pressure.")
    static let meetBiteContinue = String(localized: "onboarding.meetBite.continue", defaultValue: "Continue")
}
