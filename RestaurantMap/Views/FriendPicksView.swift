//
//  FriendPicksView.swift
//  인생 맛집 · RestaurantMapClip
//
//  친구가 보낸 내 이름을 건 맛집 — 지도에 번호 핀, 아래에 순위 · 음식 종류 · 평균 점수.
//  누르면 Apple 지도에서 연다. 앱 클립의 첫 화면이고, 앱이 깔려 있으면 앱이 시트로 띄운다 (→ ClipInvite.swift).
//  앱 클립에 같이 들어가므로 저장소(SwiftData) · 사진을 쓰지 않는다.
//

import MapKit
import SwiftUI

struct FriendPicksView: View {
    let invite: ClipInvite

    var body: some View {
        List {
            Section {
                Map(initialPosition: .automatic) {
                    ForEach(Array(invite.places.enumerated()), id: \.element.id) { index, place in
                        Marker(place.name, monogram: Text(verbatim: "\(index + 1)"),
                               coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
                            .tint(Color.stamp)
                    }
                }
                .frame(height: 280)
                .listRowInsets(EdgeInsets())
                .accessibilityHidden(true)
            }
            Section {
                ForEach(Array(invite.places.enumerated()), id: \.element.id) { index, place in
                    Button { open(place) } label: { row(place, rank: index + 1) }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text("Apple 지도에서 열기"))
                }
            } header: {
                Label { Text(verbatim: kindTitle) } icon: { Image(systemName: kindSymbol) }
            }
        }
        .navigationTitle(invite.title.map { Text(verbatim: $0) } ?? Text("친구의 맛집"))
    }

    private func row(_ place: ClipInvite.Place, rank: Int) -> some View {
        HStack(spacing: 12) {
            Text(verbatim: "\(rank)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(rank <= 3 ? Color.stamp : Color.subInk, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: place.name).font(.headline)
                if !place.category.isEmpty {
                    Text(verbatim: place.category).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text("\(place.score)점")
                .font(.title3.weight(.bold).monospacedDigit())
            Image(systemName: "map").foregroundStyle(.secondary).accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var kindTitle: String {
        switch invite.kind {
        case "cafe": String(localized: "카페")
        case "dessert": String(localized: "디저트")
        default: String(localized: "식당")
        }
    }

    private var kindSymbol: String {
        switch invite.kind {
        case "cafe": "cup.and.saucer.fill"
        case "dessert": "birthday.cake.fill"
        default: "fork.knife"
        }
    }

    private func open(_ place: ClipInvite.Place) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)))
        item.name = place.name
        item.openInMaps()
    }
}
