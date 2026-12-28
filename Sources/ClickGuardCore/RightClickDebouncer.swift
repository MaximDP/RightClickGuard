import Foundation

public enum RightClickPhase: Sendable {
    case buttonDown
    case buttonUp
}

public enum ClickDecision: Equatable, Sendable {
    case allow
    case suppress
}

/// Decides which right-button events should be allowed through.
///
/// A complete first click (down then up) is preserved. Any additional click
/// beginning inside the cooldown is discarded, including its matching release.
public struct RightClickDebouncer: Sendable {
    public var cooldown: TimeInterval

    private var acceptedPressIsDown = false
    private var nextAllowedPressTime = -Double.infinity

    public init(cooldown: TimeInterval = 1.0) {
        self.cooldown = max(0, cooldown)
    }

    public mutating func decide(
        phase: RightClickPhase,
        at timestamp: TimeInterval
    ) -> ClickDecision {
        switch phase {
        case .buttonDown:
            if acceptedPressIsDown {
                return .suppress
            }

            guard timestamp >= nextAllowedPressTime else {
                return .suppress
            }

            acceptedPressIsDown = true
            nextAllowedPressTime = timestamp + max(0, cooldown)
            return .allow

        case .buttonUp:
            if acceptedPressIsDown {
                acceptedPressIsDown = false
                return .allow
            }

            return timestamp < nextAllowedPressTime ? .suppress : .allow
        }
    }

    public mutating func reset() {
        acceptedPressIsDown = false
        nextAllowedPressTime = -Double.infinity
    }
}
