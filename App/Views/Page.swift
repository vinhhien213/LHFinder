import SwiftUI

struct Page<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(LocalizedStringKey(title)).font(.largeTitle.bold())
                    Text(LocalizedStringKey(subtitle)).foregroundStyle(.secondary)
                }
                content
            }
            .padding(24)
            .frame(maxWidth: 860, alignment: .leading)
        }
    }
}
