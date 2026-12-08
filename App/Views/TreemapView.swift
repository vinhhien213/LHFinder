import SwiftUI
import FileOps

/// Treemap of the biggest items in a scanned folder. Click a cell to reveal it in Finder.
struct TreemapView: View {
    let nodes: [StorageNode]

    var body: some View {
        GeometryReader { geometry in
            let cells = Treemap.layout(sizes: nodes.map(\.size), in: CGRect(origin: .zero, size: geometry.size))
            ZStack(alignment: .topLeading) {
                ForEach(cells, id: \.index) { cell in
                    let node = nodes[cell.index]
                    Button { Tools.reveal(node.url) } label: {
                        ZStack(alignment: .topLeading) {
                            Rectangle().fill(color(cell.index, folder: node.isDirectory))
                            if cell.rect.width > 70 && cell.rect.height > 34 {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(node.name).lineLimit(1)
                                    Text(ByteCountFormatter.string(fromByteCount: node.size, countStyle: .file)).font(.caption2)
                                }
                                .font(.caption).foregroundStyle(.white).padding(4)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .frame(width: max(0, cell.rect.width - 1), height: max(0, cell.rect.height - 1))
                    .offset(x: cell.rect.minX, y: cell.rect.minY)
                    .help("\(node.name): \(ByteCountFormatter.string(fromByteCount: node.size, countStyle: .file))")
                }
            }
        }
        .frame(height: 320)
    }

    private func color(_ index: Int, folder: Bool) -> Color {
        Color(hue: Double(index % 12) / 12, saturation: folder ? 0.55 : 0.3, brightness: 0.6)
    }
}
