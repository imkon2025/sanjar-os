import SwiftUI
import TartibData

/// On the old phone: approves the request and sends everything.
struct SendDataView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var transfer = Transfer()
    @State private var code = ""
    /// Separate from `transfer.request`, which stays set while Face ID is on screen.
    @State private var asking = false
    @State private var approvedCode: String?
    @State private var status = ""

    var body: some View {
        ScreenList(title: L.t("На новый телефон", "Ба телефони нав")) {
            Section {
                Text(L.t("1. На новом телефоне откройте TARTIB и нажмите «Получить данные с другого телефона».\n2. Выберите там этот iPhone.\n3. Здесь появится запрос.",
                         "1. Дар телефони нав TARTIB-ро кушоед ва «Гирифтани маълумот аз телефони дигар»-ро пахш кунед.\n2. Дар он ҷо ҳамин iPhone-ро интихоб кунед.\n3. Дар ин ҷо дархост мебарояд."))
                EmptyRow(text: L.t("Оба телефона должны быть рядом, с включёнными Wi-Fi и Bluetooth. Интернет не нужен.",
                                   "Ҳарду телефон наздик бошанд, Wi-Fi ва Bluetooth фаъол. Интернет лозим нест."))
            }
            Section {
                if transfer.sent {
                    Text(L.t("Данные отправлены. На этом телефоне они остались.", "Маълумот фиристода шуд. Дар ин телефон низ боқӣ монд."))
                } else if approvedCode != nil {
                    HStack(spacing: Theme.Space.m) {
                        ProgressView()
                        Text(L.t("Отправка…", "Фиристода мешавад…"))
                    }
                } else {
                    Text(L.t("Ожидание запроса…", "Интизори дархост…")).foregroundStyle(Theme.Palette.textSecondary)
                }
                if !status.isEmpty { Text(status).foregroundStyle(Theme.Palette.danger) }
            }
        }
        .onAppear { transfer.waitForNewPhone() }
        .onDisappear { transfer.stop() }
        .alert(L.t("Передать все данные на другой телефон?", "Розӣ ҳастед, ки ҳамаи маълумот ба телефони дигар гузарад?"),
               isPresented: $asking) {
            TextField(L.t("Код с нового телефона", "Рамз аз телефони нав"), text: $code).keyboardType(.numberPad)
            Button(L.t("Да", "Ҳа"), action: approve)
            Button(L.t("Нет", "Не"), role: .cancel) {
                transfer.answer(false)
                code = ""
            }
        } message: {
            Text(L.t("\(transfer.request?.displayName ?? "") просит клиентов, финансы и всё остальное. Соглашайтесь, только если это ваш телефон. Введите 8 цифр с его экрана.",
                     "\(transfer.request?.displayName ?? "") муштариён, молия ва ҳамаи маълумотро мепурсад. Танҳо агар телефони худатон бошад, розӣ шавед. 8 рақами экрани онро нависед."))
        }
        .onChange(of: transfer.request) { _, request in asking = request != nil }
        .onChange(of: transfer.connected) { _, peer in
            guard peer != nil, let approvedCode else { return }
            Task {
                do { transfer.send(try await model.makeBackup(password: approvedCode)) }
                catch { status = L.t("Не удалось подготовить данные.", "Маълумот омода нашуд.") + " \(error)" }
            }
        }
        .onChange(of: transfer.failure) { _, failure in
            guard let failure else { return }
            status = L.t("Передача не удалась. Откройте экран заново.", "Гузаронидан нашуд. Ин саҳифаро аз нав кушоед.") + " " + failure
            approvedCode = nil
        }
    }

    private func approve() {
        let typed = code.filter(\.isNumber)
        code = ""
        guard typed.count == 8 else {
            status = L.t("Код должен состоять из 8 цифр. Отправьте запрос ещё раз.", "Рамз бояд 8 рақам бошад. Дархостро аз нав фиристед.")
            transfer.answer(false)
            return
        }
        Task {
            // The same proof as opening the app: whoever holds the phone must be its owner.
            if AppLock.enabled, AppLock.isAvailable, !(await AppLock.authenticate()) {
                transfer.answer(false)
                return
            }
            status = ""
            approvedCode = typed
            transfer.answer(true)
        }
    }
}

/// On the new phone: shows the code, picks the old phone and restores what arrives.
struct ReceiveDataView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var transfer = Transfer()
    @State private var code = String((0..<8).map { _ in "0123456789".randomElement()! })
    @State private var verified: BackupArchive.Payload?
    @State private var asked = false
    @State private var status = ""

    var body: some View {
        ScreenList(title: L.t("С другого телефона", "Аз телефони дигар")) {
            Section {
                Text(L.t("На старом телефоне откройте Настройки → Передать на новый телефон.",
                         "Дар телефони кӯҳна Танзимот → Гузаронидан ба телефони навро кушоед."))
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(L.t("Код для старого телефона", "Рамз барои телефони кӯҳна")).foregroundStyle(Theme.Palette.textSecondary)
                    Text(code).font(.largeTitle.weight(.medium)).monospacedDigit().accessibilityIdentifier("transferCode")
                }
            }
            Section(L.t("Выберите старый телефон", "Телефони кӯҳнаро интихоб кунед")) {
                if transfer.peers.isEmpty { EmptyRow(text: L.t("Поиск…", "Ҷустуҷӯ…")) }
                ForEach(transfer.peers, id: \.self) { peer in
                    Button(peer.displayName) {
                        asked = true
                        status = L.t("Подтвердите на старом телефоне.", "Дар телефони кӯҳна тасдиқ кунед.")
                        transfer.ask(peer)
                    }
                    .disabled(asked)
                }
            }
            if !status.isEmpty { Text(status).foregroundStyle(Theme.Palette.textSecondary) }
        }
        .onAppear { transfer.searchForOldPhone() }
        .onDisappear { transfer.stop() }
        .onChange(of: transfer.received) { _, data in
            guard let data else { return }
            status = L.t("Проверка…", "Санҷиш…")
            let code = code
            Task {
                do { verified = try await Task.detached { try BackupArchive.open(data, password: code) }.value }
                catch {
                    status = L.t("Данные не открылись: проверьте код. Ничего не изменено.", "Маълумот кушода нашуд: рамзро санҷед. Чизе тағйир наёфт.")
                }
            }
        }
        .onChange(of: transfer.failure) { _, failure in
            guard let failure else { return }
            status = L.t("Передача не удалась. Откройте экран заново.", "Гузаронидан нашуд. Ин саҳифаро аз нав кушоед.") + " " + failure
        }
        .alert(L.t("Заменить данные на этом телефоне?", "Маълумоти ин телефон иваз шавад?"),
               isPresented: Binding(get: { verified != nil }, set: { if !$0 { verified = nil } })) {
            Button(L.t("Заменить", "Иваз кардан"), role: .destructive, action: restore)
            Button(L.t("Отмена", "Бекор"), role: .cancel) {}
        } message: {
            Text(L.t("Получено записей: \(verified?.data.count ?? 0).", "Сабтҳои гирифташуда: \(verified?.data.count ?? 0)."))
        }
    }

    private func restore() {
        guard let verified else { return }
        do {
            try model.restoreBackup(verified)
            status = L.t("Данные перенесены.", "Маълумот гузаронида шуд.")
        } catch {
            status = L.t("Перенос не выполнен, данные не изменены.", "Гузаронидан иҷро нашуд, маълумот тағйир наёфт.") + " \(error)"
        }
    }
}
