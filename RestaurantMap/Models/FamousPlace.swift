//
//  FamousPlace.swift
//  인생 맛집
//
//  유명한 식당의 맛 — 공개된 평을 여러 곳 읽고 맛의 특징만 우리 말로 새로 쓴 것.
//  리뷰 원문은 담지 않고 출처 링크만 둔다.
//
//  맛 지도의 같은 두 축(진하기 · 자극, 1~5)으로 매겨 두어, 내 입맛 점(`TastePoint.mine`)과 가까운 집부터 보여 준다.
//
//  모든 도시가 앱에 실려 있다(`Resources/FamousPlaces/famous-<도시>.json`, 목록은 famous-index.json) — 처음부터,
//  연결이 없어도 다 보인다. 원본은 GitHub Pages(`docs/famous/`)이고 build_index.py 가 앱에 실을 사본을 함께 만든다.
//  앱은 원본 목록을 여섯 시간마다 보고 바뀐 도시 · 새 도시만 받아 덮는다(`FamousStore`).
//  자료를 만드는 법: scripts/famous-places/GUIDE.md
//

import Foundation
import CoreLocation
import Observation

struct FamousPlace: Codable, Identifiable, Hashable {
    /// 언어별 글. 지금 언어가 없으면 영어, 그것도 없으면 아무거나.
    struct Text: Codable, Hashable {
        var values: [String: String]
        init(from decoder: Decoder) throws { values = try decoder.singleValueContainer().decode([String: String].self) }
        func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(values) }
        var localized: String { FamousPlace.pick(values) ?? "" }
        /// 그 집 현지 언어를 쓰는 사람에게는 현지 표기, 아니면 영어(로마자) — 남의 나라 글자로 이름을 보이지 않는다.
        func display(localLanguage: String?) -> String {
            let me = FamousPlace.appLanguage
            if let localLanguage, localLanguage == me, let local = values[me] { return local }
            return values["en"] ?? localized
        }
    }

    let id: String
    /// 그 집 현지 언어(앱 로케일 코드: ko · ja · fr …).
    let language: String?
    let city: Text?
    let name: Text
    let cuisine: Text
    let symbol: String
    let address: String
    let latitude: Double?
    let longitude: Double?
    let family: String
    let depth: Double
    let kick: Double
    let axes: [String: Double]?
    let confidence: String
    let notes: [String: [String]]
    let signature: Text?
    let sources: [String]
    /// 출처의 맛 설명이 가장 칭찬하는 미식 기준(재료 · 조리 · 조화 · 개성). 뚜렷하지 않으면 nil.
    let eye: String?

    var taste: TastePoint { TastePoint(depth: depth, kick: kick) }
    /// 이 집이 맞는 미식가 (→ Taste.swift `Gourmand`).
    var gourmand: Gourmand {
        Gourmand(taste: taste, families: Set([tasteFamily].compactMap { $0 }), eye: eye.flatMap(GourmetCriterion.init(rawValue:)))
    }
    var displayName: String { name.display(localLanguage: language) }
    var cityName: String? { city?.localized }
    /// 같은 도시인지 가를 때 쓰는 이름.
    var cityKey: String { city?.values["en"] ?? id.components(separatedBy: "-").first ?? id }
    var localizedNotes: [String] { Self.pick(notes) ?? [] }
    var tasteFamily: TasteFamily? { TasteFamily(rawValue: family) }
    struct AxisValue: Hashable {
        let axis: TasteAxis
        let value: Double
    }

    /// 계열 축 중 매긴 것만, 계열이 정한 순서로.
    var familyAxes: [AxisValue] {
        (tasteFamily?.axes ?? []).compactMap { axis in axes?[axis.rawValue].map { AxisValue(axis: axis, value: $0) } }
    }
    var sourceURLs: [URL] { sources.compactMap(URL.init(string:)) }

    /// 대표 메뉴를 메뉴판에 넣을 꼴로 — "안동찜닭 (간장에 조린 닭과 당면)" 이면 괄호 앞이 이름, 괄호 안이 설명.
    var signatureMenu: (name: String, description: String)? {
        let text = (signature?.localized ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        for (open, close) in [("(", ")"), ("（", "）")] where text.hasSuffix(close) {
            guard let start = text.range(of: open, options: .backwards) else { continue }
            let name = text[..<start.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            let description = text[start.upperBound..<text.index(before: text.endIndex)].trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { return (name, description) }
        }
        return (text, "")
    }

    /// 앱이 지금 보이는 언어(zh-Hans · pt-BR 처럼 앱 로케일 코드). 영국 영어는 영어로 친다.
    static let appLanguage: String = {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return code == "en-GB" ? "en" : code
    }()

    private static func pick<Value>(_ values: [String: Value]) -> Value? {
        let base = appLanguage.components(separatedBy: "-").first ?? appLanguage
        return values[appLanguage] ?? values[base] ?? values["en"] ?? values.values.first
    }
}

extension FamousPlace {
    /// 지도에 찍을 수 있는 좌표. 자료에 없거나 이상하면 nil — 그런 집은 목록에만 보인다.
    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        let c = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        return c.isMappable ? c : nil
    }
}

