import SwiftUI
#if os(iOS)
import UIKit
#endif

// The Halo look (ios/design-refs/Halo-*): pure black, grey rounded cards, white as the one accent,
// a monospaced display face for titles, and colour only for sounds. Dark is the design; the light
// version swaps black and white. The iPhone app follows Settings > Appearance; the Watch is
// always dark. Shared by the iPhone app and the Watch app.
enum Theme {
    static let background = adaptive(light: (1, 1, 1), dark: (0, 0, 0))
    /// Cards, rows, the menu bar.
    static let surface = adaptive(light: (0.925, 0.925, 0.933), dark: (0.176, 0.176, 0.184))
    /// Buttons and tiles that sit on a card.
    static let surfaceRaised = adaptive(light: (0.85, 0.85, 0.865), dark: (0.255, 0.255, 0.267))
    static let line = adaptive(light: (0, 0, 0), dark: (1, 1, 1), lightAlpha: 0.10, darkAlpha: 0.12)
    static let text = adaptive(light: (0, 0, 0), dark: (1, 1, 1))
    static let secondaryText = adaptive(light: (0.40, 0.40, 0.43), dark: (0.68, 0.68, 0.70))
    /// Selected things: the white circle, filled buttons, slider fill.
    static let accent = adaptive(light: (0, 0, 0), dark: (1, 1, 1))
    static let accentDim = surfaceRaised
    /// Text and icons drawn on top of `accent`.
    static let onAccent = adaptive(light: (1, 1, 1), dark: (0, 0, 0))

    /// Connected / online dot, the pin battery bar.
    static let online = adaptive(light: (0.10, 0.66, 0.30), dark: (0.30, 0.85, 0.45))
    /// The forward cone and rings on the Live radar.
    static let radar = adaptive(light: (0.00, 0.55, 0.80), dark: (0.15, 0.80, 1.00))

    // Sound colours (the Live screen: red car, yellow bell, green paw, purple message).
    static let urgent = adaptive(light: (0.90, 0.16, 0.31), dark: (1.00, 0.27, 0.40))
    static let traffic = adaptive(light: (0.85, 0.62, 0.00), dark: (1.00, 0.80, 0.10))
    static let speech = adaptive(light: (0.45, 0.30, 0.90), dark: (0.62, 0.47, 1.00))
    static let ambient = adaptive(light: (0.05, 0.62, 0.38), dark: (0.10, 0.88, 0.52))

    /// The monospaced face the design uses for titles ("Live View", "Hearing Profile"). The design's
    /// own font is a custom pixel mono; this is the closest the system has until it is bundled.
    static func display(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    private typealias RGB = (Double, Double, Double)

    private static func adaptive(light: RGB, dark: RGB, lightAlpha: Double = 1, darkAlpha: Double = 1) -> Color {
        #if os(iOS)
        Color(UIColor { traits in
            let (c, a) = traits.userInterfaceStyle == .dark ? (dark, darkAlpha) : (light, lightAlpha)
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: a)
        })
        #else
        Color(red: dark.0, green: dark.1, blue: dark.2).opacity(darkAlpha)
        #endif
    }
}
