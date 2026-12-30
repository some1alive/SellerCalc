import SwiftUI
import PhotosUI
import VisionKit
import PDFKit
import UniformTypeIdentifiers

enum ReceiptSource {
    case camera, photos, files
}

extension View {
    /// Presents the camera, photo library or Files when `source` is set, then hands back what was chosen.
    func receiptPicker(source: Binding<ReceiptSource?>, allowsMultiple: Bool,
                       onReceipts: @escaping ([ReceiptFile]) -> Void) -> some View {
        modifier(ReceiptPicker(source: source, allowsMultiple: allowsMultiple, onReceipts: onReceipts))
    }
}

/// The three ways to add a receipt, for use inside a Menu or a Section.
struct ReceiptSourceButtons: View {
    @Binding var source: ReceiptSource?

    var body: some View {
        if VNDocumentCameraViewController.isSupported {
            Button { source = .camera } label: { Label("Scan with Camera", systemImage: "doc.viewfinder") }
        }
        Button { source = .photos } label: { Label("Choose from Photos", systemImage: "photo.on.rectangle") }
        Button { source = .files } label: { Label("Import from Files", systemImage: "folder") }
    }
}

private struct ReceiptPicker: ViewModifier {
    @Binding var source: ReceiptSource?
    let allowsMultiple: Bool
    let onReceipts: ([ReceiptFile]) -> Void

    @State private var photos: [PhotosPickerItem] = []
    @State private var scanned: [ReceiptFile] = []

    private func isPresented(_ kind: ReceiptSource) -> Binding<Bool> {
        Binding(get: { source == kind },
                set: { if !$0 && source == kind { source = nil } })
    }

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: isPresented(.photos), selection: $photos,
                          maxSelectionCount: allowsMultiple ? 30 : 1, matching: .images)
            .onChange(of: photos) { _, picked in
                guard !picked.isEmpty else { return }
                photos = []
                Task {
                    var files: [ReceiptFile] = []
                    for item in picked {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            files.append(ReceiptFile(data: data, isPDF: false).stored)
                        }
                    }
                    onReceipts(files)
                }
            }
            .fileImporter(isPresented: isPresented(.files), allowedContentTypes: [.pdf, .image],
                          allowsMultipleSelection: allowsMultiple) { result in
                guard let urls = try? result.get() else { return }
                onReceipts(urls.compactMap(Self.load))
            }
            .fullScreenCover(isPresented: isPresented(.camera), onDismiss: {
                // Wait until the camera has closed so the next screen can open.
                let files = scanned
                scanned = []
                if !files.isEmpty { onReceipts(files) }
            }) {
                DocumentCamera(limit: allowsMultiple ? nil : 1) { scanned = $0 }
                    .ignoresSafeArea()
            }
    }

    private static func load(_ url: URL) -> ReceiptFile? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let isPDF = UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) ?? false
        return ReceiptFile(data: data, isPDF: isPDF).stored
    }
}

/// Apple's document scanner: finds the edges of the receipt and flattens it. Each page is one receipt.
private struct DocumentCamera: UIViewControllerRepresentable {
    let limit: Int?
    let onScan: ([ReceiptFile]) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentCamera
        init(_ parent: DocumentCamera) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            let count = min(scan.pageCount, parent.limit ?? scan.pageCount)
            parent.onScan((0..<count).compactMap { index in
                scan.imageOfPage(at: index).jpegData(compressionQuality: 0.85)
                    .map { ReceiptFile(data: $0, isPDF: false).stored }
            })
            parent.dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: Error) {
            parent.dismiss()
        }
    }
}

/// Zoomable view of a saved receipt.
struct ReceiptViewer: View {
    let receipt: ReceiptFile
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ReceiptPDFView(receipt: receipt)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Receipt")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

private struct ReceiptPDFView: UIViewRepresentable {
    let receipt: ReceiptFile

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        if receipt.isPDF {
            view.document = PDFDocument(data: receipt.data)
        } else if let image = UIImage(data: receipt.data), let page = PDFPage(image: image) {
            let document = PDFDocument()
            document.insert(page, at: 0)
            view.document = document
        }
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}
