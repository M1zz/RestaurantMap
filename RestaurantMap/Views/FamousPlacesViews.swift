//
//  FamousPlacesViews.swift
//  인생 맛집
//
//  입맛이 비슷한 유명 식당 — 취향 탭에서 내 입맛 점과 가까운 집부터 (→ Models/FamousPlace.swift).
//  눌러서 맛의 특징 · 출처를 보고, 마음에 들면 '가볼 곳'에 담는다.
//

import SwiftUI
import SwiftData
import MapKit

/// 취향 탭의 한 칸: 가까운 다섯 곳과 '모두 보기'.
struct FamousPlacesSection: View {
    /// 나의 입맛. 모르면 맛을 적는 법을 한 줄로 말한다.
    let me: TastePoint?
    @State private var opened: FamousPlace?

    var body: some View {
        if !FamousPlaces.all.isEmpty {
            Section {
                if let me {
                    ForEach(FamousPlaces.nearest(to: me).prefix(5)) { place in
                        Button { opened = place } label: { FamousPlaceRow(place: place) }
                            .buttonStyle(.plain)
                    }
                    NavigationLink("모두 보기") { FamousPlacesList(me: me) }
                } else {
                    Text("방문할 때 진하기와 자극을 적거나 '내가 생각하는 나'를 찍으면, 입맛이 비슷한 유명 식당을 보여 줘요.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("입맛이 비슷한 유명 식당", comment: "Section: famous restaurants whose taste is close to mine")
            } footer: {
                Text("공개된 평을 여러 곳 읽고 맛의 특징만 새로 정리했어요.", comment: "Footer: how famous restaurant notes were made")
            }
            .sheet(item: $opened) { FamousPlaceSheet(place: $0) }
        }
    }
}

/// 가까운 순서의 전체 목록.
struct FamousPlacesList: View {
    let me: TastePoint
    @State private var opened: FamousPlace?

    var body: some View {
        List(FamousPlaces.nearest(to: me)) { place in
            Button { opened = place } label: { FamousPlaceRow(place: place) }
                .buttonStyle(.plain)
        }
        .navigationTitle(Text("입맛이 비슷한 유명 식당"))
        .sheet(item: $opened) { FamousPlaceSheet(place: $0) }
    }
}

struct FamousPlaceRow: View {
    let place: FamousPlace

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: place.symbol)
                .font(.title3)
                .foregroundStyle(.stampText)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: place.displayName).font(.subheadline.weight(.semibold))
                Text(verbatim: [place.cuisine.localized, place.cityName].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                if let first = place.localizedNotes.first {
                    Text(verbatim: first).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 한 곳 — 맛의 특징 · 축 · 출처 · 가볼 곳에 담기.
struct FamousPlaceSheet: View {
    let place: FamousPlace
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var restaurants: [Restaurant]
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: RestaurantFeature?
    @State private var notice: String?
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label { Text(verbatim: place.cuisine.localized) } icon: { Image(systemName: place.symbol) }
                    if let signature = place.signature {
                        LabeledContent("대표 메뉴") { Text(verbatim: signature.localized) }
                    }
                    Text(verbatim: place.address).font(.subheadline).foregroundStyle(.secondary)
                }

                Section("맛의 특징") {
                    ForEach(place.localizedNotes, id: \.self) { Text(verbatim: $0) }
                }

                Section("맛 지도") {
                    LabeledContent(TasteAxis.depth.title, value: TasteAxis.depth.describe(place.depth))
                    LabeledContent(TasteAxis.kick.title, value: TasteAxis.kick.describe(place.kick))
                    ForEach(place.familyAxes, id: \.axis) { item in
                        LabeledContent(item.axis.title, value: item.axis.describe(item.value))
                    }
                }

                Section {
                    ForEach(place.sourceURLs, id: \.self) { url in
                        Link(destination: url) { Text(verbatim: url.host() ?? url.absoluteString) }
                    }
                } header: {
                    Text("출처")
                } footer: {
                    Text("공개된 평을 여러 곳 읽고 맛의 특징만 새로 정리했어요.", comment: "Footer: how famous restaurant notes were made")
                }
            }
            .navigationTitle(Text(verbatim: place.displayName))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("가볼 곳에 담기") { Task { await addToWishlist() } }
                        .disabled(isSaving)
                }
            }
            .alert(Text(verbatim: notice ?? ""), isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("확인", role: .cancel) {}
            }
            .paywall(for: $paywallFeature)
        }
    }

    /// 자료에 좌표가 없으면 이름과 주소로 지도에서 찾아 담는다. 못 찾으면 담지 않는다(0,0 에 찍히면 안 된다).
    private func addToWishlist() async {
        let name = place.displayName
        guard !restaurants.contains(where: { !$0.isGone && $0.name == name }) else {
            notice = String(localized: "이미 내 목록에 있는 가게예요.")
            return
        }
        guard purchases.canAddRestaurant(having: restaurants.filter { !$0.isGone }.count) else {
            paywallFeature = .restaurants
            return
        }
        isSaving = true
        defer { isSaving = false }
        guard let coordinate = await coordinate() else {
            notice = String(localized: "지도에서 이 가게를 찾지 못했어요.")
            return
        }
        let restaurant = Restaurant(name: name, address: place.address,
                                    latitude: coordinate.latitude, longitude: coordinate.longitude,
                                    categoryIcon: place.symbol, listType: .wishlist)
        modelContext.insert(restaurant)
        do {
            try modelContext.save()
            RestaurantEvents.saved(from: .famous)
            notice = String(localized: "가볼 곳에 담았어요.")
        } catch {
            modelContext.delete(restaurant)
            notice = String(localized: "저장하지 못했어요")
        }
    }

    private func coordinate() async -> CLLocationCoordinate2D? {
        if let latitude = place.latitude, let longitude = place.longitude {
            let known = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            if known.isMappable { return known }
        }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "\(place.name.values[place.language ?? "en"] ?? place.displayName) \(place.address)"
        let item = try? await MKLocalSearch(request: request).start().mapItems.first
        return item?.placemark.coordinate
    }
}
