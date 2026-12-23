import PhotosUI
import QuickLook
import TartibData
import SwiftUI
import UniformTypeIdentifiers

/// Files, photos and voice notes of one record. Everything is stored encrypted.
struct AttachmentsSection: View {
    @EnvironmentObject private var model: AppModel
    let ownerId: String
    var voice = false
    /// Receives text recognised from a voice note.
    var onTranscript: ((String) -> Void)?

    @StateObject private var recorder = VoiceRecorder()
    @State private var importing = false
    @State private var photo: PhotosPickerItem?
    @State private var preview: URL?

    private var files: [Attachment] { model.data.attachments.filter { $0.ownerId == ownerId } }

    var body: some View {
        Section(L.t("Вложения", "Замимаҳо")) {
            ForEach(files) { file in
                HStack {
                    Button { preview = model.openAttachment(file) } label: {
                        InfoRow(title: file.name, value: ByteCountFormatter.string(fromByteCount: Int64(file.size), countStyle: .file))
                    }
                    if file.name.hasSuffix(".m4a"), let onTranscript, Transcriber.isSupported {
                        Button(L.t("В текст", "Ба матн (русӣ)")) {
                            guard let url = model.openAttachment(file) else { return }
                            Task {
                                if let text = await Transcriber.russianText(from: url) { onTranscript(text) }
                                else { model.errorMessage = L.t("Не удалось распознать речь.", "Нутқ шинохта нашуд.") }
                            }
                        }
                        .font(.footnote)
                    }
                }
                .buttonStyle(.borderless)
                .swipeActions {
                    Button(L.t("Удалить", "Нест кардан"), role: .destructive) { model.purge(file) }
                }
            }
            Button(L.t("Добавить файл", "Илова кардани файл")) { importing = true }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.item]) { result in
                    guard case .success(let url) = result else { return }
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    do { model.attach(try Data(contentsOf: url), name: url.lastPathComponent, to: ownerId) }
                    catch { model.errorMessage = L.t("Файл не прочитан.", "Файл хонда нашуд.") }
                }
            PhotosPicker(L.t("Добавить фото", "Илова кардани акс"), selection: $photo, matching: .images)
                .onChange(of: photo) { _, item in
                    guard let item else { return }
                    Task {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            let type = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
                            model.attach(data, name: "photo-\(files.count + 1).\(type)", to: ownerId)
                        }
                        photo = nil
                    }
                }
            if voice {
                Button(recorder.isRecording ? L.t("Остановить запись", "Қатъ кардани сабт") : L.t("Записать голос", "Сабти овоз")) {
                    if recorder.isRecording {
                        if let data = recorder.stop() { model.attach(data, name: "voice-\(files.count + 1).m4a", to: ownerId) }
                    } else {
                        Task {
                            if !(await recorder.start()) {
                                model.errorMessage = L.t("Нет доступа к микрофону. Разрешите его в Настройках iPhone.",
                                                         "Дастрасӣ ба микрофон нест. Онро дар Танзимоти iPhone иҷозат диҳед.")
                            }
                        }
                    }
                }
                .foregroundStyle(recorder.isRecording ? Theme.Palette.danger : Theme.Palette.accentText)
            }
        }
        .quickLookPreview($preview)
        .onDisappear { if recorder.isRecording { _ = recorder.stop() } }
    }
}
