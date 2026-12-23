import CoreImage.CIFilterBuiltins
import PhotosUI
import SwiftUI
import TartibData

struct Avatar: View {
    let photo: Data?
    var size: CGFloat = 96

    var body: some View {
        Group {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size / 2.5))
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.Palette.surface)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// Center square, at most 512 points, so the database and backups stay small.
private func thumbnail(_ data: Data) -> Data? {
    guard let image = UIImage(data: data) else { return nil }
    let side = min(image.size.width, image.size.height)
    guard side > 0 else { return nil }
    let target = min(side, 512)
    let scale = target / side
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: target, height: target), format: format).jpegData(withCompressionQuality: 0.8) { _ in
        image.draw(in: CGRect(x: (target - image.size.width * scale) / 2, y: (target - image.size.height * scale) / 2,
                              width: image.size.width * scale, height: image.size.height * scale))
    }
}

/// Shared by registration and editing.
struct ProfileFields: View {
    @Binding var profile: Profile
    @State private var picked: PhotosPickerItem?

    var body: some View {
        Section {
            HStack(spacing: Theme.Space.l) {
                Avatar(photo: profile.photo, size: 72)
                PhotosPicker(L.t("Выбрать фото", "Интихоби акс"), selection: $picked, matching: .images)
                    .onChange(of: picked) { _, item in
                        guard let item else { return }
                        Task {
                            if let data = try? await item.loadTransferable(type: Data.self) { profile.photo = thumbnail(data) }
                            picked = nil
                        }
                    }
            }
            TextField(L.t("Имя и фамилия", "Ному насаб"), text: $profile.name).accessibilityIdentifier("profileName")
            TextField(L.t("Профессия", "Касб"), text: $profile.job)
            TextField(L.t("О себе", "Дар бораи худ"), text: $profile.about, axis: .vertical).lineLimit(2...5)
        }
        Section(L.t("Контакты для визитки", "Тамос барои визитка")) {
            TextField(L.t("Телефон", "Телефон"), text: $profile.phone).keyboardType(.phonePad)
            TextField("Telegram", text: $profile.telegram).textInputAutocapitalization(.never).autocorrectionDisabled()
            TextField("Instagram", text: $profile.instagram).textInputAutocapitalization(.never).autocorrectionDisabled()
            TextField("Email", text: $profile.email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
        }
    }
}

/// Local registration, shown once. Nothing is sent anywhere.
struct RegistrationView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("language") private var language = "tg"
    @State private var profile = Profile()
    @State private var restoring = false
    @State private var receiving = false

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        Picker(L.t("Язык", "Забон"), selection: $language) {
                            Text("Тоҷикӣ").tag("tg")
                            Text("Русский").tag("ru")
                        }
                        .pickerStyle(.segmented)
                        Text(L.t("Регистрация остаётся на этом iPhone. Интернет, SMS и пароль не нужны.",
                                 "Бақайдгирӣ дар ҳамин iPhone мемонад. Интернет, SMS ва парол лозим нест."))
                            .font(.footnote)
                            .foregroundStyle(Theme.Palette.textSecondary)
                    }
                    ProfileFields(profile: $profile)
                    Section {
                        Button(L.t("Получить данные с другого телефона", "Гирифтани маълумот аз телефони дигар")) { receiving = true }
                        Button(L.t("У меня есть резервная копия", "Ман нусхаи эҳтиётӣ дорам")) { restoring = true }
                    }
                }
                .listRowBackground(Theme.Palette.card)
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Palette.background)
            .navigationTitle(L.t("Добро пожаловать", "Хуш омадед"))
            .safeAreaInset(edge: .bottom) {
                Button(L.t("Готово", "Тамом")) { model.save(profile) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!filled(profile.name))
                    .accessibilityIdentifier("register")
                    .padding(Theme.Space.l)
                    .background(Theme.Palette.background)
            }
        }
        .environment(\.locale, L.locale)
        .alert(L.t("Ошибка", "Хато"), isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        .sheet(isPresented: $restoring) {
            NavigationStack {
                BackupView().toolbar { Button(L.t("Закрыть", "Пӯшидан")) { restoring = false } }
            }
        }
        .sheet(isPresented: $receiving) {
            NavigationStack {
                ReceiveDataView().toolbar { Button(L.t("Закрыть", "Пӯшидан")) { receiving = false } }
            }
        }
        // The name typed in the settings of an earlier version is not asked twice.
        .onAppear { if profile.name.isEmpty { profile.name = UserDefaults.standard.string(forKey: "name") ?? "" } }
    }
}

/// The shareable card: photo, name and a QR code with the contacts.
private struct BusinessCard: View {
    let profile: Profile

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            Avatar(photo: profile.photo)
            Text(profile.name).font(.title2.weight(.medium)).foregroundStyle(Theme.Palette.textPrimary)
            if !profile.job.isEmpty { Text(profile.job).foregroundStyle(Theme.Palette.accentText) }
            if !profile.about.isEmpty { Text(profile.about).font(.subheadline).foregroundStyle(Theme.Palette.textSecondary) }
            if let code = qr(profile.vCard) {
                Image(uiImage: code)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 200, height: 200)
                    .padding(Theme.Space.m)
                    .background(.white, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                    .accessibilityLabel("QR")
            }
        }
        .multilineTextAlignment(.center)
        .padding(Theme.Space.xl)
        .frame(maxWidth: .infinity)
    }

    private func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}

struct ProfileView: View {
    @EnvironmentObject private var model: AppModel
    @State private var editing: Profile?

    var body: some View {
        let profile = model.data.profile ?? Profile()
        ScreenList(title: L.t("Профиль", "Профил")) {
            Section {
                BusinessCard(profile: profile)
                if let image = picture(profile) {
                    ShareLink(item: image, preview: SharePreview(profile.name, image: image)) {
                        Label(L.t("Отправить визитку", "Фиристодани визитка"), systemImage: "square.and.arrow.up")
                    }
                }
            }
            Section(L.t("Мои результаты, видны только вам", "Натиҷаҳои ман, танҳо худатон мебинед")) {
                InfoRow(title: L.t("Завершённые проекты", "Лоиҳаҳои анҷомёфта"), value: "\(model.data.projects.filter { $0.status == .completed }.count)")
                InfoRow(title: L.t("Клиенты", "Муштариён"), value: "\(model.data.clients.count)")
                InfoRow(title: L.t("Опубликованный контент", "Контенти нашршуда"), value: "\(model.data.contents.filter { $0.status == .published }.count)")
            }
        }
        .toolbar {
            Button(L.t("Изменить", "Таҳрир")) { editing = profile }.accessibilityIdentifier("edit")
        }
        .sheet(item: $editing) { ProfileEditor(profile: $0) }
    }

    @MainActor private func picture(_ profile: Profile) -> Image? {
        let renderer = ImageRenderer(content: BusinessCard(profile: profile).frame(width: 360).background(Theme.Palette.background))
        renderer.scale = 3
        return renderer.uiImage.map(Image.init(uiImage:))
    }
}

private struct ProfileEditor: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State var profile: Profile

    var body: some View {
        NavigationStack {
            Form {
                Group { ProfileFields(profile: $profile) }.listRowBackground(Theme.Palette.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle(L.t("Профиль", "Профил"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("Отмена", "Бекор")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("Сохранить", "Сабт")) {
                        model.save(profile)
                        dismiss()
                    }
                    .disabled(!filled(profile.name))
                    .accessibilityIdentifier("save")
                }
            }
        }
        .interactiveDismissDisabled()
        .preferredColorScheme(.light)
    }
}
