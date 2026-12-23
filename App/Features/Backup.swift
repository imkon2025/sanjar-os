import TartibData
import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct BackupView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("lastBackup") private var lastBackup = 0.0
    @State private var password = ""
    @State private var repeated = ""
    @State private var restorePassword = ""
    @State private var document: BackupDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var archive: Data?
    @State private var verified: BackupArchive.Payload?
    @State private var snapshot: URL?
    @State private var busy = false
    @State private var status = ""

    var body: some View {
        ScreenList(title: L.t("Резервные копии", "Нусхаҳои эҳтиётӣ")) {
            Section(L.t("Создать копию", "Сохтани нусха")) {
                EmptyRow(text: L.t("Копия шифруется вашим паролем. Забытый пароль восстановить нельзя.",
                                   "Нусха бо пароли шумо рамзгузорӣ мешавад. Пароли фаромӯшшуда барқарор намешавад."))
                SecureField(L.t("Пароль, не менее 8 знаков", "Парол, на камтар аз 8 аломат"), text: $password)
                SecureField(L.t("Повторите пароль", "Паролро такрор кунед"), text: $repeated)
                Button(L.t("Сохранить в «Файлы»", "Сабт дар «Файлҳо»"), action: export)
                    .disabled(busy || password.count < BackupArchive.minimumPasswordLength || password != repeated)
                if lastBackup > 0 {
                    InfoRow(title: L.t("Последняя копия", "Нусхаи охирин"), value: L.date(Date(timeIntervalSince1970: lastBackup), time: true))
                }
            }

            Section(L.t("Восстановить", "Барқарор кардан")) {
                SecureField(L.t("Пароль копии", "Пароли нусха"), text: $restorePassword)
                Button(L.t("Выбрать файл копии", "Интихоби файли нусха")) { importing = true }
                    .disabled(busy || restorePassword.isEmpty)
                    .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
                        guard case .success(let url) = result else { return }
                        let access = url.startAccessingSecurityScopedResource()
                        defer { if access { url.stopAccessingSecurityScopedResource() } }
                        archive = try? Data(contentsOf: url)
                        check()
                    }
            }

            if busy { ProgressView() }
            if !status.isEmpty { Text(status).foregroundStyle(Theme.Palette.textSecondary) }

            Section(L.t("Снимки на этом iPhone", "Нусхаҳо дар ҳамин iPhone")) {
                EmptyRow(text: L.t("Создаются раз в день и перед восстановлением. Они не заменяют копию в «Файлах».",
                                   "Ҳар рӯз ва пеш аз барқароркунӣ сохта мешаванд. Онҳо ҷойи нусхаи «Файлҳо»-ро намегиранд."))
                ForEach(model.snapshots, id: \.self) { url in
                    Button(url.lastPathComponent == "before-restore"
                           ? L.t("Перед последним восстановлением", "Пеш аз барқароркунии охирин")
                           : url.lastPathComponent.replacingOccurrences(of: "kept-", with: "").replacingOccurrences(of: "day-", with: "")) { snapshot = url }
                }
            }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .data, defaultFilename: fileName) { result in
            if case .success = result {
                lastBackup = Date().timeIntervalSince1970
                Notifications.reschedule(model.data)
                password = ""
                repeated = ""
                status = L.t("Копия сохранена.", "Нусха сабт шуд.")
            }
            document = nil
        }
        .alert(L.t("Заменить данные копией?", "Маълумот бо нусха иваз шавад?"),
               isPresented: Binding(get: { verified != nil }, set: { if !$0 { verified = nil } })) {
            Button(L.t("Заменить", "Иваз кардан"), role: .destructive, action: restore)
            Button(L.t("Отмена", "Бекор"), role: .cancel) {}
        } message: {
            if let verified {
                Text(L.t("Копия проверена. Создана \(L.date(verified.createdAt, time: true)), записей: \(verified.data.count). Текущие данные сохранятся в снимке.",
                         "Нусха санҷида шуд. Санаи сохтан: \(L.date(verified.createdAt, time: true)), сабтҳо: \(verified.data.count). Маълумоти ҳозира дар нусхаи маҳаллӣ мемонад."))
            }
        }
        .confirmationDialog(L.t("Вернуть данные из этого снимка?", "Маълумот аз ин нусха баргардонида шавад?"),
                            isPresented: Binding(get: { snapshot != nil }, set: { if !$0 { snapshot = nil } }), titleVisibility: .visible) {
            Button(L.t("Вернуть", "Баргардондан"), role: .destructive) {
                if let snapshot { model.restoreSnapshot(snapshot) }
            }
        }
    }

    private var fileName: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        return "TartibOS-\(formatter.string(from: Date())).tartibbackup"
    }

    private func export() {
        busy = true
        status = ""
        Task {
            defer { busy = false }
            do {
                document = BackupDocument(data: try await model.makeBackup(password: password))
                exporting = true
            } catch {
                status = L.t("Не удалось создать копию.", "Нусха сохта нашуд.") + " \(error)"
            }
        }
    }

    private func check() {
        guard let archive else {
            status = L.t("Файл не прочитан.", "Файл хонда нашуд.")
            return
        }
        busy = true
        status = ""
        let password = restorePassword
        Task {
            defer { busy = false }
            do {
                verified = try await Task.detached { try BackupArchive.open(archive, password: password) }.value
            } catch BackupArchive.Failure.wrongPasswordOrDamaged {
                status = L.t("Неверный пароль или файл повреждён. Данные не изменены.", "Парол нодуруст ё файл вайрон аст. Маълумот тағйир наёфт.")
            } catch BackupArchive.Failure.newerVersion {
                status = L.t("Копия из более новой версии приложения.", "Нусха аз версияи навтари барнома аст.")
            } catch {
                status = L.t("Это не копия TARTIB или она повреждена.", "Ин нусхаи TARTIB нест ё вайрон шудааст.")
            }
        }
    }

    private func restore() {
        guard let verified else { return }
        do {
            try model.restoreBackup(verified)
            restorePassword = ""
            status = L.t("Данные восстановлены.", "Маълумот барқарор шуд.")
        } catch {
            status = L.t("Восстановление не выполнено, данные не изменены.", "Барқароркунӣ иҷро нашуд, маълумот тағйир наёфт.") + " \(error)"
        }
    }
}

