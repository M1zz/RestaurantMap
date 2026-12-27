//
//  MergeViews.swift
//  인생 맛집
//
//  둘로 저장된 같은 집을 한 곳으로 합친다 (→ SamePlace.swift).
//   · DuplicatesView   앱이 찾아낸 묶음을 보여 주고 합칠지 묻는다
//   · MergePickerView  식당 자세히에서 합칠 집을 직접 고른다 — 이름을 다르게 적은 집은 앱이 찾지 못한다
//

import CoreLocation
import SwiftData
import SwiftUI

struct DuplicateGroups: Identifiable {
    let id = UUID()
    let groups: [[Restaurant]]
}

struct DuplicatesView: View {
    let groups: [[Restaurant]]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    /// 합치지 않기로 끈 묶음의 번호
    @State private var apart: Set<Int> = []
    @State private var isMerging = false
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("같은 식당이 여러 번 저장돼 있어요").font(.headline)
                    Text("합치면 식당은 한 곳이 되고, 방문 기록과 사진, 메뉴는 모두 남아요. 되돌릴 수는 없어요.")
                }
                // 합치는 동안에는 지워진 식당을 읽지 않게 살아 있는 집만 그린다
                ForEach(groups.indices, id: \.self) { index in
                    let places = groups[index].filter { !$0.isGone }
                    if places.count > 1 {
                        Section {
                            ForEach(places) { PlaceSummary(place: $0) }
                            Toggle("한 곳으로 합치기", isOn: Binding(
                                get: { !apart.contains(index) },
                                set: { isOn in if isOn { apart.remove(index) } else { apart.insert(index) } }
                            ))
                        }
                    }
                }
            }
            .paperBackground()
            .navigationTitle("한 곳으로 합치기")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("나중에") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button { Task { await finish() } } label: {
                    Text(apart.count == groups.count ? "따로 둘게요" : "합치기")
                }
                .buttonStyle(.stamp)
                .padding(16)
                .paperPage()
            }
            .disabled(isMerging)
            .mergeFailureAlert($failure)
        }
        .interactiveDismissDisabled(isMerging)
        .platformSheet()
    }

    private func finish() async {
        isMerging = true
        defer { isMerging = false }
        for (index, group) in groups.enumerated() {
            let places = group.filter { !$0.isGone }
            guard let keeper = places.first, places.count > 1 else { continue }
            if apart.contains(index) {
                SamePlace.keepApart(places)
                continue
            }
            do {
                try await SamePlace.merge(Array(places.dropFirst()), into: keeper, in: modelContext)
            } catch {
                failure = error.localizedDescription
                return
            }
        }
        dismiss()
    }
}

struct MergePickerView: View {
    let keeper: Restaurant
    let others: [Restaurant]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var picked: Restaurant?
    @State private var isMerging = false
    @State private var failure: String?

    /// 같은 집으로 보이는 곳이 먼저, 나머지는 가까운 순.
    private var candidates: [Restaurant] {
        let here = CLLocation(latitude: keeper.latitude, longitude: keeper.longitude)
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return others
            .filter { !$0.isGone && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.address.localizedCaseInsensitiveContains(query)) }
            .map { (place: $0, rank: $0.isSamePlace(as: keeper) ? -1 : CLLocation(latitude: $0.latitude, longitude: $0.longitude).distance(from: here)) }
            .sorted { $0.rank < $1.rank }
            .map(\.place)
    }

    var body: some View {
        NavigationStack {
            List(keeper.isGone ? [] : candidates) { place in
                Button { picked = place } label: { PlaceSummary(place: place) }
                    .foregroundStyle(.ink)
            }
            .paperBackground()
            .searchable(text: $searchText)
            .navigationTitle("다른 식당과 합치기")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소", systemImage: "xmark") { dismiss() }
                }
            }
            .disabled(isMerging)
            .alert("한 곳으로 합치기", isPresented: Binding(get: { picked != nil }, set: { if !$0 { picked = nil } }), presenting: picked) { place in
                Button("취소", role: .cancel) {}
                Button("합치기") { Task { await merge(place) } }
            } message: { place in
                if !place.isGone, !keeper.isGone {
                    Text("'\(place.name)'의 방문 기록과 사진, 메뉴를 '\(keeper.name)'(으)로 옮겨요. 되돌릴 수는 없어요.")
                }
            }
            .mergeFailureAlert($failure)
        }
        .platformSheet()
    }

    private func merge(_ place: Restaurant) async {
        isMerging = true
        defer { isMerging = false }
        do {
            try await SamePlace.merge([place], into: keeper, in: modelContext)
            dismiss()
        } catch {
            failure = error.localizedDescription
        }
    }
}

/// 어느 집인지 알아볼 만큼만: 이름, 주소, 몇 번 언제 갔는지.
private struct PlaceSummary: View {
    let place: Restaurant

    var body: some View {
        if !place.isGone {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: place.name)
                    .font(.headline)
                if !place.address.isEmpty {
                    Text(verbatim: place.address)
                        .foregroundStyle(.secondary)
                }
                Text(verbatim: record)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var record: String {
        guard let last = place.lastVisitDate else { return place.listType.displayName }
        return String(localized: "\(place.visitCount)회") + " · " + last.formatted(date: .abbreviated, time: .omitted)
    }
}

private extension View {
    func mergeFailureAlert(_ failure: Binding<String?>) -> some View {
        alert("저장하지 못했어요", isPresented: Binding(get: { failure.wrappedValue != nil }, set: { if !$0 { failure.wrappedValue = nil } })) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(verbatim: failure.wrappedValue ?? "")
        }
    }
}
