//
//  FamousStoreTests.swift
//  인생 맛집
//
//  검증된 식당 자료는 메인 밖에서 읽는다 — 지도 화면이 처음 뜰 때 5MB 를 메인에서 풀어 1초 넘게 멈췄다(2026.50.2).
//

import XCTest
@testable import RestaurantMap

final class FamousStoreTests: XCTestCase {

    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// 메인이 아닌 곳에서 앱에 실린 도시를 모두 읽는다. `readDisk` 가 메인 액터에 묶이면 이 시험은 빌드되지 않는다.
    func testReadsShippedCitiesOffTheMainThread() async {
        let disk = await Task.detached { [folder] in
            XCTAssertFalse(Thread.isMainThread)
            return FamousStore.readDisk(folder: folder!, stamps: [:], hidden: [])
        }.value
        XCTAssertFalse(disk.cities.isEmpty)
        XCTAssertFalse(disk.loaded.isEmpty)
        XCTAssertFalse(disk.picks.isEmpty)
    }

    /// 일부러 지운 도시는 앱에 실린 자료로 되살리지 않는다.
    func testSkipsHiddenCities() throws {
        let all = FamousStore.readDisk(folder: folder, stamps: [:], hidden: [])
        let hiddenSlug = try XCTUnwrap(all.cities.first?.slug)
        let disk = FamousStore.readDisk(folder: folder, stamps: [:], hidden: [hiddenSlug])
        XCTAssertNil(disk.loaded[hiddenSlug])
        XCTAssertEqual(disk.loaded.count, all.loaded.count - 1)
    }

    /// 지도 화면이 가게를 열 때 자료가 아직 없어도, 기다리면 앱에 실린 도시가 다 들어온다.
    @MainActor
    func testSharedStoreFillsAfterReady() async {
        let store = FamousStore.shared
        await store.ready()
        XCTAssertFalse(store.cities.isEmpty)
        XCTAssertFalse(store.places.isEmpty)
    }
}
