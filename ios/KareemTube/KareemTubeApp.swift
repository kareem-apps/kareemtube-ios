import SwiftUI
import QuickLook
import UniformTypeIdentifiers

@main
struct KareemTubeApp: App {
    var body: some Scene {
        WindowGroup { DownloadView() }
    }
}

struct DownloadView: View {
    @StateObject private var downloads = Downloads()
    @State private var link = ""
    @State private var preview: URL?

    private var arabic: Bool { Locale.preferredLanguages.first?.hasPrefix("ar") == true }
    private func t(_ english: String, _ arabic: String) -> String { self.arabic ? arabic : english }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField(t("Direct video or audio link", "رابط مباشر للفيديو أو الصوت"), text: $link)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button(t("Download", "تنزيل")) { downloads.start(link) }
                        .disabled(downloads.isActive || link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if downloads.isActive || downloads.message != nil {
                    Section(t("Downloading", "جارٍ التنزيل")) {
                        if downloads.isActive {
                            if let progress = downloads.progress {
                                ProgressView(value: progress) {
                                    Text(progress, format: .percent.precision(.fractionLength(0)))
                                }
                            } else {
                                ProgressView(t("Receiving file…", "جارٍ استلام الملف…"))
                            }
                            Button(t("Cancel download", "إلغاء التنزيل"), role: .destructive) { downloads.cancel() }
                        }
                        if let message = downloads.message { Text(message) }
                    }
                }
                Section(t("Saved files", "الملفات المحفوظة")) {
                    if downloads.files.isEmpty {
                        Text(t("No downloads yet", "لا توجد تنزيلات بعد")).foregroundStyle(.secondary)
                    }
                    ForEach(downloads.files, id: \.self) { file in
                        Button(file.lastPathComponent) { preview = file }
                    }
                }
            }
            .navigationTitle("KareemTube")
            .quickLookPreview($preview)
            .environment(\.layoutDirection, arabic ? .rightToLeft : .leftToRight)
        }
    }
}

final class Downloads: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published private(set) var isActive = false
    @Published private(set) var progress: Double?
    @Published private(set) var files: [URL] = []
    @Published private(set) var message: String?

    private lazy var session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: .main)
    private var task: URLSessionDownloadTask?

    private var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Downloads", isDirectory: true)
    }

    override init() {
        super.init()
        refreshFiles()
    }

    private func t(_ english: String, _ arabic: String) -> String {
        Locale.preferredLanguages.first?.hasPrefix("ar") == true ? arabic : english
    }

    func start(_ input: String) {
        guard task == nil else { return }
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              url.host?.isEmpty == false, url.user == nil, url.password == nil else {
            message = t("Enter a direct HTTPS media link.", "أدخل رابط HTTPS مباشر لملف وسائط.")
            return
        }
        message = nil
        isActive = true
        progress = nil
        let download = session.downloadTask(with: url)
        task = download
        download.resume()
    }

    func cancel() {
        let cancelled = task
        finish(t("Download cancelled.", "اتلغى التنزيل."))
        cancelled?.cancel()
    }

    private func finish(_ status: String) {
        task = nil
        isActive = false
        progress = nil
        message = status
    }

    private func refreshFiles() {
        files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        ))?.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending } ?? []
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard task === downloadTask, totalBytesExpectedToWrite > 0 else { return }
        progress = min(1, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard task === downloadTask else { return }
        guard let response = downloadTask.response as? HTTPURLResponse, (200...299).contains(response.statusCode) else {
            finish(t("The server rejected the download.", "السيرفر رفض التنزيل."))
            return
        }
        let candidates = [response.suggestedFilename, response.url?.lastPathComponent].compactMap { $0 }
        let mediaName = candidates.first { filename in
            let ext = (filename as NSString).pathExtension.lowercased()
            guard let type = UTType(filenameExtension: ext) else { return false }
            return type.conforms(to: .audio) || type.conforms(to: .movie)
        }
        let name = ((mediaName ?? response.suggestedFilename ?? "media") as NSString).lastPathComponent
        let ext = (name as NSString).pathExtension.lowercased()
        let mime = response.mimeType?.lowercased() ?? ""
        let isMedia = mediaName != nil
        guard mime.hasPrefix("video/") || mime.hasPrefix("audio/") ||
                (mime == "application/octet-stream" && isMedia) else {
            finish(t("This link did not return a video or audio file.", "الرابط ده ما رجّعش ملف فيديو أو صوت."))
            return
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let rawStem = (name as NSString).deletingPathExtension
            let stem = rawStem.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
            let filename = stem.isEmpty ? "media" : String(stem.prefix(48))
            let suffix = isMedia ? ext : (UTType(mimeType: mime)?.preferredFilenameExtension ?? "media")
            let destination = folder.appendingPathComponent("\(filename)-\(UUID().uuidString.prefix(8)).\(suffix)")
            try FileManager.default.moveItem(at: location, to: destination)
            refreshFiles()
            finish(t("File saved.", "الملف اتحفظ."))
        } catch {
            finish(t("Could not save the file.", "ما قدرناش نحفظ الملف."))
        }
    }

    func urlSession(_ session: URLSession, task completed: URLSessionTask, didCompleteWithError error: Error?) {
        guard task === completed else { return }
        finish(t("Download failed. Check the link and try again.", "التنزيل فشل. راجع الرابط وجرّب تاني."))
    }
}