/// 첫 실행(온보딩)에서 보여 줄 몇 곳 — 앱에 실린 자료에서 고르므로 연결이 없어도 된다.
@MainActor
enum FamousPlaces {
    /// 가까운 집부터, 한 도시에서 하나씩. 내 언어권 도시를 먼저 세운다.
    static func nearest(to me: TastePoint, distinctCities count: Int) -> [FamousPlace] {
        let sorted = FamousStore.shared.nearest(to: me)
        let mine = sorted.filter { $0.language == FamousPlace.appLanguage }
        var seen = Set<String>()
        return (mine + sorted).filter { seen.insert($0.cityKey).inserted }.prefix(count).map { $0 }
    }
}

// MARK: - 필요할 때 불러오기

/// 자료가 있는 도시 하나 (index.json).
struct FamousCity: Codable, Identifiable, Hashable {
    let slug: String
    let name: FamousPlace.Text
    /// 나라 (ISO 3166 두 글자: KR · JP …).
    let country: String?
    let language: String?
    let count: Int
    let latitude: Double
    let longitude: Double
    /// 자료를 마지막으로 고친 날. 내려받은 것과 다르면 다시 받는다.
    let updated: String

    var id: String { slug }
    var displayName: String { name.localized }
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
}

/// 나라별 추천에 쓰는 한 곳 — 모든 도시의 식당을 맛 · 계열 · 보는 눈만 담아 가볍게 (picks.json).
/// 도시 파일을 다 받지 않고도 나라마다 나와 맞는 집을 고를 수 있다. 누르면 그 도시만 받아 자세히 연다.
struct FamousPick: Codable, Identifiable, Hashable {
    let id: String
    let city: String
    let country: String
    let language: String?
    let name: FamousPlace.Text
    let family: String
    let depth: Double
    let kick: Double
    let eye: String?

    var displayName: String { name.display(localLanguage: language) }
    var gourmand: Gourmand {
        Gourmand(taste: TastePoint(depth: depth, kick: kick), families: Set([TasteFamily(rawValue: family)].compactMap { $0 }),
                 eye: eye.flatMap(GourmetCriterion.init(rawValue:)))
    }
}

/// 한 나라에서 나와 맞는 집들.
struct CountryPicks: Identifiable {
    let country: String
    let picks: [FamousPick]
    var id: String { country }

    /// 그 나라 이름을 지금 언어로, 앞에 국기.
    var title: String {
        let flag = country.uppercased().unicodeScalars.compactMap { UnicodeScalar(127_397 + $0.value) }.map(String.init).joined()
        return "\(flag) \(Locale.current.localizedString(forRegionCode: country) ?? country)"
    }
}

/// 도시별 검증된 식당. 앱에 실린 자료로 시작하고, 원본이 바뀐 도시 · 새로 생긴 도시만 받아 기기에 둔다.
/// 도시 목록에서 끈 도시는 보이지 않는다(다시 켜면 돌아온다).
@MainActor
@Observable
final class FamousStore {
    static let shared = FamousStore()

    /// 자료가 있는 도시들. 한 번도 못 받았으면 비어 있다.
    private(set) var cities: [FamousCity] = []
    /// 불러온 도시의 식당 (도시 슬러그 → 식당).
    private(set) var loaded: [String: [FamousPlace]] = [:]
    private(set) var loading: Set<String> = []
    /// 불러온 모든 식당.
    private(set) var places: [FamousPlace] = []
    /// 모든 도시의 식당, 가볍게 — 나라별 추천용 (picks.json).
    private(set) var picks: [FamousPick] = []

    private static let base = URL(string: "https://m1zz.github.io/RestaurantMap/famous/")!
    /// 도시 한가운데에서 이 거리 안이면 그 도시로 친다.
    private static let reach: CLLocationDistance = 60_000
    private static let stampsKey = "famous.loadedStamps"
    private static let hiddenKey = "famous.hiddenCities"
    private static let indexCheckedKey = "famous.indexChecked"

    private struct Index: Codable { let cities: [FamousCity] }
    private struct Picks: Codable { let places: [FamousPick] }
    private struct File: Decodable { let places: [FamousPlace] }

