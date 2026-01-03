//
//  BiteIdleAnimation.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

// MARK: - Bite Idle Animation Modifier
struct BiteIdleAnimation: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var yOffset: CGFloat = 0
    
    private enum Layout {
        static let floatAmplitude: CGFloat = 10 // Total movement: 10 points (5 up, 5 down)
        static let floatDuration: Double = 2.2 // Seconds per half cycle
    }
    
    func body(content: Content) -> some View {
        content
            .offset(y: yOffset)
            .onAppear {
                if !reduceMotion {
                    startFloatAnimation()
                }
            }
    }
    
    private func startFloatAnimation() {
        // Start at bottom position, animate to top
        yOffset = Layout.floatAmplitude / 2
        
        // Animate with repeatForever
        withAnimation(
            .easeInOut(duration: Layout.floatDuration)
            .repeatForever(autoreverses: true)
        ) {
            yOffset = -Layout.floatAmplitude / 2
        }
    }
}

// MARK: - View Extension
extension View {
    /// Applies a premium idle animation to the view (slow Y-axis float).
    /// Respects `accessibilityReduceMotion` - animation is disabled when Reduce Motion is enabled.
    func biteIdleAnimation() -> some View {
        modifier(BiteIdleAnimation())
    }
}


