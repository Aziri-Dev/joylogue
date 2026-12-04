import XCTest

/// The M1 acceptance flow (plan §4 M1): search "Hades", add, Playing, progress to 100, complete,
/// rate 4.5 ("Masterpiece"), see it under Completed, remove it by swiping and through Edit.
nonisolated final class CoreLoopUITests: XCTestCase {
    @MainActor
    func testSaveTrackCompleteRate() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))

        // 1. Search "Hades"; quick-add Hades II for the Edit-mode removal later.
        tabBar.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Hades")
        let hadesRow = app.buttons["search.row.113112"]
        XCTAssertTrue(hadesRow.waitForExistence(timeout: 5), "Hades should be found")
        let addHadesII = app.buttons["search.row.228525.add"]
        XCTAssertTrue(addHadesII.waitForExistence(timeout: 5))
        addHadesII.tap()
        XCTAssertTrue(waitUntil { !addHadesII.exists }, "Quick add replaces Add with the status")

        // 2. Open Hades and save it.
        hadesRow.tap()
        let save = app.buttons["detail.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()

        // 3. Status → Playing.
        let statusMenu = app.buttons["detail.statusMenu"]
        XCTAssertTrue(statusMenu.waitForExistence(timeout: 5))
        XCTAssertEqual(statusMenu.value as? String, "Want to play")
        statusMenu.tap()
        let playing = app.buttons["Playing"].firstMatch
        XCTAssertTrue(playing.waitForExistence(timeout: 5))
        playing.tap()
        XCTAssertTrue(waitUntil { statusMenu.value as? String == "Playing" })

        // 4. Progress: drag the arc a quarter turn, then step to 100.
        let progressCard = app.element("detail.progress")
        progressCard.scrollIntoView(in: app)
        progressCard.tap()
        let arc = app.element("progress.arc")
        XCTAssertTrue(arc.waitForExistence(timeout: 5))
        let top = arc.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.07))
        let right = arc.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5))
        top.press(forDuration: 0.1, thenDragTo: right)
        XCTAssertTrue(waitUntil { (arc.value as? String) != "0 percent" }, "Dragging moves the arc")

        let increment = app.steppers["progress.stepper"].buttons.element(boundBy: 1)
        XCTAssertTrue(increment.exists)
        var taps = 0
        while app.alerts.count == 0, taps < 25 {
            increment.tap()
            taps += 1
        }

        // 5. "Mark as completed?" → "Rate it?" → Rating.
        let completeAlert = app.alerts["Mark as completed?"]
        XCTAssertTrue(completeAlert.waitForExistence(timeout: 5))
        XCTAssertEqual(arc.value as? String, "100 percent")
        completeAlert.buttons["Mark completed"].tap()
        let rateAlert = app.alerts["Game completed"]
        XCTAssertTrue(rateAlert.waitForExistence(timeout: 5))
        rateAlert.buttons["Rate game"].tap()

        // 6. Rate 4.5 = "Masterpiece".
        let control = app.element("rating.control")
        XCTAssertTrue(control.waitForExistence(timeout: 5))
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        XCTAssertTrue(waitUntil { (control.value as? String) == "4.5 of 5 stars, Masterpiece" },
                      "Value was \(String(describing: control.value))")
        app.buttons["rating.done"].tap()
        XCTAssertTrue(waitUntil { !control.exists })
        XCTAssertTrue(waitUntil { statusMenu.value as? String == "Completed" })

        // 7. It's under Completed in the Backlog.
        tabBar.buttons["Backlog"].tap()
        let completedCard = app.buttons["backlog.status.completed"]
        completedCard.scrollIntoView(in: app)
        completedCard.tap()
        let hadesItem = app.buttons["collection.item.113112"]
        XCTAssertTrue(hadesItem.waitForExistence(timeout: 5), "Hades is listed under Completed")

        // 8. Remove by swiping (Shelf view).
        app.buttons["collection.viewMenu"].tap()
        app.buttons["Shelf"].firstMatch.tap()
        XCTAssertTrue(hadesItem.waitForExistence(timeout: 5))
        hadesItem.swipeLeft()
        let swipeDelete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(swipeDelete.waitForExistence(timeout: 5), app.debugDescription)
        swipeDelete.tap()
        XCTAssertTrue(app.staticTexts["No games here yet"].waitForExistence(timeout: 5), app.debugDescription)

        // 9. Remove through Edit (All games, grid).
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let allGames = app.buttons["backlog.allGames"]
        XCTAssertTrue(allGames.waitForExistence(timeout: 5))
        allGames.tap()
        XCTAssertTrue(app.buttons["collection.item.228525"].waitForExistence(timeout: 5))
        app.buttons["collection.edit"].tap()
        let delete = app.buttons["collection.item.228525.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        XCTAssertTrue(app.staticTexts["No games here yet"].waitForExistence(timeout: 5))

        // The backlog is empty again.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Your backlog is empty"].waitForExistence(timeout: 5))
    }
}
