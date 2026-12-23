import XCTest

final class LaunchTests: XCTestCase {
    @MainActor
    func testTypingAQuestionShowsSearchWords() {
        let app = XCUIApplication()
        app.launch()

        let field = app.textFields["question"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("boil water")

        let terms = app.staticTexts["terms"]
        XCTAssertTrue(terms.waitForExistence(timeout: 5))
        XCTAssertEqual(terms.label, "boil, water")
    }
}