private struct TrashRow: Identifiable {
    let id: String
    let title: String
    let date: Date
    let restore: () -> Void
    let purge: () -> Void
}

struct TrashView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirm = false

    private func rows<T: Item>(_ items: [T], _ title: (T) -> String) -> [TrashRow] {
        items.compactMap { item in
            guard let date = item.deletedAt else { return nil }
            return TrashRow(id: item.id, title: title(item), date: date, restore: { model.restore(item) }, purge: { model.purge(item) })
        }
    }

    private var trash: [TrashRow] {
        let all = model.all
        var result = rows(all.tasks, \.title)
        result += rows(all.projects, \.name)
        result += rows(all.clients, \.name)
        result += rows(all.stages, \.title)
        result += rows(all.interactions, \.text)
        result += rows(all.contents, \.title)
        result += rows(all.ideas, \.title)
        result += rows(all.money) { "\($0.note.isEmpty ? $0.category.label : $0.note), \(L.money($0.amount, $0.currency))" }
        result += rows(all.events, \.title)
        result += rows(all.habits ?? [], \.title)
        return result.sorted { $0.date > $1.date }
    }

    var body: some View {
        ScreenList(title: L.t("Корзина", "Сабад")) {
            if trash.isEmpty { TartibEmptyState(art: "ArtTrash", title: L.t("Корзина пуста", "Сабад холист")) }
            ForEach(trash) { row in
                HStack {
                    InfoRow(title: row.title, subtitle: L.date(row.date, time: true))
                    Button(L.t("Вернуть", "Барқарор"), action: row.restore).buttonStyle(.borderless)
                }
                .swipeActions { Button(L.t("Удалить навсегда", "Бебозгашт нест кардан"), role: .destructive, action: row.purge) }
            }
        }
        .toolbar {
            if !trash.isEmpty {
                Button(L.t("Очистить", "Холӣ кардан")) { confirm = true }
            }
        }
        .confirmationDialog(L.t("Удалить всё из корзины без возврата?", "Ҳамаи сабад бебозгашт нест карда шавад?"), isPresented: $confirm, titleVisibility: .visible) {
            Button(L.t("Удалить", "Нест кардан"), role: .destructive) { trash.forEach { $0.purge() } }
        }
    }
}
