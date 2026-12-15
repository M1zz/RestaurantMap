//
//  TasteViews.swift
//  인생 맛집
//
//  맛 축을 적고 보여 주는 조각들 (→ Models/Taste.swift).
//  적을 때는 양 끝 말 사이의 다섯 점, 볼 때는 같은 막대 위의 한 점 — 같은 모양이라 따로 배우지 않는다.
//

import SwiftUI

// MARK: - 적기

/// 방문의 맛. 기본 두 축과 내가 만든 항목은 늘 보이고, 계열 축은 접어 둔다. 모두 선택이고, 고른 점을 다시 누르면 지워진다.
struct TasteInputSection: View {
    let category: FoodCategory
    @Binding var values: [TasteAxis: Int]
    @Binding var customValues: [UUID: Int]
    @ObservedObject private var customRepository = CustomTasteRepository.shared
    @State private var showsFamily: Bool
    @State private var addingCustom = false

    private var family: TasteFamily { category.tasteFamily }

    init(category: FoodCategory, values: Binding<[TasteAxis: Int]>, customValues: Binding<[UUID: Int]>) {
        self.category = category
        _values = values
        _customValues = customValues
        // 이미 적어 둔 계열 축이 있으면 펼쳐서 보여 준다
        var shows = category.tasteFamily.axes.contains { values.wrappedValue[$0] != nil }
        #if DEBUG
        if ScreenshotScene.current == .demo { shows = true }  // 미리보기 영상은 계열 맛까지 적는다
        #endif
        _showsFamily = State(initialValue: shows)
    }

    /// 이 종류에 묻는 항목, 그리고 종류를 바꿨더라도 이 방문에 이미 적어 둔 항목.
    private var customAxes: [CustomTasteAxis] {
        customRepository.axes.filter { $0.applies(to: category) || customValues[$0.id] != nil }
    }

    var body: some View {
        Section {
            ForEach(TasteAxis.basic) { axis in
                TasteAxisInput(axis: axis, value: binding(axis))
            }
            ForEach(customAxes) { axis in
                TasteAxisInput(axis: axis, value: Binding(get: { customValues[axis.id] }, set: { customValues[axis.id] = $0 }))
            }
            if !family.axes.isEmpty {
                DisclosureGroup(isExpanded: $showsFamily) {
                    ForEach(family.axes) { axis in
                        TasteAxisInput(axis: axis, value: binding(axis))
                    }
                } label: {
                    Text("\(family.emoji) \(family.title) 맛 더 적기", comment: "Expand optional taste notes for a food family, e.g. '🥩 Meat: more notes'")
                }
            }
            Button("맛 항목 더하기", systemImage: "plus") { addingCustom = true }
                .sheet(isPresented: $addingCustom) {
                    TastePickerView(suggestedCategory: category)
                }
        } header: {
            Text("맛")
        } footer: {
            Text("어떤 맛이었는지 적어요. 잘 만들었는지는 미식 기준에서 봐요.")
        }
    }

    private func binding(_ axis: TasteAxis) -> Binding<Int?> {
        Binding(get: { values[axis] }, set: { values[axis] = $0 })
    }
}

/// 축 하나 — 왼쪽 끝 말, 다섯 점, 오른쪽 끝 말.
struct TasteAxisInput: View {
    let axis: any TasteScale
    @Binding var value: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: axis.title)
                .font(.body.weight(.semibold))
            // 양 끝 말은 동그라미 위에 — 옆에 고정 폭으로 두면 긴 말(직접 만든 항목 · 다른 언어)이 잘린다
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: axis.low)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 12)
                Text(verbatim: axis.high)
                    .multilineTextAlignment(.trailing)
            }
            .font(.body)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { step in
                    Circle()
                        .fill(value == step ? Color.stamp : Color.gray.opacity(0.2))
                        .frame(width: 28, height: 28)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .onTapGesture { value = value == step ? nil : step }
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(axis.title), \(axis.low) – \(axis.high)"))
        .accessibilityValue(value.map { Text(verbatim: axis.describe(Double($0))) } ?? Text("적지 않음"))
        .accessibilityAdjustableAction { direction in
            let now = value ?? 0
            switch direction {
            case .increment: value = min(now + 1, 5)
            case .decrement: value = now > 1 ? now - 1 : nil
            @unknown default: break
            }
        }
    }
}

// MARK: - 보기

/// 축 하나의 값(평균이면 소수)을 막대 위 한 점으로.
struct TasteAxisBar: View {
    let axis: any TasteScale
    let value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: axis.title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(verbatim: axis.describe(value))
                    .font(.caption)
                    .foregroundStyle(.stampText)
            }
            HStack(spacing: 8) {
                Text(verbatim: axis.low)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .leading)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.gray.opacity(0.15)).frame(height: 6)
                        Circle()
                            .fill(.stamp)
                            .frame(width: 14, height: 14)
                            .offset(x: (geo.size.width - 14) * (min(max(value, 1), 5) - 1) / 4)
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 14)
                Text(verbatim: axis.high)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .trailing)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: axis.title))
        .accessibilityValue(Text(verbatim: axis.describe(value)))
    }
}

