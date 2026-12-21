//
//  VisitStamp.swift
//  인생 맛집
//
//  이 앱에서 식당은 **도장**으로 남는다. 붉은색은 인주(내가 보증한 것), 노란 별은 인생 맛집이다.
//  지도 핀 · 도장첩 줄 · 식당 자세히가 모두 이 도장 하나를 쓴다.
//
//   · 인생 맛집    간장색 원 + 붉은 테 + 가운데 노란 별
//   · 다녀온 곳    카드색 원 + 붉은 테 + 다녀온 횟수 (한 번 간 집은 숫자 대신 체크 — 횟수는 다시 간 날부터 뜻이 있다)
//   · 가볼 곳      회색 테 + 책갈피
//
//  색은 에셋(Stamp · StampText · Star · StarText · Soy · Cream · Paper · Card · Chip · Ink · SubInk · StampRing)에 있고
//  기본 · 고대비 · 다크 · 다크 고대비 값을 따로 가진다.
//

import SwiftUI

struct VisitStamp: View {
    var days: Int
    var level: RegularLevel
    var isLapsed = false
    var isWishlist = false
    /// 안 갈 곳 — 다른 무엇보다 먼저, 흐린 ✕ 로.
    var isAvoided = false
    var size: CGFloat = 40

    private var isLifetime: Bool { level == .lifetime && !isLapsed && !isWishlist }

    var body: some View {
        ZStack {
            if isAvoided {
                Circle().fill(.card)
                Circle().strokeBorder(.subInk, lineWidth: max(size * 0.06, 1.5))
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.38, weight: .bold))
                    .foregroundStyle(.subInk)
            } else if isWishlist {
                Circle().fill(.card)
                Circle().strokeBorder(.stampRing, lineWidth: max(size * 0.08, 1.5))
                Image(systemName: "bookmark.fill")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.subInk)
            } else if isLifetime {
                Circle().fill(.soy)
                Circle().strokeBorder(.stamp, lineWidth: max(size * 0.09, 2))
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.44))
                    .foregroundStyle(.star)
            } else {
                Circle().fill(.card)
                Circle().strokeBorder(.stampText, lineWidth: max(size * 0.08, 2))
                if days <= 1 {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.4, weight: .heavy))
                        .foregroundStyle(.stampText)
                } else {
                    Text(verbatim: days > 99 ? "99+" : "\(days)")
                        .font(.system(size: size * (days > 99 ? 0.3 : days > 9 ? 0.38 : 0.46), weight: .heavy, design: .rounded))
                        .foregroundStyle(.stampText)
                }
            }
        }
        .frame(width: size, height: size)
        .opacity(isAvoided ? 0.55 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: label))
    }

    /// VoiceOver 가 읽는 말: "인생 맛집" · "3회" · "가본 곳"(한 번) · "가볼 곳".
    private var label: String {
        if isAvoided { return String(localized: "안 갈 곳", comment: "A place the user marked to never go again") }
        if isWishlist { return RestaurantListType.wishlist.displayName }
        if isLifetime { return RegularLevel.lifetime.title }
        if days <= 1 { return RegularLevel.none.title }
        return String(localized: "\(days)회")
    }
}

extension VisitStamp {
    init(restaurant: Restaurant, size: CGFloat = 40) {
        let regular = restaurant.regular
        self.init(days: regular.days, level: regular.level, isLapsed: regular.isLapsed,
                  isWishlist: restaurant.isWishlist, isAvoided: restaurant.isAvoided, size: size)
    }
}

/// 지금 화면(새 디자인을 켜지 않았을 때)의 도장: 나의 미슐랭에 오른 집은 오른쪽 위에 순위가 붙는다.
/// 새 디자인을 모두에게 내는 배포에서 지운다.
struct LegacyRankedStamp: View {
    let restaurant: Restaurant
    var rank: Int? = nil
    var size: CGFloat = 40

