import Foundation

/// Going through a batch of photos fast: keep, reject, stars, next and previous, compare two.
/// Nothing touches the files until `applyRejects`, which moves rejected photos to the Trash.
public struct CullSession: Codable, Equatable {
    public enum Decision: String, Codable, Equatable { case undecided, keep, reject }

    public private(set) var photos: [URL]
    public private(set) var decisions: [URL: Decision] = [:]
    public private(set) var stars: [URL: Int] = [:]
    public private(set) var index = 0

    public init(photos: [URL]) {
        var seen = Set<URL>()
        self.photos = photos.filter { seen.insert($0).inserted }
    }

    public var current: URL? { photos.indices.contains(index) ? photos[index] : nil }
    public func decision(_ url: URL) -> Decision { decisions[url] ?? .undecided }
    public func rating(_ url: URL) -> Int { stars[url] ?? 0 }

    /// The photo after the current one, for a side-by-side comparison; nil on the last photo.
    public var comparisonPartner: URL? { photos.indices.contains(index + 1) ? photos[index + 1] : nil }

    public mutating func next() { index = min(index + 1, max(photos.count - 1, 0)) }
    public mutating func previous() { index = max(index - 1, 0) }
    public mutating func jump(to position: Int) { if photos.indices.contains(position) { index = position } }

    /// Marks the current photo and moves on. Does nothing when there is no photo.
    public mutating func mark(_ decision: Decision, advance: Bool = true) {
        guard let url = current else { return }
        decisions[url] = decision
        if advance { next() }
    }

    /// `0...5`; values outside are clamped.
    public mutating func setStars(_ value: Int) {
        guard let url = current else { return }
        stars[url] = min(max(value, 0), 5)
    }

    public var summary: (kept: Int, rejected: Int, undecided: Int) {
        let kept = photos.filter { decision($0) == .keep }.count
        let rejected = photos.filter { decision($0) == .reject }.count
        return (kept, rejected, photos.count - kept - rejected)
    }

    public var rejected: [URL] { photos.filter { decision($0) == .reject } }

    /// Moves the rejected photos out through `trash` (the caller supplies the real Trash) and drops them from the session.
    /// Stops at the first failure and leaves every photo not yet trashed in the session.
    /// - Returns: pairs of (original, where it went).
    public mutating func applyRejects(using trash: (URL) throws -> URL) throws -> [(URL, URL)] {
        var moved: [(URL, URL)] = []
        for url in rejected {
            do { moved.append((url, try trash(url))) } catch {
                forget(moved.map(\.0))
                throw error
            }
        }
        forget(moved.map(\.0))
        return moved
    }

    private mutating func forget(_ urls: [URL]) {
        let gone = Set(urls)
        photos.removeAll { gone.contains($0) }
        urls.forEach { decisions[$0] = nil; stars[$0] = nil }
        index = min(index, max(photos.count - 1, 0))
    }
}
