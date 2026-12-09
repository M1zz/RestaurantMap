//
//  WelcomeView.swift
//  인생 맛집
//
//  처음 열었을 때 한 번 — 글로 읽히지 않고 **보고, 해 보며** 익힌다(클립키보드 · 두번알림과 같은 틀).
//
//  이 앱의 이야기: 식당에 다녀오면 맛을 적는다 → 자주 가는 곳이 나만의 맛집이 된다 →
//  적을수록 나의 미식 스타일이 보인다 → 나와 입맛이 비슷한 사람들의 식당을 만난다.
//
//   1. 보기    하얀 화면에서 가게 카드에 도장이 찍히고, 옆 맛 지도에 점이 모여 '나'가 서고, 그 곁에 다른 식당이 떠오른다.
//   2. 해 보기  맛 지도에서 내 입맛 자리를 누르면 그 근처의 **실제** 검증된 식당 세 곳이 바로 뜬다(`FamousPlaces`).
//
//  ⚠️ 보기는 장난감이다. 식당도 방문도 만들지 않는다.
//  ⚠️ 해 보기에서 누른 자리는 진짜로 남긴다 — 취향 탭의 '내가 생각하는 나'(`TasteProfile.selfDepth · selfKick`).
//     연습용 가짜를 만들었다가 지우면 아무것도 안 남고, 남겨 두면 그날부터 입맛이 비슷한 식당이 보인다.
//  ⚠️ 칭호 · 문턱은 진짜 규칙(`Regular`, `RegularLevel`)에서 읽는다. 여기서 새로 적지 않는다.
//  ⚠️ 장면이 끝나면 버튼을 내고 기다린다. 저절로 다음 장면으로 넘어가지 않는다.
//  ⚠️ 동작 줄이기를 켠 사람에게는 움직임 없이 마지막 장면과 문장을 바로 보여 준다.
//  ⚠️ 끝내면 onboarding_completed, 건너뛰면 onboarding_skipped — 허브 품질 탭의 온보딩이 이 둘을 센다.
//  ⚠️ 끝내면 바로 첫 기록으로 — 지도에서 다녀온 곳을 찾는 칸이 열린다(여정의 '다녀온 곳 기록하기' 와 같은 길).
//  ⚠️ 이미 기록이 있는 사람(업데이트 · iCloud 로 받은 새 기기)에게는 띄우지 않는다.
//

import SwiftUI
import SwiftData
import LeeoKit

struct WelcomeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var stage = Self.firstStage

    private enum Stage { case watch, practice }

    /// 확인 · 스크린샷용: 실행 인자 `-debug.welcomePractice YES` 면 해 보기 장에서 한 자리를 눌러 둔 채로 연다.
    private static var debugPractice: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "debug.welcomePractice")
        #else
        false
        #endif
    }
    private static var firstStage: Stage { debugPractice ? .practice : .watch }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("건너뛰기") { finish(skipped: true) }
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            switch stage {
            case .watch:
                WelcomeWatch { withAnimation(.easeInOut(duration: 0.4)) { stage = .practice } }
                    .transition(.opacity)
            case .practice:
                WelcomePractice(presetPick: Self.debugPractice) { finish(skipped: false) }
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .paperPage()
        .interactiveDismissDisabled()
    }

    private func finish(skipped: Bool) {
        LeeoAnalyticsCenter.track(.custom(name: skipped ? "onboarding_skipped" : "onboarding_completed", parameters: [:]))
        if !skipped { RestaurantRouter.shared.wantsSearch = true }
        dismiss()
    }
}

// MARK: - 1. 보기

/// 네 장면: 맛을 적는다 → 단골이 된다 → 내 입맛이 선다 → 비슷한 식당이 떠오른다.
private struct WelcomeWatch: View {
    let onNext: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let lines: [LocalizedStringKey] = [
        "식당에 다녀오면 맛을 적어요",
        "자주 가는 곳이 나만의 맛집이 돼요",
        "적을수록 나의 미식 스타일이 보여요",
        "나와 입맛이 비슷한 사람들의 식당을 만나요",
    ]
    /// 내가 적은 맛들 — 진하고 조금 자극적인 쪽에 모인다.
    private static let myDots = [TastePoint(depth: 3.8, kick: 3.4), TastePoint(depth: 4.2, kick: 3.0),
                                 TastePoint(depth: 3.5, kick: 3.9), TastePoint(depth: 4.4, kick: 3.6),
                                 TastePoint(depth: 3.9, kick: 2.8)]
    /// 입맛이 비슷한 사람들의 식당 — 내 곁에 떠오른다.
    private static let others = [TastePoint(depth: 3.3, kick: 3.0), TastePoint(depth: 4.6, kick: 4.1),
                                 TastePoint(depth: 4.1, kick: 4.3)]
    private static let visitDates: [Date] = (0..<Regular.regularDays).map {
        Calendar.current.date(byAdding: .day, value: -21 + $0 * 7, to: Date()) ?? Date()
    }

