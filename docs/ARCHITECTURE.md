# Архитектура

## Слои

    View → ViewModel → Service → Repository → Database (GRDB + SQLCipher) и зашифрованные файлы

- View не обращается к базе напрямую.
- Repository — единственное место с SQL.
- Сетевого кода в приложении нет. Внешние зависимости только GRDB и SQLCipher.

## Структура

    App/
      SanjarOSApp.swift        точка входа
      Shell/                   вкладки, список модулей, честные заглушки
      DesignSystem/            цвета, отступы, компоненты, каталог
      Services/                общие сервисы (сейчас только язык)
      Features/<Модуль>/       Views/ и ViewModels/
      Resources/               тексты ru и tg
    Packages/SanjarData/
      Sources/SanjarData/      Database/, Models/, Repositories/
      Tests/
    .github/workflows/ios.yml  сборка на macOS
    project.yml                описание Xcode-проекта (XcodeGen)

## Технологии

| Задача | Решение |
|---|---|
| Интерфейс | SwiftUI, iOS 17+ |
| База | SQLite через GRDB 7.12.1 |
| Шифрование базы | SQLCipher 4.22.0 |
| Шифрование файлов | CryptoKit (AES-GCM) |
| Ключи | Keychain, только это устройство |
| Вход | LocalAuthentication |

SQLCipher подключён через управляемый форк `sqlcipher/GRDB.swift`. Официальный GRDB для Swift Package Manager требует форка с правкой `Package.swift`. На 23.12.2026 каталог `GRDB/` в теге `v7.12.1` этого форка совпадает с тем же тегом `groue/GRDB.swift`. При обновлении сравнивать заново.

## Данные (этап 2)

- Файл `SANJAR_OS.sqlite` в Application Support, исключён из iCloud Backup.
- Ключ: 32 случайных байта, Keychain `ThisDeviceOnly`, доступ по Face ID или коду устройства.
- Каждая запись: `id` (UUID), `createdAt`, `updatedAt`, `deletedAt` (корзина).
- Деньги: целое число в минимальных единицах и код валюты (TJS, USD, RUB, EUR).
- Миграции только вперёд. Перед миграцией — копия базы.
- Связи: Client → Project → Task / ContentItem / Transaction; Idea → Task или Project; Task → CalendarEvent; Client → Transaction.
- Вложения: зашифрованные файлы, в базе только ссылки.

## Резервная копия (этап 2)

Один файл `.sanjarbackup`: база, вложения, манифест с версией схемы и контрольными суммами. Защищён паролем пользователя, так как ключ устройства не покидает iPhone. Восстановление: проверка во временной папке, затем замена с сохранением прежней базы для отката.

## AI (этап 5)

`LocalAIService` — протокол с реализациями «модель недоступна», Apple Foundation Models и при необходимости открытая модель. Поиск, статистика и план дня работают без AI. Изменения данных — только после подтверждения.
