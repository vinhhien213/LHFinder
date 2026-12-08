import SwiftUI
import AppKit
import CaptureKit

struct CaptureView: View {
    @EnvironmentObject private var state: AppState
    var body: some View { CaptureContent(model: state.capture) }
}

private struct CaptureContent: View {
    @ObservedObject var model: CaptureModel
    @EnvironmentObject private var state: AppState
    @State private var annotating: URL?

    var body: some View {
        Page(title: "Chụp màn hình",
             subtitle: "Cần quyền Ghi màn hình (mục Quyền truy cập). Ảnh chụp và chữ nhận dạng đều xử lý trên máy.") {
            GroupBox("Chụp ảnh") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Button("Chụp toàn màn hình", systemImage: "camera.viewfinder") { model.captureScreen() }
                        Button("Chép chữ trên màn hình (OCR)", systemImage: "text.viewfinder") { model.copyTextFromScreen() }
                    }
                    HStack {
                        Picker("Cửa sổ", selection: $model.selectedWindow) {
                            Text("Chọn cửa sổ…").tag(UInt32?.none)
                            ForEach(model.windows, id: \.id) { Text("\($0.app): \($0.title)").tag(UInt32?.some($0.id)) }
                        }.frame(maxWidth: 380)
                        Button("Tải danh sách", systemImage: "arrow.clockwise") { model.refreshWindows() }
                        Button("Chụp cửa sổ", systemImage: "macwindow") { model.captureSelectedWindow() }
                            .disabled(model.selectedWindow == nil)
                    }
                    if model.busy { ProgressView() }
                    Text(model.message).foregroundStyle(.secondary)
                    HStack {
                        if let url = model.lastShot {
                            Button("Hiện trong Finder", systemImage: "folder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        }
                        Button("Chú thích ảnh…", systemImage: "pencil.tip.crop.circle") {
                            annotating = model.lastShot.flatMap { $0.pathExtension == "png" ? $0 : nil }
                                ?? FilePicker.files(types: [.image], message: "Chọn ảnh cần chú thích").first
                        }
                    }
                }
                .padding(8)
            }
            GroupBox("Chụp cuộn (thủ công): thêm từng khung rồi ghép") {
                HStack {
                    Button("Thêm khung", systemImage: "plus.rectangle.on.rectangle") { model.addScrollFrame() }
                    Text("\(model.scrollFrames.count) khung").foregroundStyle(.secondary)
                    Button("Ghép và lưu", systemImage: "rectangle.stack") { model.stitchScroll() }.disabled(model.scrollFrames.count < 2)
                    Button("Bỏ hết") { model.resetScroll() }.disabled(model.scrollFrames.isEmpty)
                }.padding(8)
            }
            GroupBox("Quay màn hình (micro và webcam lưu thành file riêng cạnh video)") {
                HStack {
                    Toggle("Thu âm thanh hệ thống", isOn: $model.recordSystemAudio).disabled(model.isRecording)
                    Toggle("Micro", isOn: $model.recordMicrophone).disabled(model.isRecording)
                    Toggle("Webcam", isOn: $model.recordWebcam).disabled(model.isRecording)
                    Button("Bắt đầu quay…", systemImage: "record.circle") { model.startRecording() }.disabled(model.isRecording)
                    Button("Dừng quay", systemImage: "stop.circle") { model.stopRecording() }.disabled(!model.isRecording)
                }.padding(8)
            }
            Color.clear.frame(height: 0)
                .sheet(isPresented: Binding(get: { annotating != nil }, set: { if !$0 { annotating = nil } })) {
                    if let url = annotating { AnnotateView(source: url).environmentObject(state) }
                }
            if !model.recognizedText.isEmpty {
                GroupBox("Chữ nhận dạng được") {
                    Text(model.recognizedText).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(8)
                }
            }
        }
    }
}
