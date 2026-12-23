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

    private func open(_ section: String) {
        tab("Главная")
        // A tab keeps its pushed screen; tapping the selected tab again returns to its root.
        tab("Главная")
        let link = button(section)
        reveal(link)
        tap(link)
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
        see("Санҷарбек Баротов")

        app.terminate()
        app.launchArguments.append("-keep")
        app.launch()
        see("Санҷарбек Баротов")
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
        tap(button("Алишер"))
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
        open("Финансы")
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

        tab("Календарь")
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

        tab("AI")
        see("AI-помощник в разработке")
        XCTAssertFalse(app.textFields["question"].exists)
        shot("assistant")
    }

    func testLanguageAndEveryScreen() {
        for section in ["Клиенты", "Контент", "Идеи", "Финансы", "Поиск", "Настройки"] {
            open(section)
            XCTAssertTrue(app.navigationBars[section].waitForExistence(timeout: 5), section)
            back()
        }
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
}
