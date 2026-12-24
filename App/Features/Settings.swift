import TartibData
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("language") private var language = "tg"
    @AppStorage("notifications") private var notifications = false
    @AppStorage("morningSummary") private var morningSummary = true
    @State private var lockEnabled = AppLock.enabled
    @State private var confirmErase = false
    @AppStorage("winterEffects") private var effects = true
    @AppStorage("winterWeather") private var weather = "auto"

    var body: some View {
        ScreenList(title: L.t("Настройки", "Танзимот")) {
            Section(L.t("Профиль", "Профил")) {
                NavigationLink(L.t("Мой профиль", "Профили ман")) { ProfileView() }
                Picker(L.t("Язык", "Забон"), selection: $language) {
                    Text("Тоҷикӣ").tag("tg")
                    Text("Русский").tag("ru")
                }
                .pickerStyle(.segmented)
                InfoRow(title: L.t("Оформление", "Намуди зоҳирӣ"), value: L.t("Светлое", "Равшан"))
            }

            Section(L.t("Зима", "Зимистон")) {
                Toggle(L.t("Погодные эффекты", "Эффектҳои обу ҳаво"), isOn: $effects)
                if effects {
                    Picker(L.t("Погода", "Обу ҳаво"), selection: $weather) {
                        Text(L.t("Сама меняется", "Худкор")).tag("auto")
                        ForEach(Weather.allCases, id: \.self) { Text($0.label).tag($0.rawValue) }
                    }
                }
            }
            .onChange(of: effects) { _, _ in Winter.shared.refresh() }
            .onChange(of: weather) { _, _ in Winter.shared.refresh() }

            Section(L.t("Безопасность", "Амният")) {
                Toggle(L.t("Face ID или код-пароль", "Face ID ё рамзи телефон"), isOn: Binding(get: { lockEnabled }, set: setLock))
                if !AppLock.isAvailable {
                    EmptyRow(text: L.t("На iPhone не задан код-пароль, поэтому приложение не защищено.",
                                       "Дар iPhone рамз гузошта нашудааст, бинобар ин барнома ҳифз намешавад."))
                }
            }

            Section(L.t("Уведомления", "Огоҳиномаҳо")) {
                Toggle(L.t("Сроки и напоминания", "Мӯҳлатҳо ва ёдраскуниҳо"), isOn: Binding(get: { notifications }, set: setNotifications))
                if notifications {
                    Toggle(L.t("Сводка на утро, в 8:00", "Хулосаи субҳ, соати 8:00"), isOn: $morningSummary)
                        .onChange(of: morningSummary) { _, _ in Notifications.reschedule(model.data) }
                }
            }

            Section(L.t("Данные", "Маълумот")) {
                NavigationLink(L.t("Резервные копии", "Нусхаҳои эҳтиётӣ")) { BackupView() }
                NavigationLink(L.t("Передать на новый телефон", "Гузаронидан ба телефони нав")) { SendDataView() }
                NavigationLink(L.t("Получить с другого телефона", "Гирифтан аз телефони дигар")) { ReceiveDataView() }
                NavigationLink(L.t("Корзина", "Сабад")) { TrashView() }
                InfoRow(title: L.t("Занято на телефоне", "Ҷойи ишғолшуда"),
                        value: ByteCountFormatter.string(fromByteCount: Int64(model.storageSize), countStyle: .file))
                Button(L.t("Удалить все данные", "Нест кардани ҳамаи маълумот"), role: .destructive) { confirmErase = true }
            }

            Section(L.t("О приложении", "Дар бораи барнома")) {
                InfoRow(title: L.appName, subtitle: L.slogan, value: "1.0")
                EmptyRow(text: L.t("Работает без интернета. Данные хранятся только на этом iPhone.", "Бе интернет кор мекунад. Маълумот танҳо дар ҳамин iPhone аст."))
                NavigationLink(L.t("О TARTIB", "Дар бораи TARTIB")) { AboutView() }
                NavigationLink(L.t("Лицензии", "Иҷозатномаҳо")) { LicensesView() }
            }
        }
        .confirmationDialog(L.t("Все записи, файлы и локальные снимки будут удалены без возврата.", "Ҳамаи сабтҳо, файлҳо ва нусхаҳои маҳаллӣ бебозгашт нест мешаванд."),
                            isPresented: $confirmErase, titleVisibility: .visible) {
            Button(L.t("Удалить всё", "Ҳамаро нест кардан"), role: .destructive) {
                Task {
                    if !AppLock.enabled || !AppLock.isAvailable { model.eraseEverything() }
                    else if await AppLock.authenticate() { model.eraseEverything() }
                }
            }
        }
    }

    /// Turning protection off needs the same proof as opening the app.
    private func setLock(_ on: Bool) {
        Task {
            if !on, AppLock.isAvailable, !(await AppLock.authenticate()) { return }
            AppLock.enabled = on
            lockEnabled = on
        }
    }

    private func setNotifications(_ on: Bool) {
        Task {
            let allowed = on ? await Notifications.request() : false
            notifications = on && allowed
            if on && !allowed {
                model.errorMessage = L.t("Разрешите уведомления в Настройках iPhone.", "Огоҳиномаҳоро дар Танзимоти iPhone иҷозат диҳед.")
            }
            Notifications.reschedule(model.data)
        }
    }
}

