import Foundation

public extension Array {
    /// A copy with the element at `index` moved by `offset` places (negative = up).
    /// The target is clamped to the ends; a bad `index` returns the array unchanged.
    func moved(at index: Int, by offset: Int) -> [Element] {
        guard indices.contains(index) else { return self }
        let target = Swift.max(0, Swift.min(count - 1, index + offset))
        guard target != index else { return self }
        var copy = self
        copy.insert(copy.remove(at: index), at: target)
        return copy
    }

    /// A copy without the element at `index`; a bad `index` returns the array unchanged.
    func removing(at index: Int) -> [Element] {
        guard indices.contains(index) else { return self }
        var copy = self
        copy.remove(at: index)
        return copy
    }
}
