import Foundation

/// A smooth but irregular value in 0...1, like the rhythm of speech. It does not follow any real sound.
public enum PulseCurve {
    public static func level(at t: Double) -> Double {
        let sum = 0.4 * sin(t * 2.3) + 0.3 * sin(t * 3.7 + 1.3) + 0.2 * sin(t * 5.9 + 0.4) + 0.3 * sin(t * 0.9 + 2.1)
        // The weights add up to 1.2, so the sum stays within -1.2...1.2.
        return min(1, max(0, sum / 2.4 + 0.5))
    }
}
