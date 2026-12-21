import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct ShelfImage: Codable, Identifiable {
    static let byteLimit = 1_000_000
    static let tiffInputLimit = 16_000_000
    private static let thumbnails: NSCache<NSUUID, NSImage> = {
        let cache = NSCache<NSUUID, NSImage>()
        cache.countLimit = 24
        return cache
    }()

    let id: UUID
    let data: Data
    let typeIdentifier: String

    var type: UTType { typeIdentifier == UTType.jpeg.identifier ? .jpeg : .png }
    var displayName: String { type == .jpeg ? "JPEG image" : "PNG image" }

    static func make(from input: Data, allowTIFF: Bool = false) -> ShelfImage? {
        guard !input.isEmpty, input.count <= (allowTIFF ? tiffInputLimit : byteLimit),
              let source = CGImageSourceCreateWithData(input as CFData, nil),
              let identifier = CGImageSourceGetType(source) as String?,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= 24_000_000 / height else { return nil }

        let data: Data
        let type: UTType
        switch identifier {
        case UTType.png.identifier:
            data = input
            type = .png
        case UTType.jpeg.identifier:
            data = input
            type = .jpeg
        case UTType.tiff.identifier where allowTIFF:
            let encoded = NSMutableData()
            guard let picture = CGImageSourceCreateImageAtIndex(source, 0, nil),
                  let destination = CGImageDestinationCreateWithData(encoded, UTType.png.identifier as CFString, 1, nil)
            else { return nil }
            CGImageDestinationAddImage(destination, picture, nil)
            guard CGImageDestinationFinalize(destination) else { return nil }
            data = encoded as Data
            type = .png
        default:
            return nil
        }
        guard data.count <= byteLimit else { return nil }
        let item = ShelfImage(id: UUID(), data: data, typeIdentifier: type.identifier)
        guard item.thumbnail != nil else { return nil }
        return item
    }

    var thumbnail: NSImage? {
        let key = id as NSUUID
        if let cached = Self.thumbnails.object(forKey: key) { return cached }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 240
        ] as [CFString: Any]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        let thumbnail = NSImage(cgImage: image, size: .zero)
        Self.thumbnails.setObject(thumbnail, forKey: key)
        return thumbnail
    }

    func dragProvider() -> NSItemProvider {
        let provider = NSItemProvider()
        provider.suggestedName = "ClipNook Image"
        provider.registerDataRepresentation(forTypeIdentifier: typeIdentifier, visibility: .all) { completion in
            completion(data, nil)
            return nil
        }
        return provider
    }
}

final class ImageShelf: ObservableObject {
    static let dropTypes: [UTType] = [.fileURL, .png, .jpeg, .tiff]
    static let pasteboardDropTypes = dropTypes.map { NSPasteboard.PasteboardType($0.identifier) }

    private static let capacity = 16
    private let storageURL: URL
    @Published private(set) var items: [ShelfImage]
    @Published private(set) var status = ""

    static var defaultStorageURL: URL {
        URL.applicationSupportDirectory.appendingPathComponent("ClipNook/ImageShelf.plist")
    }

    init(storageURL: URL) {
        self.storageURL = storageURL
        items = (try? Data(contentsOf: storageURL))
            .flatMap { try? PropertyListDecoder().decode([ShelfImage].self, from: $0) } ?? []
    }

    func insert(_ item: ShelfImage) {
        let existing = items.first { $0.typeIdentifier == item.typeIdentifier && $0.data == item.data }
        items.removeAll { $0.id == existing?.id }
        items.insert(existing ?? item, at: 0)
        if items.count > Self.capacity { items.removeLast(items.count - Self.capacity) }
        save(status: "Image added")
    }

    func copy(_ item: ShelfImage, using write: (ShelfImage) -> Bool) {
        status = write(item) ? "Image copied" : "Couldn’t copy image"
    }

    func remove(_ item: ShelfImage) {
        items.removeAll { $0.id == item.id }
        save(status: "Image removed")
    }

