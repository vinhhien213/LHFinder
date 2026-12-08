import SwiftUI
import ImageTools

struct CullView: View {
    @EnvironmentObject private var state: AppState
    @StateObject private var model = CullModel()
    @FocusState private var focused: Bool

    var body: some View {
        Page(title: "Lọc ảnh", subtitle: "Duyệt nhanh bằng phím: giữ, loại, chấm sao. Ảnh chỉ vào Thùng rác khi anh bấm Áp dụng.") {
            HStack {
                Button("Chọn ảnh…", systemImage: "photo.on.rectangle") { model.choose() }
                if model.session != nil {
                    Toggle("So sánh 2 ảnh", isOn: $model.compare)
                    Toggle("Lưới", isOn: $model.grid)
                }
                Spacer()
                if let session = model.session {
                    let s = session.summary
                    Text("Giữ \(s.kept) · Loại \(s.rejected) · Chưa xét \(s.undecided)").foregroundStyle(.secondary)
                }
            }
            if let session = model.session {
                if model.grid { grid(session) } else { viewer(session) }
                HStack {
                    Button("Giữ (P)", systemImage: "checkmark") { model.mark(.keep) }
                    Button("Loại (X)", systemImage: "xmark") { model.mark(.reject) }
                    Button("Trước", systemImage: "chevron.left") { model.previous() }
                    Button("Sau", systemImage: "chevron.right") { model.next() }
                    Spacer()
                    Button("Áp dụng: đưa ảnh loại vào Thùng rác", systemImage: "trash") { model.applyRejects() }
                        .buttonStyle(.borderedProminent).disabled(session.rejected.isEmpty)
                }
            }
        }
        .focusable()
        .focused($focused)
        .onKeyPress(characters: CharacterSet(charactersIn: "pxPX012345")) { press in
            switch press.characters.lowercased() {
            case "p": model.mark(.keep)
            case "x": model.mark(.reject)
            default: if let value = Int(press.characters) { model.stars(value) }
            }
            return .handled
        }
        .onKeyPress(.leftArrow) { model.previous(); return .handled }
        .onKeyPress(.rightArrow) { model.next(); return .handled }
        .onAppear { model.attach(state.history); focused = true }
        .onChange(of: model.message) { _, new in if let new { state.status = new } }
    }

    @ViewBuilder
    private func viewer(_ session: CullSession) -> some View {
        HStack(spacing: 12) {
            if let current = session.current { photo(current, session) }
            if model.compare, let partner = session.comparisonPartner { photo(partner, session) }
        }
        .frame(minHeight: 380)
    }

    private func photo(_ url: URL, _ session: CullSession) -> some View {
        VStack {
            if let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxHeight: 380)
            } else {
                ContentUnavailableView("Không mở được ảnh", systemImage: "photo")
            }
            HStack {
                Text(url.lastPathComponent).lineLimit(1)
                Text(String(repeating: "★", count: session.rating(url)) + String(repeating: "☆", count: 5 - session.rating(url)))
                Text(label(session.decision(url))).foregroundStyle(color(session.decision(url)))
            }.font(.callout)
        }
    }

    private func grid(_ session: CullSession) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
            ForEach(Array(session.photos.enumerated()), id: \.element) { index, url in
                Button { model.jump(index) } label: {
                    ZStack(alignment: .topTrailing) {
                        if let image = NSImage(contentsOf: url) {
                            Image(nsImage: image).resizable().scaledToFill().frame(width: 120, height: 90).clipped()
                        }
                        Text(label(session.decision(url))).font(.caption2).padding(2)
                            .background(color(session.decision(url)).opacity(0.8)).foregroundStyle(.white)
                    }
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(index == session.index ? Color.accentColor : .clear, lineWidth: 3))
                }.buttonStyle(.plain)
            }
        }
    }

    private func label(_ decision: CullSession.Decision) -> String {
        switch decision { case .keep: return "Giữ"; case .reject: return "Loại"; case .undecided: return "" }
    }

    private func color(_ decision: CullSession.Decision) -> Color {
        switch decision { case .keep: return .green; case .reject: return .red; case .undecided: return .secondary }
    }
}
