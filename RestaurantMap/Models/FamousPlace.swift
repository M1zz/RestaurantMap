//
//  FamousPlace.swift
//  인생 맛집
//
//  유명한 식당의 맛 — 공개된 평을 여러 곳 읽고 맛의 특징만 우리 말로 새로 쓴 것.
//  리뷰 원문은 담지 않고 출처 링크만 둔다. 도시마다 JSON 하나(`Resources/FamousPlaces/famous-<도시>.json`).
//
//  맛 지도의 같은 두 축(진하기 · 자극, 1~5)으로 매겨 두어, 내 입맛 점(`TastePoint.mine`)과 가까운 집부터 보여 준다.
//  ⚠️ 서버 없이 앱에 실린 자료다. 새 도시는 파일을 더하면 저절로 읽힌다.
//

import Foundation

struct FamousPlace: Codable, Identifiable, Hashable {
    /// 언어별 글. 지금 언어가 없으면 영어, 그것도 없으면 아무거나.
    struct Text: Codable, Hashable {
        var values: [String: String]
        init(from decoder: Decoder) throws { values = try decoder.singleValueContainer().decode([String: String].self) }
        func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(values) }
        var localized: String { FamousPlace.pick(values) ?? "" }
    }

    let id: String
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

    var taste: TastePoint { TastePoint(depth: depth, kick: kick) }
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

    private static func pick<Value>(_ values: [String: Value]) -> Value? {
        let code = Locale.current.language.languageCode?.identifier ?? "en"
        return values[code] ?? values["en"] ?? values.values.first
    }
}

enum FamousPlaces {
    private struct File: Decodable { let places: [FamousPlace] }

    /// 앱에 실린 모든 도시. 한 번만 읽는다.
    static let all: [FamousPlace] = {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil)?
            .filter { $0.lastPathComponent.hasPrefix("famous-") } ?? []
        return urls.flatMap { url -> [FamousPlace] in
            guard let data = try? Data(contentsOf: url), let file = try? JSONDecoder().decode(File.self, from: data) else { return [] }
            return file.places
        }
    }()

    /// 내 입맛과 가까운 집부터.
    static func nearest(to me: TastePoint) -> [FamousPlace] {
        all.sorted { $0.taste.distance(to: me) < $1.taste.distance(to: me) }
    }
}
