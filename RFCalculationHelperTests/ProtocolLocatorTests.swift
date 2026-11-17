import XCTest
@testable import RFCalculationHelper

final class ProtocolLocatorTests: XCTestCase {
    func testClauseHeadingWinsOverContentsEntry() {
        let pages = [
            """
            Contents
            6.2.1 UE maximum output power ........................ 28
            """,
            """
            Foreword
            Maximum output power requirements are described later.
            """,
            """
            Transmitter characteristics
            6.2.1 UE maximum output power
            The following Power Classes define the nominal maximum output power.
            """
        ]

        let location = ProtocolLocator.locate(
            pageTexts: pages,
            target: ProtocolLocationTarget(
                clause: "6.2.1",
                anchorText: "Maximum output power"
            )
        )

        XCTAssertEqual(
            location,
            ProtocolLocation(pageIndex: 2, strategy: .clause)
        )
    }

    func testClauseListUsesFirstAvailableHeading() {
        let pages = [
            "Introduction",
            "6.4.2 Modulation quality\nError vector magnitude requirements.",
            "6.5.2 Modulation quality\nAdditional requirements."
        ]

        let location = ProtocolLocator.locate(
            pageTexts: pages,
            target: ProtocolLocationTarget(clause: "6.4.2 / 6.5.2")
        )

        XCTAssertEqual(
            location,
            ProtocolLocation(pageIndex: 1, strategy: .clause)
        )
    }

    func testTableHeadingLocatesReviewedTablePage() {
        let pages = [
            "Contents\nTable 4.1-1 ........................ 10",
            "Table 4.1-1: MS maximum output power\nOutput power levels."
        ]

        let location = ProtocolLocator.locate(
            pageTexts: pages,
            target: ProtocolLocationTarget(table: "4.1-1")
        )

        XCTAssertEqual(
            location,
            ProtocolLocation(pageIndex: 1, strategy: .table)
        )
    }

    func testAnchorFallsBackWhenClauseHeadingIsUnavailable() {
        let pages = [
            "Reference sensitivity is described in this clause.",
            "Unrelated content"
        ]

        let location = ProtocolLocator.locate(
            pageTexts: pages,
            target: ProtocolLocationTarget(
                clause: "7.3",
                anchorText: "Reference sensitivity"
            )
        )

        XCTAssertEqual(
            location,
            ProtocolLocation(pageIndex: 0, strategy: .anchor)
        )
    }

    func testPageHintIsFinalFallback() {
        let location = ProtocolLocator.locate(
            pageTexts: ["Page 1", "Page 2", "Page 3"],
            target: ProtocolLocationTarget(pageIndexHint: 2)
        )

        XCTAssertEqual(
            location,
            ProtocolLocation(pageIndex: 2, strategy: .pageHint)
        )
    }

    func testMissingLocatorReturnsNil() {
        let location = ProtocolLocator.locate(
            pageTexts: ["Page 1", "Page 2"],
            target: ProtocolLocationTarget(
                clause: "6.2.1",
                anchorText: "Maximum output power"
            )
        )

        XCTAssertNil(location)
    }
}