    @State private var scene: Int?
    @State private var stamped = 0
    @State private var dots = 0
    @State private var showsMe = false
    @State private var showsOthers = false
    @State private var done = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            ZStack {
                if let scene {
                    Text(Self.lines[scene])
                        .id(scene)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .font(.title2.bold())
            .multilineTextAlignment(.center)
            .frame(minHeight: 72)
            .padding(.horizontal, 24)

            ToyRestaurantCard(dates: Array(Self.visitDates.prefix(stamped)), slots: Regular.regularDays)
                .padding(.horizontal, 24)

            ToyTasteMap(dots: Array(Self.myDots.prefix(dots)),
                        me: showsMe ? Self.center : nil,
                        others: showsOthers ? Self.others : [])
                .frame(maxWidth: 260, maxHeight: 260)
                .aspectRatio(1, contentMode: .fit)
                .padding(.horizontal, 24)
            Spacer(minLength: 0)

            Button(action: onNext) {
                Text("다음").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.stamp)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .opacity(done ? 1 : 0)
            .disabled(!done)
        }
        .task { await play() }
    }

    private static var center: TastePoint {
        TastePoint(depth: myDots.map(\.depth).reduce(0, +) / Double(myDots.count),
                   kick: myDots.map(\.kick).reduce(0, +) / Double(myDots.count))
    }

    private func play() async {
        if reduceMotion {
            scene = Self.lines.count - 1
            stamped = Regular.regularDays; dots = Self.myDots.count; showsMe = true; showsOthers = true; done = true
            return
        }
        let pop = Animation.spring(response: 0.35, dampingFraction: 0.55)
        func say(_ index: Int) async {
            withAnimation(.easeOut(duration: 0.35)) { scene = index }
            try? await Task.sleep(for: .seconds(1.0))
        }
        func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

        // 1. 다녀오면 맛을 적는다 — 도장 하나, 맛 지도에 점 하나.
        await say(0)
        withAnimation(pop) { stamped = 1 }
        await pause(0.5)
        withAnimation(pop) { dots = 1 }
        await pause(1.4)
        // 2. 자주 가면 단골 — 도장이 네 개까지, 점도 함께.
        await say(1)
        while stamped < Regular.regularDays {
            withAnimation(pop) { stamped += 1; dots = min(dots + 1, Self.myDots.count) }
            await pause(0.6)
        }
        await pause(1.0)
        // 3. 점이 모여 내가 선다.
        await say(2)
        withAnimation(pop) { dots = Self.myDots.count }
        await pause(0.6)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { showsMe = true }
        await pause(1.4)
        // 4. 내 곁에 비슷한 입맛의 식당이 떠오른다.
        await say(3)
        withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) { showsOthers = true }
        await pause(1.2)
        if Task.isCancelled { return }
        withAnimation { done = true }
    }
}

// MARK: - 2. 해 보기

/// 맛 지도에서 내 입맛 자리를 누르면 근처의 실제 검증된 식당이 뜬다. 누른 자리는 '내가 생각하는 나'로 남긴다.
private struct WelcomePractice: View {
    var presetPick = false
    let onFinish: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [TasteProfile]
    @State private var me: TastePoint?
    /// 누른 자리 근처의 세 곳 — 도시가 겹치지 않게.
    @State private var matches: [FamousPlace] = []
    /// 지도에 떠오른 점 수. 하나씩 톡톡 떠오르고, 아래 목록도 같은 차례로 선다.
    @State private var revealed = 0
    @State private var reveal: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 0)
            Text(revealed == 0 ? LocalizedStringKey("내 입맛은 어디쯤인가요? 지도에서 눌러 보세요")
                               : LocalizedStringKey("입맛이 비슷한 검증된 식당이에요"))
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .frame(minHeight: 64)
                .padding(.horizontal, 24)
                .contentTransition(.opacity)

            ToyTasteMap(dots: [], me: me, others: matches.prefix(revealed).map(\.taste),
                        numbered: true, nudges: me == nil, onPick: pick)
                .frame(maxWidth: 280, maxHeight: 280)
                .aspectRatio(1, contentMode: .fit)
                .padding(.horizontal, 24)

            VStack(spacing: 8) {
                ForEach(Array(matches.prefix(revealed).enumerated()), id: \.element.id) { index, place in
                    HStack(spacing: 10) {
                        NumberDot(number: index + 1)
                        FamousPlaceRow(place: place)
                    }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 14).fill(.card))
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 24)
            Spacer(minLength: 0)

            Button(action: onFinish) {
                Text("다녀온 곳 기록하기").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.stamp)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .opacity(me == nil ? 0 : 1)
            .disabled(me == nil)
        }
        .task { if presetPick { pick(TastePoint(depth: 4, kick: 4)) } }
        #if !os(visionOS)   // Vision Pro 에는 촉각이 없다 — visionOS 2 에서는 이 API 가 없어 빌드가 깨진다
        .sensoryFeedback(.selection, trigger: me)
        .sensoryFeedback(.impact(weight: .light), trigger: revealed)
        #endif
    }

    /// 한 칸 단위로 맞춰 남긴다 — 취향 탭의 '내가 생각하는 나'와 같은 눈금(1~5).
    private func pick(_ point: TastePoint) {
        let snapped = TastePoint(depth: point.depth.rounded(), kick: point.kick.rounded())
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { me = snapped; revealed = 0 }
        matches = FamousPlaces.nearest(to: snapped, distinctCities: 3)
        reveal?.cancel()
        reveal = Task { @MainActor in
            for count in 1...max(1, matches.count) {
                try? await Task.sleep(for: .seconds(count == 1 ? 0.35 : 0.3))
                if Task.isCancelled { return }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { revealed = min(count, matches.count) }
            }
        }
        let profile = profiles.first ?? {
            let new = TasteProfile()
            modelContext.insert(new)
            return new
        }()
        profile.selfDepth = snapped.depth
        profile.selfKick = snapped.kick
        profile.updatedAt = Date()
        try? modelContext.save()
    }
}

