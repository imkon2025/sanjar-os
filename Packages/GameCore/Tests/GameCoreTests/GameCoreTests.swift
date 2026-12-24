import Foundation
import XCTest
@testable import GameCore

final class GameCoreTests: XCTestCase {
    func testEveryHeroStartsEqual() {
        XCTAssertEqual(Hero.allCases.count, 6)
        for hero in Hero.allCases {
            let state = GameState(hero: hero)
            XCTAssertEqual(state.money, 500)
            XCTAssertEqual(state.revenue, 0)
            XCTAssertEqual(state.skills.total, 10)
        }
    }

    func testTheFirstTwoMissionsPayFortyDollars() {
        var state = GameState(hero: .madina)
        XCTAssertEqual(state.use(.phone), .stepDone)
        XCTAssertEqual(state.use(.roomDoor), .stepDone)
        XCTAssertEqual(state.area, .street)
        XCTAssertEqual(state.use(.cafe), .missionDone(.newStage, money: 0))
        for spot in [Spot.cafe, .park, .shop, .bank] { XCTAssertEqual(state.use(spot), .stepDone) }
        XCTAssertEqual(state.use(.cafe), .missionDone(.firstMoney, money: 40))
        XCTAssertEqual(state.money, 540)
        XCTAssertEqual(state.revenue, 40)
        XCTAssertNil(state.mission)
    }

    func testFoodSleepAndRent() {
        var state = GameState(hero: .daler)
        state.energy = 20
        XCTAssertEqual(state.eat(), .ate)
        XCTAssertEqual(state.money, 494)
        XCTAssertEqual(state.energy, 55)
        for _ in 1..<7 { XCTAssertEqual(state.sleep(), .slept(rentPaid: 0)) }
        XCTAssertEqual(state.sleep(), .slept(rentPaid: 35))
        XCTAssertEqual(state.day, 8)
        XCTAssertEqual(state.profit, -41)
    }

    func testWallsAndBlocksStopTheCharacter() {
        let wall = World.move(from: Point(0, 0), dx: 100, dz: 0, in: .room)
        XCTAssertEqual(wall.x, 2.9, accuracy: 0.001)
        let desk = World.move(from: Point(2.2, -1.9), dx: 0, dz: -0.3, in: .room)
        XCTAssertEqual(desk.z, -1.9, accuracy: 0.001)
    }

    func testEverySpotCanBeReached() {
        for spot in Spot.allCases {
            XCTAssertLessThan(abs(spot.point.x), World.halfSize(spot.area))
            for block in World.blocks(spot.area) {
                XCTAssertFalse(block.contains(spot.point, margin: 0.3), "\(spot) is inside \(block.name)")
            }
            XCTAssertEqual(World.nearestSpot(to: spot.point, in: spot.area), spot)
        }
    }

    func testSaveSurvivesADamagedFile() throws {
        let store = SaveStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { store.delete() }
        var state = GameState(hero: .somon)
        try store.save(state)
        state.day = 3
        try store.save(state)
        XCTAssertEqual(store.load(), state)
        try Data("broken".utf8).write(to: store.directory.appendingPathComponent("save.json"))
        XCTAssertEqual(store.load()?.day, 1)
    }
}
