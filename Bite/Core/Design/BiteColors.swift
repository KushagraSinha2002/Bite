//
//  BiteColors.swift
//  Bite
//
//  Created by Kushagra Sinha on 02/01/26.
//

import SwiftUI

enum BiteColors {
    // MARK: - Background Colors
    static var backgroundPrimary: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(red: 0.1, green: 0.1, blue: 0.12, alpha: 1.0)
            default:
                return UIColor(red: 0.98, green: 0.97, blue: 0.95, alpha: 1.0) // Warm light background
            }
        })
    }
    
    static var backgroundSecondary: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(red: 0.08, green: 0.08, blue: 0.1, alpha: 1.0)
            default:
                return UIColor(red: 0.96, green: 0.95, blue: 0.93, alpha: 1.0) // Slightly darker warm light
            }
        })
    }
    
    static var buttonBackground: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(white: 0.15, alpha: 1.0)
            default:
                return UIColor.white // White background in light mode to match Apple button
            }
        })
    }
    
    // MARK: - Text Colors
    static var textPrimary: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor.white
            default:
                return UIColor(red: 0.15, green: 0.15, blue: 0.2, alpha: 1.0) // Dark text on light
            }
        })
    }
    
    static var textSecondary: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(white: 0.7, alpha: 1.0)
            default:
                return UIColor(white: 0.3, alpha: 1.0) // Medium gray on light
            }
        })
    }
    
    static var textTertiary: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(white: 0.6, alpha: 1.0)
            default:
                return UIColor(white: 0.4, alpha: 1.0)
            }
        })
    }
    
    static var textQuaternary: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(white: 0.4, alpha: 1.0)
            default:
                return UIColor(white: 0.5, alpha: 1.0)
            }
        })
    }
    
    // MARK: - Accent Colors
    static var accentPeach: Color {
        Color(red: 1.0, green: 0.65, blue: 0.4) // Same warm peach in both modes
    }
    
    static var accentPeachSubtitle: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(red: 1.0, green: 0.65, blue: 0.4, alpha: 1.0) // Warm peach in dark mode
            default:
                return UIColor(red: 0.9, green: 0.55, blue: 0.35, alpha: 1.0) // Darker orange (not brown) in light mode
            }
        })
    }
    
    // MARK: - Border Colors
    static var borderSubtle: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(white: 0.25, alpha: 1.0)
            default:
                return UIColor(white: 0.85, alpha: 1.0) // Subtle border for white buttons in light mode
            }
        })
    }
    
    // MARK: - Glow Color (for radial glow effect)
    static var glowColor: Color {
        accentPeach // Same as accent
    }
    
    // MARK: - Glow Colors (adaptive opacity for light/dark mode)
    static var glowColorStart: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(red: 1.0, green: 0.65, blue: 0.4, alpha: 0.15) // Warm peach, subtle in dark
            default:
                return UIColor(red: 0.85, green: 0.5, blue: 0.25, alpha: 0.25) // Darker warm tone, more visible in light
            }
        })
    }
    
    static var glowColorEnd: Color {
        Color(uiColor: UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(red: 1.0, green: 0.65, blue: 0.4, alpha: 0.0)
            default:
                return UIColor(red: 0.85, green: 0.5, blue: 0.25, alpha: 0.0)
            }
        })
    }
}