// MARK: - 내가 만든 맛 항목

/// 맛 항목 더하기 — 미리 만든 템플릿에서 고르거나 직접 만든다. 기록 화면과 설정에서 연다.
struct TastePickerView: View {
    @Environment(\.dismiss) private var dismiss
    /// 기록하던 식당의 종류. 그 종류에 맞는 템플릿을 먼저 보이고, 직접 만들 때 묻는 곳의 첫 값이 된다.
    var suggestedCategory: FoodCategory?
    /// 기록 화면에서 열었으면 내 항목 관리로 가는 줄을 보인다 (설정에서 열었으면 이미 그 화면이다).
    var showsManage = true

    var body: some View {
        NavigationStack {
            TasteLibraryList(suggestedCategory: suggestedCategory, showsManage: showsManage)
                .navigationTitle("맛 항목 더하기")
                .inlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("완료") { dismiss() }
                    }
                }
        }
        .platformSheet()
    }
}

private struct TasteLibraryList: View {
    var suggestedCategory: FoodCategory?
    var showsManage: Bool
    @ObservedObject private var repository = CustomTasteRepository.shared

    var body: some View {
        List {
            Section {
                ForEach(TasteTemplate.sorted(for: suggestedCategory)) { template in
                    NavigationLink {
                        TasteTemplateDetailView(template: template)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(verbatim: "\(template.emoji) \(template.title)")
                                    .font(.headline)
                                Spacer()
                                let added = template.items.filter(repository.hasAdded).count
                                if added == template.items.count {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.stampText)
                                        .accessibilityLabel(Text("모두 가져옴"))
                                }
                            }
                            Text(verbatim: template.items.map(\.title).joined(separator: " · "))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            } header: {
                Text("미리 만든 템플릿")
            } footer: {
                Text("가져온 항목은 내 것이 돼요. 이름 · 양 끝 · 묻는 곳을 마음대로 고칠 수 있어요.")
            }

            Section {
                NavigationLink {
                    CustomTasteForm(editing: nil, suggestedCategory: suggestedCategory)
                } label: {
                    Label("직접 만들기", systemImage: "pencil")
                }
                if showsManage {
                    NavigationLink {
                        CustomTasteSettingsView(showsAdd: false)
                    } label: {
                        Label("맛 항목 관리", systemImage: "slider.horizontal.3")
                    }
                }
            }
        }
    }
}

/// 템플릿 하나 — 항목을 하나씩 또는 모두 가져온다.
private struct TasteTemplateDetailView: View {
    let template: TasteTemplate
    @ObservedObject private var repository = CustomTasteRepository.shared

    var body: some View {
        List {
            Section {
                ForEach(template.items) { item in
                    let added = repository.hasAdded(item)
                    Button {
                        repository.add(item, from: template)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verbatim: item.title)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(verbatim: "\(item.low) ↔ \(item.high)")
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                                .font(.title3)
                                .foregroundStyle(.stampText)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(added)
                    .accessibilityValue(added ? Text("가져옴") : Text(verbatim: ""))
                }
            } footer: {
                if let category = template.category {
                    Text("가져오면 \(category.displayName) 식당을 기록할 때 물어요.", comment: "Taste template scope, e.g. 'Asked when you log 🍕 Pizza restaurants.'")
                } else {
                    Text("가져오면 모든 방문에서 물어요.")
                }
            }

            Section {
                Button("모두 가져오기", systemImage: "square.and.arrow.down.on.square") {
                    template.items.forEach { repository.add($0, from: template) }
                }
                .disabled(template.items.allSatisfy(repository.hasAdded))
            }
        }
        .navigationTitle(Text(verbatim: "\(template.emoji) \(template.title)"))
        .inlineNavigationTitle()
    }
}

