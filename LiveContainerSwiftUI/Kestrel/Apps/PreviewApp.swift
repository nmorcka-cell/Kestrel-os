import SwiftUI
import PDFKit
import PencilKit
import UniformTypeIdentifiers
import VisionKit

@available(iOS 26.0, *)
struct KPDFView: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.usePageViewController(false)
        view.document = document
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}

/// Preview: open PDFs and images from Files, mark them up with Apple Pencil,
/// rotate pages, scan documents and export.
@available(iOS 26.0, *)
struct KPreviewApp: View {
    @Environment(\.kPayload) private var payload
    @State private var url: URL?
    @State private var pdf: PDFDocument?
    @State private var image: UIImage?
    @State private var importing = false
    @State private var markup = false
    @State private var drawing = PKDrawing()
    @State private var scanning = false
    @State private var saved: String?

    var body: some View {
        NavigationStack {
            ZStack {
                if let pdf {
                    KPDFView(document: pdf)
                } else if let image {
                    Image(uiImage: image).resizable().scaledToFit().padding()
                } else {
                    ContentUnavailableView {
                        Label("Preview", systemImage: "doc.richtext")
                    } description: {
                        Text("Open a PDF or picture, or scan a document with the camera.")
                    } actions: {
                        Button("Open File") { importing = true }.buttonStyle(.glassProminent)
                        if VNDocumentCameraViewController.isSupported {
                            Button("Scan Document") { scanning = true }.buttonStyle(.glass)
                        }
                    }
                }
                if markup {
                    KCanvas(drawing: $drawing)
                }
            }
            .navigationTitle(url?.lastPathComponent ?? "Preview")
            .kPage()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Open", systemImage: "folder") { importing = true }
                    if VNDocumentCameraViewController.isSupported {
                        Button("Scan", systemImage: "doc.viewfinder") { scanning = true }
                    }
                    if pdf != nil || image != nil {
                        Button(markup ? "Done Marking Up" : "Markup", systemImage: "pencil.tip.crop.circle") {
                            if markup { flatten() }
                            markup.toggle()
                        }
                        if pdf != nil {
                            Button("Rotate Pages", systemImage: "rotate.right") { rotate() }
                        }
                        Button("Save to Files", systemImage: "square.and.arrow.down") { saveCopy() }
                        if let url { ShareLink(item: url) }
                    }
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image]) { result in
                if case .success(let picked) = result { load(picked, copy: true) }
            }
            .sheet(isPresented: $scanning) {
                KScanner { images in
                    let doc = PDFDocument()
                    for (i, img) in images.enumerated() {
                        if let page = PDFPage(image: img) { doc.insert(page, at: i) }
                    }
                    pdf = doc
                    image = nil
                    let out = KStore.uniqueURL(in: KStore.folder("Files"), name: "Scan \(Date().formatted(date: .numeric, time: .omitted).replacingOccurrences(of: "/", with: "-")).pdf")
                    doc.write(to: out)
                    url = out
                    saved = "Saved the scan to Files."
                }
                .ignoresSafeArea()
            }
            .alert(saved ?? "", isPresented: Binding(get: { saved != nil }, set: { if !$0 { saved = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .onAppear {
                if let payload, payload.hasPrefix("file:") { load(URL(fileURLWithPath: String(payload.dropFirst(5))), copy: false) }
            }
        }
    }

    private func load(_ picked: URL, copy: Bool) {
        var target = picked
        if copy {
            let scoped = picked.startAccessingSecurityScopedResource()
            target = KStore.uniqueURL(in: KStore.folder("Files"), name: picked.lastPathComponent)
            try? FileManager.default.copyItem(at: picked, to: target)
            if scoped { picked.stopAccessingSecurityScopedResource() }
        }
        url = target
        if KFileKind.isPDF(target) {
            pdf = PDFDocument(url: target)
            image = nil
        } else {
            image = UIImage(contentsOfFile: target.path)
            pdf = nil
        }
    }

    private func rotate() {
        guard let pdf else { return }
        for i in 0..<pdf.pageCount { pdf.page(at: i)?.rotation += 90 }
        self.pdf = pdf
    }

    /// Draws the markup into the picture, or adds it on top of the first PDF page.
    private func flatten() {
        guard !drawing.strokes.isEmpty else { return }
        if let image {
            let renderer = UIGraphicsImageRenderer(size: image.size)
            let mark = drawing.image(from: drawing.bounds.union(CGRect(origin: .zero, size: image.size)), scale: 1)
            self.image = renderer.image { _ in
                image.draw(at: .zero)
                mark.draw(in: CGRect(origin: .zero, size: image.size))
            }
        } else if let pdf, let page = pdf.page(at: 0) {
            let bounds = page.bounds(for: .mediaBox)
            let mark = drawing.image(from: bounds, scale: 2)
            let annotation = KStampAnnotation(bounds: bounds, image: mark)
            page.addAnnotation(annotation)
        }
        drawing = PKDrawing()
    }

    private func saveCopy() {
        let folder = KStore.folder("Files")
        if let pdf {
            let out = KStore.uniqueURL(in: folder, name: (url?.deletingPathExtension().lastPathComponent ?? "Document") + " edited.pdf")
            pdf.write(to: out)
            saved = "Saved \(out.lastPathComponent) to Files."
        } else if let image, let data = image.pngData() {
            let out = KStore.uniqueURL(in: folder, name: (url?.deletingPathExtension().lastPathComponent ?? "Image") + " edited.png")
            try? data.write(to: out)
            saved = "Saved \(out.lastPathComponent) to Files."
        }
    }
}

/// A PDF annotation that draws a picture, for markup on PDFs.
@available(iOS 26.0, *)
final class KStampAnnotation: PDFAnnotation {
    private var picture: UIImage?

    convenience init(bounds: CGRect, image: UIImage) {
        self.init(bounds: bounds, forType: .stamp, withProperties: nil)
        picture = image
    }

    override func draw(with box: PDFDisplayBox, in context: CGContext) {
        guard let cg = picture?.cgImage else { return }
        context.saveGState()
        context.draw(cg, in: bounds)
        context.restoreGState()
    }
}

/// The system document scanner.
@available(iOS 26.0, *)
struct KScanner: UIViewControllerRepresentable {
    let done: ([UIImage]) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: KScanner
        init(_ parent: KScanner) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            parent.done((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
            parent.dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.dismiss()
        }
    }
}
