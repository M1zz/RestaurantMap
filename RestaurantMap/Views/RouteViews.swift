//
//  RouteViews.swift
//  인생 맛집
//
//  순서대로 돌기 — 지도 ▸ 더 보기에서 켜고, 핀을 눌러 담는다 (→ MapView.route, RoutePlanner).
//  가본 곳 · 가볼 곳을 가리지 않고 담는다. 줄을 누르면 자세히가 열리고, 거기서 길찾기를 한다.
//

import SwiftUI
import CoreLocation

/// 담은 집의 핀 — 들를 차례 숫자.
struct RouteStopPin: View {
    let number: Int
    let name: String
    let onTap: () -> Void

    var body: some View {
        Text(verbatim: "\(number)")
            .font(.headline.monospacedDigit())
            .foregroundStyle(.cream)
            .frame(width: 36, height: 36)
            .background(.soy, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .accessibleTap(onTap)
            .accessibilityLabel(Text(verbatim: name))
            .accessibilityValue(Text("\(number)번째로 들러요", comment: "Route: this restaurant is the Nth stop"))
    }
}

/// 아래 카드: 들를 차례 · 가본 곳/가볼 곳 · 전체 거리. 비어 있으면 담는 법을 알려 준다.
struct RouteCard: View {
    let stops: [Restaurant]
    let start: CLLocationCoordinate2D?
    let onOpen: (Restaurant) -> Void
    let onRemove: (Restaurant) -> Void
    let onClose: () -> Void

    private var distance: String {
        let meters = RoutePlanner.length(of: Array(stops.indices), from: start, stops: stops.map(\.coordinate))
        return Measurement(value: meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("순서대로 돌기", comment: "Route card title: visit saved restaurants in the shortest order")
                        .font(.headline)
                        .foregroundStyle(.ink)
                    Group {
                        if stops.isEmpty {
                            Text("들를 식당을 지도에서 누르세요. 가본 곳도 가볼 곳도 담을 수 있어요.",
                                 comment: "Route card hint when no restaurant is added yet")
                        } else if stops.count >= RoutePlanner.maxStops {
                            Text("한 번에 \(RoutePlanner.maxStops)곳까지 담을 수 있어요",
                                 comment: "Route card: the route is full")
                        } else {
                            Text("\(stops.count)곳 · \(distance) · 가장 짧은 순서",
                                 comment: "Route card summary: number of stops, total straight-line distance")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.subInk)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.subInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("닫기"))
                .padding(.top, -8)
                .padding(.trailing, -8)
            }

            if !stops.isEmpty {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(stops.enumerated()), id: \.element.persistentModelID) { index, restaurant in
                            row(index + 1, restaurant)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 220)
            }
        }
        .padding(14)
        .background(.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 3)
    }

    private func row(_ number: Int, _ restaurant: Restaurant) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(verbatim: "\(number)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(.cream)
                    .frame(width: 26, height: 26)
                    .background(.soy, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: restaurant.name)
                        .font(.body)
                        .foregroundStyle(.ink)
                        .lineLimit(1)
                    Label(restaurant.listType.displayName, systemImage: restaurant.listType.icon)
                        .font(.caption)
                        .foregroundStyle(.subInk)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .accessibleTap { onOpen(restaurant) }
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("자세히 보고 길찾기", comment: "Route row hint: opens details where directions are"))

            Button { onRemove(restaurant) } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(.subInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("순서에서 빼기", comment: "Route row button: remove this restaurant from the route"))
        }
        .padding(.vertical, 2)
    }
}
