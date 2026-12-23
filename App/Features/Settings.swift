import TartibData
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("language") private var language = "tg"
    @AppStorage("name") private var name = ""
    @AppStorage("notifications") private var notifications = false
    @State private var lockEnabled = AppLock.enabled
    @State private var confirmErase = false

    var body: some View {
        ScreenList(title: L.t("Настройки", "Танзимот")) {
            Section(L.t("Профиль", "Профил")) {
                TextField(L.t("Ваше имя", "Номи шумо"), text: $name)
                Picker(L.t("Язык", "Забон"), selection: $language) {
                    Text("Тоҷикӣ").tag("tg")
                    Text("Русский").tag("ru")
                }
                .pickerStyle(.segmented)
            }

            Section(L.t("Безопасность", "Амният")) {
                Toggle(L.t("Face ID или код-пароль", "Face ID ё рамзи телефон"), isOn: Binding(get: { lockEnabled }, set: setLock))
                if !AppLock.isAvailable {
                    EmptyRow(text: L.t("На iPhone не задан код-пароль, поэтому приложение не защищено.",
                                       "Дар iPhone рамз гузошта нашудааст, бинобар ин барнома ҳифз намешавад."))
                }
            }

            Section(L.t("Уведомления", "Огоҳиномаҳо")) {
                Toggle(L.t("Сроки и напоминания", "Мӯҳлатҳо ва ёдраскуниҳо"), isOn: Binding(get: { notifications }, set: setNotifications))
            }

            Section(L.t("Данные", "Маълумот")) {
                NavigationLink(L.t("Резервные копии", "Нусхаҳои эҳтиётӣ")) { BackupView() }
                NavigationLink(L.t("Корзина", "Сабад")) { TrashView() }
                InfoRow(title: L.t("Занято на телефоне", "Ҷойи ишғолшуда"),
                        value: ByteCountFormatter.string(fromByteCount: Int64(model.storageSize), countStyle: .file))
                Button(L.t("Удалить все данные", "Нест кардани ҳамаи маълумот"), role: .destructive) { confirmErase = true }
            }

            Section(L.t("О приложении", "Дар бораи барнома")) {
                InfoRow(title: L.appName, subtitle: L.slogan, value: "1.0")
                EmptyRow(text: L.t("Работает без интернета. Данные хранятся только на этом iPhone.", "Бе интернет кор мекунад. Маълумот танҳо дар ҳамин iPhone аст."))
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
            Section("GRDB.swift") {
                Text("""
                Copyright (C) 2015-2026 Gwendal Roué

                Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: the above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
                """).font(.footnote)
            }
        }
    }
}