    func acceptDrop(_ providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers.prefix(Self.capacity) {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                accepted = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { value, _ in
                    let url = value as? URL ?? (value as? Data).flatMap {
                        URL(dataRepresentation: $0, relativeTo: nil)
                    }
                    self.finishDrop(url.flatMap(Self.readImageFile))
                }
            } else if let type = Self.dropTypes.dropFirst().first(where: {
                provider.hasItemConformingToTypeIdentifier($0.identifier)
            }) {
                accepted = true
                provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                    self.finishDrop(data.flatMap { ShelfImage.make(from: $0, allowTIFF: type == .tiff) })
                }
            }
        }
        return accepted
    }

    func acceptDrop(_ pasteboard: NSPasteboard) -> Bool {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self],
                                          options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        var received = false
        for url in urls.prefix(Self.capacity) {
            if let item = Self.readImageFile(url) {
                insert(item)
                received = true
            }
        }
        if received { return true }

        for type in Self.dropTypes.dropFirst() {
            if let data = pasteboard.data(forType: .init(type.identifier)),
               let item = ShelfImage.make(from: data, allowTIFF: type == .tiff) {
                insert(item)
                return true
            }
        }
        status = "Drop a PNG or JPEG up to 1 MB."
        return false
    }

    private static func readImageFile(_ url: URL) -> ShelfImage? {
        guard url.isFileURL else { return nil }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              values.isRegularFile == true, let size = values.fileSize, size <= ShelfImage.byteLimit,
              let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: ShelfImage.byteLimit + 1) else { return nil }
        return ShelfImage.make(from: data)
    }

    private func finishDrop(_ item: ShelfImage?) {
        DispatchQueue.main.async {
            if let item {
                self.insert(item)
            } else {
                self.status = "Drop a PNG or JPEG up to 1 MB."
            }
        }
    }

    private func save(status: String) {
        do {
            try FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            try encoder.encode(items).write(to: storageURL, options: .atomic)
            self.status = status
        } catch {
            self.status = "Couldn’t save image shelf."
        }
    }
}

struct ImageShelfView: View {
    @ObservedObject var shelf: ImageShelf
    let copy: (ShelfImage) -> Bool
    @State private var dropTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Drop PNG or JPEG up to 1 MB", systemImage: "arrow.down.to.line")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(dropTargeted ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 8))
            if shelf.items.isEmpty {
                Text("Copy an image or drop a file here.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(shelf.items) { item in
                            Button {
                                shelf.copy(item, using: copy)
                            } label: {
                                if let thumbnail = item.thumbnail {
                                    Image(nsImage: thumbnail)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxWidth: .infinity, minHeight: 64, maxHeight: 64)
                                        .padding(5)
                                        .contentShape(Rectangle())
                                }
                            }
                            .buttonStyle(.plain)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                            .accessibilityLabel("Copy \(item.displayName)")
                            .help("Click to copy · Drag to another app")
                            .onDrag { item.dragProvider() }
                            .contextMenu {
                                Button("Copy Image") {
                                    shelf.copy(item, using: copy)
                                }
                                Button("Remove Image", role: .destructive) { shelf.remove(item) }
                            }
                        }
                    }
                }
            }
            Text(shelf.status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(minHeight: 14)
        }
        .onDrop(of: ImageShelf.dropTypes, isTargeted: $dropTargeted, perform: shelf.acceptDrop)
    }
}

final class ShelfDropState: ObservableObject {
    @Published var targeted = false
}

final class ShelfDropHostingView: NSHostingView<ShelfEdgeHandle> {
    private let shelf: ImageShelf
    private let dropState: ShelfDropState

    convenience init(history: History) {
        self.init(rootView: ShelfEdgeHandle(history: history, dropState: ShelfDropState()))
    }

    required init(rootView: ShelfEdgeHandle) {
        shelf = rootView.history.imageShelf
        dropState = rootView.dropState
        super.init(rootView: rootView)
        registerForDraggedTypes(ImageShelf.pasteboardDropTypes)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let accepts = sender.draggingSourceOperationMask.contains(.copy) &&
            sender.draggingPasteboard.availableType(from: ImageShelf.pasteboardDropTypes) != nil
        dropState.targeted = accepts
        return accepts ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        dropState.targeted = false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        dropState.targeted = false
        return shelf.acceptDrop(sender.draggingPasteboard)
    }
}

struct ShelfEdgeHandle: View {
    @ObservedObject var history: History
    @ObservedObject var dropState: ShelfDropState

    private var dropTargeted: Bool { dropState.targeted }

    var body: some View {
        Image(systemName: dropTargeted ? "arrow.down.to.line" : "clipboard")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(dropTargeted ? Color.accentColor : Color.secondary)
            .frame(width: 32, height: 88)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .opacity(dropTargeted ? 1 : 0.62)
            .contentShape(Rectangle())
            .accessibilityLabel("ClipNook edge handle")
            .modifier(CopyPulseGlow(lastCopyAt: history.lastCopyAt))
    }
}

struct CopyPulseGlow: ViewModifier {
    let lastCopyAt: TimeInterval
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glowing = false

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.green.opacity(glowing ? 0.9 : 0), lineWidth: 2)
                    .shadow(color: glowing ? .green : .clear, radius: 3)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .task(id: lastCopyAt) { @MainActor in
                let remaining = 0.75 - (ProcessInfo.processInfo.systemUptime - lastCopyAt)
                guard remaining > 0 else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
                    glowing = true
                }
                try? await Task.sleep(for: .seconds(remaining))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                    glowing = false
                }
            }
    }
}
