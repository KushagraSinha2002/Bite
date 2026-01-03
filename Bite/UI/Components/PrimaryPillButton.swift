//
//  PrimaryPillButton.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

/// Primary pill-style button matching the onboarding design system.
/// Matches the Apple Sign In button style from Screen 1.
struct PrimaryPillButton: View {
    let title: String
    let action: () -> Void
    
    private enum Layout {
        static let height: CGFloat = 54 // Slightly taller for primary action (52-56pt range)
        static let cornerRadius: CGFloat = 27 // Half of height for perfect pill
        static let horizontalPadding: CGFloat = 20
        static let textSize: CGFloat = 17
        static let textWeight: Font.Weight = .semibold
    }
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: Layout.textSize, weight: Layout.textWeight))
                .foregroundColor(Color(red: 0.15, green: 0.15, blue: 0.2)) // Dark text on white background (matches Apple button .white style)
                .frame(maxWidth: .infinity)
                .frame(height: Layout.height)
                .background(buttonBackground)
        }
    }
    
    private var buttonBackground: some View {
        RoundedRectangle(cornerRadius: Layout.cornerRadius)
            .fill(Color.white) // Match Apple Sign In button style (.white style)
    }
}

#Preview("Dark Mode") {
    PrimaryPillButton(title: "Continue", action: {})
        .padding()
        .background(BiteColors.backgroundPrimary)
        .preferredColorScheme(.dark)
}

#Preview("Light Mode") {
    PrimaryPillButton(title: "Continue", action: {})
        .padding()
        .background(BiteColors.backgroundPrimary)
        .preferredColorScheme(.light)
}