struct AboutView: View {
    var body: some View {
        ScreenList(title: L.t("О TARTIB", "Дар бораи TARTIB")) {
            Section {
                InfoRow(title: L.appName, subtitle: L.slogan)
            }
            Section(L.t("Для чего приложение", "Барнома барои чӣ аст")) {
                Text(L.t("""
                TARTIB — личное приложение, чтобы навести порядок в работе и жизни. В одном месте:
                • план дня и задачи;
                • проекты и сроки;
                • клиенты и история работы с ними;
                • контент-план и идеи;
                • доходы, расходы и долги;
                • календарь и напоминания.

                Приложение работает без интернета.
                """, """
                TARTIB барномаи шахсӣ барои ба тартиб овардани кор ва зиндагӣ аст. Дар як ҷой:
                • нақшаи рӯз ва вазифаҳо;
                • лоиҳаҳо ва мӯҳлатҳо;
                • муштариён ва таърихи кор бо онҳо;
                • нақшаи контент ва идеяҳо;
                • даромад, хароҷот ва қарзҳо;
                • тақвим ва ёдраскуниҳо.

                Барнома бе интернет кор мекунад.
                """))
            }
            Section(L.t("Кем создано", "Аз тарафи кӣ сохта шудааст")) {
                InfoRow(title: L.t("Автор", "Муаллиф"), value: "Санҷарбек Баротов")
            }
            Section(L.t("Какие данные хранятся", "Кадом маълумотро нигоҳ медорад")) {
                Text(L.t("""
                Только то, что вы вводите сами:
                • задачи, проекты, идеи и контент;
                • имена, телефоны, адреса и другие контакты клиентов;
                • суммы и финансовые операции;
                • файлы, фото и голосовые записи, которые вы добавляете.
                """, """
                Танҳо он чизеро, ки худатон ворид мекунед:
                • вазифаҳо, лоиҳаҳо, идеяҳо ва контент;
                • ном, телефон, суроға ва дигар тамоси муштариён;
                • маблағҳо ва амалиётҳои молиявӣ;
                • файлҳо, аксҳо ва сабти овозе, ки илова мекунед.
                """))
            }
            Section(L.t("Где находятся данные", "Маълумот дар куҷост")) {
                Text(L.t("Все данные сохраняются в вашем телефоне. Создатель приложения не имеет к ним доступа.",
                         "Ҳамаи маълумот дар телефони шумо сабт мешавад. Созандаи барнома ба маълумоти шумо дастрасӣ надорад."))
                    .font(.headline)
                Text(L.t("Только на вашем iPhone, в зашифрованной базе. TARTIB не отправляет их ни на какой сервер. В приложении нет аккаунта, рекламы и слежки.",
                         "Танҳо дар iPhone-и шумо, дар пойгоҳи рамзгузошташуда. TARTIB онро ба ягон сервер намефиристад, ҳисоб (аккаунт), реклама ва пайгирӣ надорад."))
            }
            Section(L.t("Интернет", "Интернет")) {
                Text(L.t("Только чтобы прочитать новости от создателя. Ваши данные не отправляются; сервер (GitHub) видит IP-адрес телефона.",
                         "Танҳо барои хондани навигариҳои созанда. Маълумоти шумо фиристода намешавад; сервер (GitHub) суроғаи IP-и телефонро мебинад."))
            }
            Section(L.t("Разрешения", "Иҷозатҳо")) {
                InfoRow(title: "Face ID", subtitle: L.t("Чтобы открыть приложение. Изображение лица приложению не передаётся.",
                                                       "Барои кушодани барнома. Тасвири рӯйи шумо ба барнома дода намешавад."))
                InfoRow(title: L.t("Микрофон", "Микрофон"), subtitle: L.t("Только во время записи голоса.", "Танҳо ҳангоми сабти овоз."))
                InfoRow(title: L.t("Распознавание речи", "Шинохти нутқ"), subtitle: L.t("Только на самом iPhone.", "Танҳо дар худи iPhone."))
                InfoRow(title: L.t("Уведомления", "Огоҳиномаҳо"), subtitle: L.t("Если вы сами их включите.", "Агар худатон фаъол кунед."))
                InfoRow(title: L.t("Локальная сеть", "Шабакаи маҳаллӣ"), subtitle: L.t("Только для передачи на ваш другой телефон, с вашего согласия.",
                                                                              "Танҳо барои гузаронидан ба телефони дигари шумо, бо розигии шумо."))
                InfoRow(title: L.t("Фото и файлы", "Аксҳо ва файлҳо"), subtitle: L.t("Только те, что вы выбираете.", "Танҳо онҳое, ки интихоб мекунед."))
            }
            Section(L.t("Внимание", "Диққат")) {
                Text(L.t("Если удалить приложение или потерять телефон, данные пропадут. Делайте резервную копию и не забывайте её пароль. Экспортированный CSV не шифруется.",
                         "Агар барномаро нест кунед ё телефон гум шавад, маълумот аз байн меравад. Нусхаи эҳтиётӣ созед ва пароли онро фаромӯш накунед. Файли CSV-и содиршуда рамзгузорӣ намешавад."))
            }
        }
    }
}

struct LicensesView: View {
    var body: some View {
        ScreenList(title: L.t("Лицензии", "Иҷозатномаҳо")) {
            Section("SQLCipher") {
                Text("""
                Copyright (c) 2008-2026, ZETETIC LLC. All rights reserved.

                Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met: redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer; redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution; neither the name of the ZETETIC LLC nor the names of its contributors may be used to endorse or promote products derived from this software without specific prior written permission.

                THIS SOFTWARE IS PROVIDED BY ZETETIC LLC "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES ARE DISCLAIMED. IN NO EVENT SHALL ZETETIC LLC BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES.
                """).font(.footnote)
            }
            Section("Fluent Emoji (3D)") {
                Text("""
                MIT License. Copyright (c) Microsoft Corporation. The illustrations were recoloured.

                Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
                """).font(.footnote)
            }
            Section("Quaternius") {
                Text("Animated Men, Animated Women (3D). CC0 1.0 Universal. quaternius.com").font(.footnote)
            }
            Section("GRDB.swift") {
                Text("""
                Copyright (C) 2015-2026 Gwendal Roué

                Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: the above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
                """).font(.footnote)
            }
        }
    }
}
