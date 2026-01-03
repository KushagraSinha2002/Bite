//
//  OnboardingFlowView.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

/// Temporary onboarding flow coordinator (UI-only, no auth logic).
enum OnboardingStep {
    case auth
    case meetBite
}

struct OnboardingFlowView: View {
    @State private var step: OnboardingStep = .auth
    
    var body: some View {
        Group {
            switch step {
            case .auth:
                AuthEntryView(
                    onAppleTap: {
                        step = .meetBite
                    },
                    onGoogleTap: {
                        step = .meetBite
                    },
                    onEmailTap: {
                        step = .meetBite
                    }
                )
            case .meetBite:
                MeetBiteView(
                    onContinue: {
                        print("Next")
                        // TODO: Navigate to next step
                    }
                )
            }
        }
    }
}

#Preview {
    OnboardingFlowView()
}

