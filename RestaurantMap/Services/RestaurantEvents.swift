//
//  RestaurantEvents.swift
//  인생 맛집
//
//  식당을 처음 담은 순간을 사용 통계에 남긴다 — 허브가 "받은 사람 중 몇이 실제로 써 봤나" 를 이것으로 센다.
//  어디서 담았는지(`restaurant_saved:<경로>`)도 함께 — 허브는 ":" 앞으로 묶어 세고 갈래는 따로 보인다.
//
//  ⚠️ 저장(save)이 성공한 뒤에만 부른다. 실패해서 걷어 낸 식당은 세지 않는다.
//

import LeeoKit

enum RestaurantEvents {

    enum Source: String {
        case manual, map, famous, share, friend, photos, google
    }

    /// 친구가 보낸 링크로 앱이 열렸다 — 공유가 사람을 데려오는지 본다. `fromClip` 은 앱 클립에서 보고 앱을 새로 받은 사람.
    static func friendLinkOpened(fromClip: Bool) {
        LeeoAnalyticsCenter.track(.custom(name: "friend_link_opened:\(fromClip ? "clip" : "app")", parameters: [:]))
    }

    static func saved(from source: Source) {
        LeeoAnalyticsCenter.track(.custom(name: "restaurant_saved:\(source.rawValue)", parameters: [:]))
        // 핵심 행동 — 허브 '새로 온 사람이 남나' 가 첫날 핵심 기능까지 간 사람을 이것으로 센다. 하루 한 번만 나간다.
        LeeoAnalyticsCenter.track(.coreAction("save"))
    }
}
