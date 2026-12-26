import Foundation

/// Converts a stream of scroll distances into whole steps (tab switches, zoom levels).
public struct StepAccumulator: Sendable {
    public let stepSize: Double
    private var remainder = 0.0

    public init(stepSize: Double) { self.stepSize = stepSize }

    public mutating func add(_ delta: Double) -> Int {
        // Changing direction should respond at once instead of unwinding first.
        if delta * remainder < 0 { remainder = 0 }
        remainder += delta
        let steps = (remainder / stepSize).rounded(.towardZero)
        remainder -= steps * stepSize
        return Int(steps)
    }

    public mutating func reset() { remainder = 0 }
}

/// Scales whole-number deltas without losing the fraction on slow scrolling.
public struct IntegerScaler: Sendable {
    private var remainder = 0.0

    public init() {}

    public mutating func scale(_ value: Int64, by factor: Double) -> Int64 {
        guard value != 0 else { return 0 }
        if Double(value) * factor * remainder < 0 { remainder = 0 }
        let exact = Double(value) * factor + remainder
        let whole = exact.rounded(.towardZero)
        remainder = exact - whole
        return Int64(whole)
    }

    public mutating func reset() { remainder = 0 }
}
