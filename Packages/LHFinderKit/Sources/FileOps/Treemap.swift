import Foundation
import CoreGraphics

/// One rectangle of a treemap. `index` points into the input sizes.
public struct TreemapCell: Equatable {
    public let index: Int
    public let rect: CGRect
}

/// Squarified treemap layout (Bruls, Huizing, van Wijk): areas are proportional to sizes and
/// cells stay close to square. Pure geometry; zero or negative sizes get no cell.
public enum Treemap {
    public static func layout(sizes: [Int64], in bounds: CGRect) -> [TreemapCell] {
        let items = sizes.enumerated().filter { $0.element > 0 }.sorted { $0.element > $1.element }
        let total = items.reduce(0.0) { $0 + Double($1.element) }
        guard total > 0, bounds.width > 0, bounds.height > 0 else { return [] }
        let scale = Double(bounds.width * bounds.height) / total
        var rest = items.map { (index: $0.offset, area: Double($0.element) * scale) }[...]
        var free = bounds
        var cells: [TreemapCell] = []
        while !rest.isEmpty {
            let side = Double(min(free.width, free.height))
            var count = 1
            while count < rest.count,
                  worst(rest.prefix(count + 1).map(\.area), side) <= worst(rest.prefix(count).map(\.area), side) { count += 1 }
            let row = Array(rest.prefix(count))
            rest = rest.dropFirst(count)
            let rowArea = row.reduce(0) { $0 + $1.area }
            let thickness = CGFloat(rowArea / side)
            let horizontal = free.width >= free.height   // the row is a column on the left when the area is wide
            var offset: CGFloat = 0
            for item in row {
                let length = CGFloat(item.area / rowArea * side)
                let rect = horizontal
                    ? CGRect(x: free.minX, y: free.minY + offset, width: thickness, height: length)
                    : CGRect(x: free.minX + offset, y: free.minY, width: length, height: thickness)
                cells.append(TreemapCell(index: item.index, rect: rect))
                offset += length
            }
            free = horizontal
                ? CGRect(x: free.minX + thickness, y: free.minY, width: max(0, free.width - thickness), height: free.height)
                : CGRect(x: free.minX, y: free.minY + thickness, width: free.width, height: max(0, free.height - thickness))
        }
        return cells
    }

    private static func worst(_ areas: [Double], _ side: Double) -> Double {
        let sum = areas.reduce(0, +)
        guard let low = areas.min(), let high = areas.max(), low > 0, sum > 0 else { return .infinity }
        return max(side * side * high / (sum * sum), sum * sum / (side * side * low))
    }
}