    private let folder: URL
    /// 도시 슬러그 → 내려받은 자료의 날짜.
    private var stamps: [String: String]
    private var failed: Set<String> = []
    /// 일부러 지운 도시 — 직접 다시 고르기 전에는 저절로 받지 않는다.
    private var hidden: Set<String>

    /// 기기의 자료를 읽어 들이는 일. 받기 · 고르기는 이것이 끝난 뒤에 한다(`ready()`).
    private var restoring: Task<Void, Never>?

    /// 가볍게만 연다. 도시 자료(앱에 실린 것만 5MB)는 `restore()` 가 메인 밖에서 읽는다 —
    /// 여기서 읽으면 지도 화면이 처음 뜰 때 메인이 1초 넘게 멈췄다(2026.50.2 멈춤 진단, `MapView.body` → `FamousStore.init`).
    private init() {
        let support = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        folder = support.appendingPathComponent("FamousPlaces", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        stamps = UserDefaults.standard.dictionary(forKey: Self.stampsKey) as? [String: String] ?? [:]
        hidden = Set(UserDefaults.standard.stringArray(forKey: Self.hiddenKey) ?? [])
        restoring = Task { await self.restore() }
    }

    /// 기기에 있는 자료를 다 읽을 때까지 기다린다. 목록 받기 · 도시 받기가 그 위에서 돈다.
    func ready() async { await restoring?.value }

    private func restore() async {
        let disk = await Task.detached(priority: .userInitiated) { [folder, stamps, hidden] in
            Self.readDisk(folder: folder, stamps: stamps, hidden: hidden)
        }.value
        if cities.isEmpty { cities = disk.cities }
        if picks.isEmpty { picks = disk.picks }
        // 읽는 사이에 지운 도시(`unload`)는 되살리지 않는다.
        for (slug, cityPlaces) in disk.loaded where loaded[slug] == nil && !hidden.contains(slug) {
            loaded[slug] = cityPlaces
            if stamps[slug] == nil { stamps[slug] = disk.stamps[slug] }
        }
        places = loaded.values.flatMap { $0 }
    }

    /// 기기에서 읽은 자료.
    struct Disk {
        var cities: [FamousCity] = []
        var loaded: [String: [FamousPlace]] = [:]
        var stamps: [String: String] = [:]
        var picks: [FamousPick] = []
    }

    /// 받아 둔 것이 먼저, 없으면 앱에 실린 것. 메인 밖에서 부른다 — 그래서 `nonisolated`.
    nonisolated static func readDisk(folder: URL, stamps: [String: String], hidden: Set<String>) -> Disk {
        func file(_ name: String) -> URL { folder.appendingPathComponent("\(name).json") }
        var disk = Disk(stamps: stamps)
        let shipped = Self.shipped("index").flatMap { try? JSONDecoder().decode(Index.self, from: $0) }?.cities ?? []
        if let data = try? Data(contentsOf: file("index")), let index = try? JSONDecoder().decode(Index.self, from: data) {
            disk.cities = index.cities
        } else {
            disk.cities = shipped
        }
        for slug in stamps.keys {
            if let data = try? Data(contentsOf: file(slug)), let decoded = try? JSONDecoder().decode(File.self, from: data) {
                disk.loaded[slug] = decoded.places
            }
        }
        for city in shipped where disk.loaded[city.slug] == nil && !hidden.contains(city.slug) {
            if let data = Self.shipped(city.slug), let decoded = try? JSONDecoder().decode(File.self, from: data) {
                disk.loaded[city.slug] = decoded.places
                disk.stamps[city.slug] = city.updated
            }
        }
        if let data = (try? Data(contentsOf: file("picks"))) ?? Self.shipped("picks"),
           let decoded = try? JSONDecoder().decode(Picks.self, from: data) {
            disk.picks = decoded.places
        }
        return disk
    }

    /// 앱에 실린 자료 (`Resources/FamousPlaces/famous-<이름>.json`).
    private nonisolated static func shipped(_ name: String) -> Data? {
        Bundle.main.url(forResource: "famous-\(name)", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
    }

    private func file(_ name: String) -> URL { folder.appendingPathComponent("\(name).json") }

    func isLoaded(_ city: FamousCity) -> Bool { loaded[city.slug] != nil }

    /// 내 입맛과 가까운 집부터 — 불러온 도시 안에서.
    /// `skipping` — 안 갈 곳으로 표시한 집의 이름.
    func nearest(to me: TastePoint, skipping avoided: Set<String> = []) -> [FamousPlace] {
        places.filter { !avoided.contains($0.displayName) }.sorted { $0.taste.distance(to: me) < $1.taste.distance(to: me) }
    }

    /// 나라마다 나와 가장 맞는 집 몇 곳. 내 나라를 먼저, 그다음은 가장 잘 맞는 집이 있는 나라부터.
    func countryPicks(for me: Gourmand, perCountry: Int = 3, skipping avoided: Set<String> = []) -> [CountryPicks] {
        let home = Locale.current.region?.identifier
        return Dictionary(grouping: picks.filter { !avoided.contains($0.displayName) }, by: \.country)
            .map { country, picks in
                CountryPicks(country: country,
                             picks: Array(picks.sorted { me.distance(to: $0.gourmand) < me.distance(to: $1.gourmand) }.prefix(perCountry)))
            }
            .sorted { a, b in
                if (a.country == home) != (b.country == home) { return a.country == home }
                let da = a.picks.first.map { me.distance(to: $0.gourmand) } ?? .infinity
                let db = b.picks.first.map { me.distance(to: $0.gourmand) } ?? .infinity
                return da < db
            }
    }

    /// 추천에서 고른 집을 자세히 — 그 도시가 아직 없으면 받아 온다.
    func place(for pick: FamousPick) async -> FamousPlace? {
        await ready()
        if loaded[pick.city] == nil, let city = cities.first(where: { $0.slug == pick.city }) {
            await load(city)
        }
        return loaded[pick.city]?.first { $0.id == pick.id }
    }

    /// 도시 목록을 새로 받는다(여섯 시간에 한 번). 이미 불러온 도시의 자료가 바뀌었으면 다시 받는다.
    func refreshIndex(force: Bool = false) async {
        await ready()
        let checked = UserDefaults.standard.double(forKey: Self.indexCheckedKey)
        if !force, !cities.isEmpty, Date().timeIntervalSince1970 - checked < 6 * 3600 { return }
        guard let data = await fetch("index"), let index = try? JSONDecoder().decode(Index.self, from: data) else { return }
        try? data.write(to: file("index"), options: .atomic)
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.indexCheckedKey)
        cities = index.cities
        failed = []
        if let data = await fetch("picks"), let decoded = try? JSONDecoder().decode(Picks.self, from: data) {
            try? data.write(to: file("picks"), options: .atomic)
            picks = decoded.places
        }
        let slugs = Set(index.cities.map(\.slug))
        loaded = loaded.filter { slugs.contains($0.key) }
        places = loaded.values.flatMap { $0 }
        for city in index.cities where !hidden.contains(city.slug) && stamps[city.slug] != city.updated {
            await load(city)
        }
    }

    /// 이 자리들 가까이에 있는 도시를 불러온다. 이미 불러왔거나 방금 실패한 도시는 건너뛴다.
    func loadNear(_ coordinates: [CLLocationCoordinate2D]) async {
        let spots = coordinates.filter(\.isMappable).map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
        guard !spots.isEmpty else { return }
        await ready()
        if cities.isEmpty { await refreshIndex() }
        for city in cities where loaded[city.slug] == nil && !loading.contains(city.slug)
            && !failed.contains(city.slug) && !hidden.contains(city.slug) {
            let center = city.location
            if spots.contains(where: { $0.distance(from: center) <= Self.reach }) {
                await load(city)
            }
        }
    }

    /// 한 도시를 내려받아 기기에 둔다. 됐으면 true.
    @discardableResult
    func load(_ city: FamousCity) async -> Bool {
        await ready()
        guard !loading.contains(city.slug) else { return false }
        loading.insert(city.slug)
        defer { loading.remove(city.slug) }
        if let data = await fetch(city.slug), let decoded = try? JSONDecoder().decode(File.self, from: data) {
            try? data.write(to: file(city.slug), options: .atomic)
            loaded[city.slug] = decoded.places
            stamps[city.slug] = city.updated
        } else if let data = Self.shipped(city.slug), let decoded = try? JSONDecoder().decode(File.self, from: data) {
            // 연결이 없으면 앱에 실린 것으로 — 날짜를 비워 두어 다음에 새것을 받게 한다
            loaded[city.slug] = decoded.places
            stamps[city.slug] = ""
        } else {
            failed.insert(city.slug)
            return false
        }
        hidden.remove(city.slug)
        save()
        return true
    }

    /// 불러온 도시를 기기에서 지운다.
    func unload(_ city: FamousCity) {
        loaded[city.slug] = nil
        stamps[city.slug] = nil
        hidden.insert(city.slug)
        try? FileManager.default.removeItem(at: file(city.slug))
        save()
    }

    private func save() {
        places = loaded.values.flatMap { $0 }
        UserDefaults.standard.set(stamps, forKey: Self.stampsKey)
        UserDefaults.standard.set(Array(hidden), forKey: Self.hiddenKey)
    }

    private func fetch(_ name: String) async -> Data? {
        var request = URLRequest(url: Self.base.appendingPathComponent("\(name).json"))
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
}
