//
//  ShareInboxReceiver.swift
//  인생 맛집
//
//  공유 확장이 보관함에 넣어 둔 식당을 앱이 앞으로 나올 때 '가볼 곳' 에 넣는다 (→ SharedPlace.swift).
//  이미 저장한 집(→ SamePlace.swift)이면 새로 만들지 않고 링크만 붙인다.
//  무료 한도에 걸린 것은 보관함에 남겨 두고 이번 실행에 한 번 페이월을 띄운다 — 열고 돌아오면 마저 넣는다.
//

import SwiftUI
import SwiftData
import CoreLocation

extension View {
    /// 공유로 담은 식당을 받아 넣는다. 앱의 맨 바깥 화면에 붙인다.
    /// 친구가 보낸 맛집 시트도 여기서 띄운다 — 거기서 담은 곳은 시트를 닫을 때 같은 길로 들어온다.
    func shareInbox(friendPicks: Binding<ClipInvite?>) -> some View {
        modifier(ShareInboxReceiver(friendPicks: friendPicks))
    }
}

private struct ShareInboxReceiver: ViewModifier {
    @Binding var friendPicks: ClipInvite?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: RestaurantFeature?
    /// 한도에 걸렸다고 이번 실행에 이미 알렸는가 — 닫을 때마다 다시 띄우지 않는다
    @State private var askedToUpgrade = false

    func body(content: Content) -> some View {
        content
            .task { receive() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { receive() }
            }
            .sheet(item: $friendPicks, onDismiss: receive) { invite in
                FriendPicksSheet(invite: invite)
            }
            .sheet(item: $paywallFeature, onDismiss: receive) { feature in
                PaywallView(highlight: feature)
            }
    }

    private func receive() {
        let inbox = ShareInbox.items
        guard !inbox.isEmpty, paywallFeature == nil, friendPicks == nil else { return }
        var saved = (try? modelContext.fetch(FetchDescriptor<Restaurant>())) ?? []
        var count = saved.count
        var done: [SharedPlace] = []
        var sources: [RestaurantEvents.Source] = []
        for place in inbox {
            if let existing = saved.first(where: { $0.isSame(as: place) }) {
                if existing.sourceLink.isEmpty { existing.sourceLink = place.link }
            } else if purchases.canAddRestaurant(having: count) {
                let restaurant = Restaurant(shared: place)
                modelContext.insert(restaurant)
                saved.append(restaurant)
                count += 1
                sources.append(place.fromFriend == true ? .friend : .share)
            } else {
                continue
            }
            done.append(place)
        }

        modelContext.saveNow()
        for source in Set(sources) { RestaurantEvents.saved(from: source) }
        ShareInbox.remove(done)
        if done.count < inbox.count, !askedToUpgrade {
            askedToUpgrade = true
            paywallFeature = .restaurants
        }
    }
}

/// 친구가 보낸 맛집을 앱 안에서 보는 시트. 이미 가진 집은 담은 것으로 보인다.
private struct FriendPicksSheet: View {
    let invite: ClipInvite
    @Environment(\.dismiss) private var dismiss
    @Query private var restaurants: [Restaurant]

    var body: some View {
        NavigationStack {
            FriendPicksView(invite: invite, isMine: { place in
                ShareInbox.items.contains { $0.name == place.name && $0.latitude == place.latitude }
                    || restaurants.contains { $0.isSame(as: place.shared) }
            })
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        .platformSheet()
    }
}

private extension Restaurant {
    convenience init(shared place: SharedPlace) {
        // 카카오는 '음식점' · '카페' 를, Apple 지도는 장소 종류(MKPOICategory…)를 넘긴다
        let category = place.category.hasPrefix("MKPOICategory") ? POICategoryMapper.toKorean(place.category) : place.category
        self.init(
            name: place.name,
            address: place.address,
            latitude: place.latitude,
            longitude: place.longitude,
            category: category,
            phoneNumber: place.phone,
            categoryIcon: POICategoryMapper.toIcon(category),
            foodCategory: FoodCategoryRepository.guess(from: place.categoryHints + [category]),
            listType: .wishlist
        )
        sourceLink = place.link
    }

    func isSame(as place: SharedPlace) -> Bool {
        isSamePlace(name: place.name, address: place.address,
                    coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
    }
}