/// 맛 항목 하나를 만들거나 고친다 — 이름, 양 끝 말, 어디에 물을지.
struct CustomTasteForm: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var categories = FoodCategoryRepository.shared

    private let editing: CustomTasteAxis?
    @State private var title: String
    @State private var low: String
    @State private var high: String
    @State private var categoryID: UUID?

    init(editing: CustomTasteAxis?, suggestedCategory: FoodCategory? = nil) {
        self.editing = editing
        _title = State(initialValue: editing?.title ?? "")
        _low = State(initialValue: editing?.low ?? "")
        _high = State(initialValue: editing?.high ?? "")
        if let editing {
            _categoryID = State(initialValue: editing.categoryID)
        } else {
            // '일반' 식당에서 만들면 모든 방문에, 그 밖의 종류에서 만들면 그 종류에 묻는 것으로 시작한다
            let general = FoodCategoryRepository.builtInCategories[0].id
            _categoryID = State(initialValue: suggestedCategory.flatMap { $0.id == general ? nil : $0.id })
        }
    }

    private func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canSave: Bool { !trimmed(title).isEmpty && !trimmed(low).isEmpty && !trimmed(high).isEmpty }

    /// 고르는 목록 — 숨긴 종류라도 이 항목이 이미 그 종류면 남긴다.
    private var choices: [FoodCategory] {
        let pickable = categories.pickableCategories
        guard let categoryID, !pickable.contains(where: { $0.id == categoryID }),
              let current = categories.findCategory(by: categoryID) else { return pickable }
        return pickable + [current]
    }

    var body: some View {
        Form {
            Section {
                TextField("예: 얼얼함, 고수 양, 튀김옷", text: $title)
                    .autocorrectionDisabled()
            } header: {
                Text("항목 이름")
            }

            Section {
                TextField("1 쪽 끝 (예: 약하게)", text: $low)
                    .autocorrectionDisabled()
                TextField("5 쪽 끝 (예: 세게)", text: $high)
                    .autocorrectionDisabled()
            } header: {
                Text("양 끝")
            } footer: {
                Text("좋고 나쁨이 아니라 어느 쪽이었는지를 적는 항목이에요. 기본 맛처럼 다섯 점 중에 골라요.")
            }

            Section {
                Picker("묻는 곳", selection: $categoryID) {
                    Text("모든 방문").tag(UUID?.none)
                    ForEach(choices) { category in
                        Text(verbatim: category.displayName).tag(Optional(category.id))
                    }
                }
            } footer: {
                Text("음식 종류를 고르면 그 종류의 식당을 기록할 때만 나와요.")
            }

            if canSave {
                Section("미리 보기") {
                    TasteAxisBar(axis: CustomTasteAxis(id: UUID(), title: trimmed(title), low: trimmed(low), high: trimmed(high)),
                                 value: 3)
                }
            }

            if let editing {
                Section {
                    Button("이 항목 지우기", systemImage: "trash", role: .destructive) {
                        CustomTasteRepository.shared.delete(id: editing.id)
                        dismiss()
                    }
                } footer: {
                    Text("지워도 방문에 적어 둔 값은 남아요.")
                }
            }
        }
        .navigationTitle(editing == nil ? Text("새 맛 항목") : Text("맛 항목 고치기"))
        .inlineNavigationTitle()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("저장", systemImage: "checkmark") {
                    if var axis = editing {
                        axis.title = title
                        axis.low = low
                        axis.high = high
                        axis.categoryID = categoryID
                        CustomTasteRepository.shared.update(axis)
                    } else {
                        CustomTasteRepository.shared.add(title: title, low: low, high: high, categoryID: categoryID)
                    }
                    dismiss()
                }
                .disabled(!canSave)
            }
        }
    }
}

/// 설정 → 맛 항목 관리. 내 항목을 보고, 눌러서 고치고, 지우고, 순서를 바꾼다.
struct CustomTasteSettingsView: View {
    /// 설정에서 열면 '맛 항목 더하기' 를 보인다 (더하기 화면에서 들어왔으면 이미 그 안이다).
    var showsAdd = true
    @ObservedObject private var repository = CustomTasteRepository.shared
    @State private var adding = false

    var body: some View {
        List {
            Section {
                ForEach(repository.axes) { axis in
                    NavigationLink {
                        CustomTasteForm(editing: axis)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: axis.title)
                                .font(.headline)
                            Text(verbatim: "\(axis.low) ↔ \(axis.high)")
                                .foregroundStyle(.secondary)
                            Text(verbatim: axis.scopeName)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.filter { $0 < repository.axes.count }.map { repository.axes[$0].id }
                    ids.forEach(repository.delete)
                }
                .onMove(perform: repository.move)

                if showsAdd {
                    Button("맛 항목 더하기", systemImage: "plus.circle.fill") { adding = true }
                }
            } header: {
                Text("내 맛 항목")
            } footer: {
                if repository.axes.isEmpty {
                    Text("기본 맛 · 계열 맛만으로 부족하면 템플릿에서 골라 오거나 직접 만들어요.")
                } else {
                    Text("눌러서 이름 · 양 끝 · 묻는 곳을 고쳐요. 지워도 방문에 적어 둔 값은 남아요.")
                }
            }
        }
        .navigationTitle("맛 항목 관리")
        .inlineNavigationTitle()
        #if os(iOS)
        .toolbar {
            if !repository.axes.isEmpty { EditButton() }
        }
        #endif
        .sheet(isPresented: $adding) {
            TastePickerView(showsManage: false)
        }
    }
}