// MARK: - 장난감 맛 지도

/// 가로 진하기 · 세로 자극(1~5). 내가 적은 맛 · 나 · 비슷한 식당을 찍는다. `onPick` 이 있으면 눌러서 나를 고른다.
private struct ToyTasteMap: View {
    let dots: [TastePoint]
    let me: TastePoint?
    let others: [TastePoint]
    /// 식당 점에 1 · 2 · 3 번호를 단다 — 아래 목록과 짝을 짓는다.
    var numbered = false
    /// 아직 누르지 않았다 — 가운데서 손가락이 두근거리며 눌러 보라고 한다.
    var nudges = false
    var onPick: ((TastePoint) -> Void)? = nil

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let inset: CGFloat = 22
            let place = { (p: TastePoint) -> CGPoint in
                CGPoint(x: inset + (size.width - inset * 2) * (p.depth - 1) / 4,
                        y: inset + (size.height - inset * 2) * (1 - (p.kick - 1) / 4))
            }
            ZStack {
                RoundedRectangle(cornerRadius: 20).fill(.card)
                Path { path in
                    path.move(to: CGPoint(x: size.width / 2, y: inset))
                    path.addLine(to: CGPoint(x: size.width / 2, y: size.height - inset))
                    path.move(to: CGPoint(x: inset, y: size.height / 2))
                    path.addLine(to: CGPoint(x: size.width - inset, y: size.height / 2))
                }
                .stroke(.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                axisLabel(TasteAxis.kick.high).position(x: size.width / 2, y: 10)
                axisLabel(TasteAxis.kick.low).position(x: size.width / 2, y: size.height - 10)
                axisLabel(TasteAxis.depth.low).position(x: 22, y: size.height / 2 - 12)
                axisLabel(TasteAxis.depth.high).position(x: size.width - 22, y: size.height / 2 - 12)

                if let me, !others.isEmpty {
                    Circle()
                        .fill(.stamp.opacity(0.10))
                        .frame(width: size.width * 0.5, height: size.width * 0.5)
                        .position(place(me))
                        .transition(.scale.combined(with: .opacity))
                }
                ForEach(Array(dots.enumerated()), id: \.offset) { _, dot in
                    Circle().fill(.stamp.opacity(0.55)).frame(width: 12, height: 12)
                        .position(place(dot))
                        .transition(.scale(scale: 2.2).combined(with: .opacity))
                }
                ForEach(Array(others.enumerated()), id: \.offset) { index, other in
                    Group {
                        if numbered {
                            NumberDot(number: index + 1)
                        } else {
                            Image(systemName: "fork.knife.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.cream, .soy)
                        }
                    }
                    .position(place(other))
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
                }
                if nudges {
                    TapNudge().position(x: size.width / 2, y: size.height / 2)
                }
                if let me {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.title)
                        .foregroundStyle(.white, .stamp)
                        .position(place(me))
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                guard let onPick else { return }
                let depth = 1 + 4 * (tap.location.x - inset) / (size.width - inset * 2)
                let kick = 1 + 4 * (1 - (tap.location.y - inset) / (size.height - inset * 2))
                onPick(TastePoint(depth: min(5, max(1, depth)), kick: min(5, max(1, kick))))
            }, including: onPick == nil ? .subviews : .all)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("맛 지도"))
        .accessibilityValue(Text(verbatim: me.map { "\(TasteAxis.depth.describe($0.depth)), \(TasteAxis.kick.describe($0.kick))" } ?? ""))
        .accessibilityAdjustableAction { direction in
            // VoiceOver 는 지도를 누를 수 없다 — 위아래 쓸기로 진하기 · 자극을 함께 한 칸씩 옮긴다.
            guard let onPick else { return }
            let current = me ?? TastePoint(depth: 3, kick: 3)
            let step: Double = direction == .increment ? 1 : -1
            onPick(TastePoint(depth: min(5, max(1, current.depth + step)), kick: min(5, max(1, current.kick + step))))
        }
    }

    private func axisLabel(_ text: String) -> some View {
        Text(verbatim: text).font(.caption2).foregroundStyle(.secondary)
    }
}

