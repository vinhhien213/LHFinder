import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var state: AppState
    @AppStorage("lhfinder.welcomeSeen") private var welcomeSeen = false
    @State private var showWelcome = false

    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: Binding<AppSection?>(get: { state.section }, set: { if let value = $0 { state.section = value } })) { section in
                Label(LocalizedStringKey(section.rawValue), systemImage: section.icon)
                    .tag(section)
            }
            .navigationTitle("LHFinder")
            .frame(minWidth: 210)
        } detail: {
            VStack(spacing: 0) {
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                    Text(state.status)
                        .font(.callout)
                        .textSelection(.enabled)
                    Spacer()
                }
                .padding(10)
                .background(Color.secondary.opacity(0.12))
            }
        }
        .sheet(item: $state.transferDraft) { _ in TransferSheet() }
        .sheet(isPresented: Binding(get: { state.actionsFiles != nil }, set: { if !$0 { state.actionsFiles = nil } })) {
            ActionsSheet(files: state.actionsFiles ?? []).environmentObject(state)
        }
        .sheet(isPresented: $showWelcome) { WelcomeView().environmentObject(state) }
        .onAppear { if !welcomeSeen { welcomeSeen = true; showWelcome = true } }
        .toolbar { ToolbarItem { Button("Giới thiệu", systemImage: "questionmark.circle") { showWelcome = true } } }
    }

    @ViewBuilder
    private var detail: some View {
        switch state.section {
        case .dashboard: DashboardView()
        case .tray: TrayView()
        case .rename: RenameView()
        case .transfer: TransferView()
        case .history: HistoryView()
        case .cleanup: CleanupView()
        case .pdf: PDFToolsView()
        case .productivity: ProductivityView()
        case .cull: CullView()
        case .quickFind: IndexSearchView()
        case .media: MediaView()
        case .search: SearchView()
        case .system: SystemView()
        case .permissions: PermissionsView()
        case .preview: PreviewView()
        case .capture: CaptureView()
        case .connections: ConnectionsView()
        }
    }
}
