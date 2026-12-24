import XCTest

/// Drives the real app in the simulator, on a throwaway database.
final class AppUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-language", "ru"]
        app.launch()
    }

    // MARK: Helpers

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        if !element.waitForExistence(timeout: 5) { reveal(element) }
        XCTAssertTrue(element.exists, "missing \(element)", file: file, line: line)
        // Rows below the fold exist only after scrolling.
        var swipes = 0
        while !element.isHittable && swipes < 5 {
            app.swipeUp()
            swipes += 1
        }
        element.tap()
    }

    private func button(_ name: String) -> XCUIElement { app.buttons[name].firstMatch }

    /// Scrolls until a lazily built row appears.
    private func reveal(_ element: XCUIElement) {
        var swipes = 0
        while !element.exists && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
    }

    private func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        if !element.waitForExistence(timeout: 5) { reveal(element) }
        XCTAssertTrue(element.exists, "not on screen: \(text)", file: file, line: line)
    }

    private func type(_ text: String, into element: XCUIElement) {
        tap(element)
        element.typeText(text)
    }

    private func save() {
        tap(button("save"))
        XCTAssertTrue(app.buttons["save"].waitForNonExistence(timeout: 5))
    }

    private func tab(_ name: String) { tap(app.tabBars.buttons[name]) }

    /// Modules that are not on the tab bar are tiles of the fifth tab.
    private func open(_ section: String) {
        tab("Я")
        // A tab keeps its pushed screen; tapping the selected tab again returns to its root.
        tab("Я")
        tap(button(section == "Профиль" ? "profile" : "module-" + section))
    }

    private func back() { tap(app.navigationBars.buttons.element(boundBy: 0)) }

    private func shot(_ name: String) {
        let directory = URL(fileURLWithPath: "/tmp/tartib-shots")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: directory.appendingPathComponent("\(name).png"))
    }

    // MARK: Tests

    func testRegistrationHappensOnce() {
        app.terminate()
        app.launchArguments.append("-registration")
        app.launch()
        type("Санҷарбек Баротов", into: app.textFields["profileName"])
        tap(button("register"))
        see("Санҷарбек")

        app.terminate()
        app.launchArguments.append("-keep")
        app.launch()
        see("Санҷарбек")
        XCTAssertFalse(app.buttons["register"].exists)
        open("Профиль")
        XCTAssertTrue(app.images["QR"].waitForExistence(timeout: 5))
        shot("profile")
    }

    func testInvoiceBecomesAPDF() {
        open("Клиенты")
        tap(button("add"))
        type("Алишер", into: app.textFields["title"])
        save()
        tap(app.staticTexts["Алишер"].firstMatch)
        tap(button("invoice"))
        type("Монтаж", into: app.textFields["lineTitle"])
        type("250", into: app.textFields["amount"])
        tap(button("createInvoice"))
        XCTAssertTrue(app.buttons["shareInvoice"].waitForExistence(timeout: 5))
        shot("invoice")
    }

    func testNewsCanBeClosed() {
        app.terminate()
        app.launchEnvironment["news"] = "Санҷиши паём"
        app.launch()
        see("Санҷиши паём")
        shot("news")
        tap(button("Закрыть"))
        XCTAssertFalse(app.staticTexts["Санҷиши паём"].waitForExistence(timeout: 2))
    }

    func testTaskLifecycleAndPersistence() {
        tap(button("addTask"))
        type("Позвонить клиенту", into: app.textFields["title"])
        save()
        see("0 из 1 задач")
        tap(button("done-Позвонить клиенту"))
        see("1 из 1 задач")
        shot("today")

        app.terminate()
        app.launchArguments.append("-keep")
        app.launch()
        see("1 из 1 задач")
        see("Позвонить клиенту")
    }

    func testProjectWithStage() {
        tab("Проекты")
        tap(button("add"))
        type("Cambridge Academy", into: app.textFields["title"])
        save()
        tap(app.staticTexts["Cambridge Academy"].firstMatch)
        let addStage = button("addStage")
        reveal(addStage)
        tap(addStage)
        type("Сценарий", into: app.textFields["title"])
        save()
        tap(button("stage-Сценарий"))
        app.swipeDown()
        app.swipeDown()
        see("100%")
        shot("project")

        tap(button("edit"))
        let delete = button("delete")
        reveal(delete)
        tap(delete)
        tap(app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Удалить", "delete")).firstMatch)
        see("Проектов нет")

        open("Настройки")
        tap(button("Корзина"))
        see("Cambridge Academy")
        tap(button("Вернуть"))
        tab("Проекты")
        see("Cambridge Academy")
    }

    func testClientWithHistory() {
        open("Клиенты")
        tap(button("add"))
        type("Алишер Раҳимов", into: app.textFields["title"])
        save()
        tap(app.staticTexts["Алишер Раҳимов"].firstMatch)
        let add = button("addHistory")
        reveal(add)
        tap(add)
        type("Обсудили рекламу", into: app.textFields["title"])
        save()
        see("Обсудили рекламу")
    }

    func testFinance() {
        tab("Финансы")
        tap(button("add"))
        type("250,50", into: app.textFields["amount"])
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Расход")).firstMatch)
        tap(button("Доход"))
        save()
        XCTAssertTrue(app.staticTexts["profit"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["profit"].label, "250.50 TJS")
        shot("finance")
    }

    func testIdeaBecomesProject() {
        open("Идеи")
        tap(button("add"))
        type("Реклама для Coca-Cola", into: app.textFields["title"])
        save()
        tap(app.staticTexts["Реклама для Coca-Cola"].firstMatch)
        let convert = button("toProject")
        reveal(convert)
        tap(convert)
        tap(button("Создать"))
        tab("Проекты")
        see("Реклама для Coca-Cola")

        open("Поиск")
        type("coca", into: app.textFields["searchField"])
        see("Реклама для Coca-Cola")
    }

    func testContentAndCalendar() {
        open("Контент")
        tap(button("add"))
        type("Reel о курсах", into: app.textFields["title"])
        save()
        see("Reel о курсах")

        open("Календарь")
        tap(button("add"))
        type("Съёмка в студии", into: app.textFields["title"])
        save()
        see("Съёмка в студии")
        shot("calendar")
    }

    func testCaptureAndAssistant() {
        tab("Добавить")
        tap(button("captureExpense"))
        type("40", into: app.textFields["amount"])
        save()
        tap(button("captureMeeting"))
        tap(button("Отмена"))
        shot("capture")
        tap(button("closeCapture"))

        open("Ассистент")
        see("Чем помочь?")
        shot("assistant")
        type("добавь задачу Купить штатив", into: app.textFields["question"])
        tap(button("send"))
        tap(button("confirmProposal"))
        see("Задача создана.")
        tab("Сегодня")
        see("Купить штатив")
    }

    func testHabitIsMarkedAndKept() {
        open("Привычки")
        tap(button("add"))
        type("Чтение", into: app.textFields["title"])
        save()
        tap(button("habit-Чтение"))
        see("100%")
        see("1 дн.")
        shot("habits")

        app.terminate()
        app.launchArguments.append("-keep")
        app.launch()
        open("Привычки")
        see("100%")
    }

    func testLanguageAndEveryScreen() {
        shot("home-empty")
        for section in ["Клиенты", "Контент", "Календарь", "Идеи", "Привычки", "Ассистент", "Поиск", "Корзина", "Настройки"] {
            open(section)
            shot("module-" + section)
            back()
        }
        tab("Проекты")
        shot("projects-empty")
        tab("Финансы")
        shot("finance-empty")
        open("Настройки")
        shot("settings")
        see("Ҳама чиз дар ҷояш")
        app.swipeDown()
        app.swipeDown()
        app.swipeDown()
        tap(button("Получить с другого телефона"))
        XCTAssertTrue(app.staticTexts["transferCode"].waitForExistence(timeout: 5))
        shot("receive")
        back()
        tap(button("Резервные копии"))
        see("Забытый пароль восстановить нельзя")
        back()
        tap(button("О TARTIB"))
        see("Санҷарбек Баротов")
        shot("about")
        back()
        tap(button("Лицензии"))
        see("ZETETIC")

        // The same app in Tajik.
        app.terminate()
        app.launchArguments = ["-uitest", "-language", "tg"]
        app.launch()
        see("Нақша холист")
        shot("home-tg")
        tab("Лоиҳаҳо")
        see("Лоиҳа нест")
    }

    func testSnowAfterAbsenceCanBeCleared() {
        app.terminate()
        app.launchEnvironment["absent"] = "5"
        app.launch()
        XCTAssertTrue(app.buttons["clearSnow"].waitForExistence(timeout: 5))
        shot("snowed")
        tap(button("clearSnow"))
        XCTAssertTrue(app.buttons["clearSnow"].waitForNonExistence(timeout: 5))
        shot("after-snow")
    }

    func testBusinessLifeStartsAndKeepsProgress() {
        open("Профиль")
        tab("Я")
        tap(button("businessLife"))
        tap(button("newGame"))
        tap(button("hero-madina"))
        shot("game-heroes")
        tap(button("confirmHero"))
        XCTAssertTrue(app.staticTexts["gameMoney"].waitForExistence(timeout: 10))
        see("$500")
        shot("game-room")
        tap(button("leaveWorld"))
        see("Мадина")
        shot("game-menu")
        tap(button("gameMissions"))
        see("Новый этап")
        shot("game-missions")

        app.terminate()
        app.launchArguments.append("-keep")
        app.launch()
        tab("Я")
        tap(button("businessLife"))
        XCTAssertTrue(app.buttons["continueGame"].waitForExistence(timeout: 5))
    }

    /// Screens with data, for looking at the design.
    func testFilledScreens() {
        tap(button("addTask"))
        type("Сценарияи Cambridge", into: app.textFields["title"])
        save()
        tab("Проекты")
        tap(button("add"))
        type("Cambridge Academy", into: app.textFields["title"])
        save()
        shot("projects")
        open("Клиенты")
        tap(button("add"))
        type("Navorsoz", into: app.textFields["title"])
        save()
        shot("clients")
        tab("Финансы")
        tap(button("add"))
        type("2450", into: app.textFields["amount"])
        save()
        shot("finance-filled")
        open("Контент")
        tap(button("add"))
        type("Business Ideas", into: app.textFields["title"])
        save()
        shot("content")
        tab("Сегодня")
        shot("home")
    }
}