/// 지도 위 식당 점과 아래 목록을 잇는 번호.
private struct NumberDot: View {
    let number: Int

    var body: some View {
        Text(verbatim: "\(number)")
            .font(.caption.weight(.bold).monospacedDigit())
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(Circle().fill(.soy))
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// "눌러 보세요" — 고리가 퍼지고 손가락이 두근거린다. 동작 줄이기면 멈춘 채로 둔다.
private struct TapNudge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(.stamp.opacity(pulse ? 0 : 0.6), lineWidth: 2)
                    .frame(width: 44, height: 44)
                    .scaleEffect(pulse ? 1.8 : 0.8)
                Image(systemName: "hand.tap.fill")
                    .font(.title)
                    .foregroundStyle(.stampText)
                    .scaleEffect(pulse ? 0.9 : 1.05)
            }
            Text("눌러 보세요", comment: "Nudge on the onboarding taste map: tap to mark your taste")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.stampText)
        }
        .allowsHitTesting(false)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.1).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}

// MARK: - 장난감 가게 카드

/// 가게 이름 · 지금 칭호 · 방문 도장 칸. 칭호는 진짜 규칙으로 매긴다.
private struct ToyRestaurantCard: View {
    let dates: [Date]
    let slots: Int

    private var level: RegularLevel { Regular(visitDates: dates, now: dates.last ?? Date()).level }

    private var tint: Color {
        switch level {
        case .none: .secondary
        case .returned, .regular: .stampText
        case .lifetime: .starText
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "fork.knife")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Circle().fill(.stamp))
            VStack(alignment: .leading, spacing: 4) {
                Text("회사 앞 김밥집").font(.headline)
                // 노란 글씨는 밝은 바탕에서 안 읽힌다 — 색은 아이콘에만.
                Label {
                    Text(level.title).foregroundStyle(.primary)
                } icon: {
                    Image(systemName: level.symbol).foregroundStyle(tint)
                }
                .font(.subheadline.weight(.semibold))
                .id(level)
                .transition(.scale(scale: 1.6).combined(with: .opacity))
            }
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                ForEach(0..<slots, id: \.self) { index in
                    if index < dates.count {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title3)
                            .foregroundStyle(.stampText)
                            .transition(.scale(scale: 1.8).combined(with: .opacity))
                    } else {
                        Circle()
                            .strokeBorder(.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                            .frame(width: 22, height: 22)
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(.card))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(tint.opacity(level == .none ? 0 : 0.6), lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("회사 앞 김밥집"))
        .accessibilityValue(Text(verbatim: "\(level.title), \(dates.count)/\(slots)"))
    }
}

extension View {
    /// 첫 실행 안내를 한 번 띄운다. 다 본 뒤에 뒤따르는 것(축하 등)이 서도록 본 사실을 적는다.
    func welcomeOnce() -> some View { modifier(WelcomeOnce()) }
}

private struct WelcomeOnce: ViewModifier {
    @AppStorage("welcome.regulars.seen") private var seen = false
    @State private var shows = false
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .onAppear {
                #if DEBUG
                if ScreenshotScene.current != nil { return }
                #endif
                guard !seen else { return }
                // 이미 기록이 있으면 처음 온 사람이 아니다 — 띄우지 않고 본 것으로 적는다.
                var anyRestaurant = FetchDescriptor<Restaurant>()
                anyRestaurant.fetchLimit = 1
                if (try? modelContext.fetchCount(anyRestaurant)) ?? 0 > 0 { seen = true } else { shows = true }
            }
            #if os(iOS)
            // 아이폰 · 아이패드는 하얀 화면 전체로 — 뒤의 지도가 비치지 않게.
            .fullScreenCover(isPresented: $shows, onDismiss: { seen = true }) { WelcomeView() }
            #else
            .sheet(isPresented: $shows, onDismiss: { seen = true }) {
                WelcomeView().frame(minWidth: 460, minHeight: 680)
            }
            #endif
    }
}