    var body: some View {
        VisitStamp(restaurant: restaurant, size: size)
            .accessibilityHidden(true)
            .overlay(alignment: .bottomLeading) { PlaceKindMark(kind: restaurant.placeKind, size: size) }
            .overlay(alignment: .topTrailing) {
                if let rank {
                    Text(verbatim: "\(rank)")
                        .font(.system(size: size * 0.3, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(width: size * 0.44, height: size * 0.44)
                        .background(.star, in: Circle())
                        .overlay(Circle().stroke(.background, lineWidth: 1.5))
                        .offset(x: size * 0.14, y: -size * 0.14)
                        .accessibilityHidden(true)
                }
            }
    }
}

/// 단골까지의 도장 칸 — 네 번이면 단골이라는 규칙(`Regular.regularDays`) 그대로. 옆 글이 같은 말을 하므로 그림으로만 둔다.
struct StampDots: View {
    var days: Int
    var total = Regular.regularDays
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: size * 0.35) {
            ForEach(0..<total, id: \.self) { index in
                InkDot(isOn: index < days, size: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 찍힌 도장 한 칸(붉은 원) 또는 빈 칸(회색 테).
struct InkDot: View {
    var isOn: Bool
    var size: CGFloat

    var body: some View {
        Group {
            if isOn {
                Circle().fill(.stamp)
            } else {
                Circle().strokeBorder(.stampRing, lineWidth: max(size * 0.1, 1.5))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 단추

/// 주요 단추 — 인주 바탕에 흰 글자. 다크에서도 같은 색이라 글자 대비가 깨지지 않는다.
struct StampButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(.stamp, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 작은 단추 — 옅은 칸 바탕에 글자색.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(.chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

extension ButtonStyle where Self == StampButtonStyle {
    static var stamp: StampButtonStyle { StampButtonStyle() }
}

extension ButtonStyle where Self == QuietButtonStyle {
    static var quiet: QuietButtonStyle { QuietButtonStyle() }
}

/// "오늘 다녀왔어요 · 도장 찍기" — 지도 카드와 식당 자세히가 같이 쓰는 주요 단추의 글.
struct StampTodayLabel: View {
    var body: some View {
        Text("오늘 다녀왔어요 · 도장 찍기", comment: "Primary button: log a visit today (adds a stamp)")
    }
}

// MARK: - 바탕

extension View {
    /// 묶음 사이를 좁게. 맥의 목록에는 이 설정이 없다.
    /// (`isOn` 이 거짓이면 그대로 — 새 디자인을 켜지 않은 지금 화면.)
    @ViewBuilder func compactSections(_ isOn: Bool = true) -> some View {
        #if os(macOS)
        self
        #else
        listSectionSpacing(isOn ? .compact : .default)
        #endif
    }

    /// 목록 · 폼의 바탕을 한지색으로. Vision Pro 는 창이 유리라 칠하지 않는다 — 칠하면 창이 불투명한 검은 판이 된다.
    @ViewBuilder func paperBackground() -> some View {
        #if os(visionOS)
        self
        #else
        scrollContentBackground(.hidden).background(Color.paper)
        #endif
    }

    /// 목록이 아닌 화면의 한지색 바탕. Vision Pro 에서는 유리 그대로.
    @ViewBuilder func paperPage() -> some View {
        #if os(visionOS)
        self
        #else
        background(Color.paper)
        #endif
    }
}

// MARK: - 줄바꿈하는 가로 줄

/// 도장판처럼, 한 줄에 다 안 들어가면 다음 줄로 넘긴다.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? rows.width, height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(subviews, width: bounds.width)
        for (index, point) in rows.points.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (points, widest, y + rowHeight)
    }
}

/// 카페 · 디저트 핀의 작은 표시(☕️ · 🍰) — 지도에서 식당과 한눈에 갈린다. 식당은 달지 않는다.
struct PlaceKindMark: View {
    let kind: PlaceKind
    var size: CGFloat = 40

    var body: some View {
        if kind != .meal {
            Text(verbatim: kind.emoji)
                .font(.system(size: size * 0.26))
                .frame(width: size * 0.42, height: size * 0.42)
                .background(.background, in: Circle())
                .overlay(Circle().stroke(.secondary.opacity(0.4), lineWidth: 0.5))
                .offset(x: -size * 0.12, y: size * 0.12)
                .accessibilityHidden(true)
        }
    }
}
