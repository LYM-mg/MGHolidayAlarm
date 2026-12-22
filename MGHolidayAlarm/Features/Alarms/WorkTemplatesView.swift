import SwiftUI

struct WorkTemplatesView: View {
    let store: AlarmStore
    @State private var draft: WorkTemplate?

    var body: some View {
        List {
            ForEach(store.templates) { template in
                Button(template.name) { draft = template }
                    .swipeActions(allowsFullSwipe: false) {
                        Button(L10n.tr("删除"), role: .destructive) { Task { await store.deleteTemplate(template) } }
                    }
            }
        }
        .navigationTitle(L10n.tr("作息模板"))
        .toolbar { Button(L10n.tr("新建模板"), systemImage: "plus") { draft = WorkTemplate() } }
        .disabled(store.isBusy || store.loadFailed)
        .sheet(item: $draft) { TemplateEditor(store: store, draft: $0) }
    }
}

private struct TemplateEditor: View {
    let store: AlarmStore
    @State var draft: WorkTemplate
    @State private var isSaving = false
    @State private var saveError: String?
    @State private var overrideDate = Date.now
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField(L10n.tr("模板名称"), text: $draft.name)
                Picker(L10n.tr("重复方式"), selection: Binding(get: {
                    draft.rule.cycle != nil ? 2 : draft.rule.workingSaturdayAnchor != nil ? 1 : 0
                }, set: { mode in
                    draft.rule.cycle = mode == 2 ? WorkCycle() : nil
                    draft.rule.workingSaturdayAnchor = mode == 1 ? .now : nil
                })) {
                    Text(L10n.tr("每周作息")).tag(0)
                    Text(L10n.tr("大小周")).tag(1)
                    Text(L10n.tr("轮班周期")).tag(2)
                }
                if draft.rule.cycle != nil {
                    DatePicker(L10n.tr("周期首个工作日"), selection: cycleField(\.anchor), displayedComponents: .date)
                    Stepper(L10n.format("cycle.summary", draft.rule.cycle?.work ?? 4, draft.rule.cycle?.rest ?? 2), value: cycleField(\.work), in: 1...30)
                    Stepper(L10n.format("cycle.rest", draft.rule.cycle?.rest ?? 2), value: cycleField(\.rest), in: 1...30)
                } else {
                    if let anchor = draft.rule.workingSaturdayAnchor {
                        DatePicker(L10n.tr("选择补班周内的一天"), selection: Binding(get: { draft.rule.workingSaturdayAnchor ?? anchor }, set: { draft.rule.workingSaturdayAnchor = $0 }), displayedComponents: .date)
                    }
                    ForEach([2, 3, 4, 5, 6, 7, 1].filter { $0 != 7 || draft.rule.workingSaturdayAnchor == nil }, id: \.self) { day in
                        Toggle(L10n.weekday(day), isOn: Binding(get: { draft.rule.weekdays.contains(day) }, set: {
                            if $0 { draft.rule.weekdays.insert(day) } else { draft.rule.weekdays.remove(day) }
                        }))
                    }
                }
                Section(L10n.tr("假期规则")) {
                    Toggle(L10n.tr("节假日不响，补班日响"), isOn: $draft.rule.skipsHolidays)
                    if draft.rule.skipsHolidays {
                        ForEach(HolidayRegion.allCases) { region in
                            Toggle(region.title, isOn: Binding(get: { draft.rule.regions.contains(region) }, set: {
                                if $0 { draft.rule.regions.insert(region) } else { draft.rule.regions.remove(region) }
                            }))
                        }
                    }
                }
                Section(L10n.tr("手动覆盖")) {
                    DatePicker(L10n.tr("响铃日期"), selection: $overrideDate, displayedComponents: .date)
                    Picker(L10n.tr("手动覆盖"), selection: Binding(get: {
                        draft.overrides[store.engine.key(for: overrideDate)]
                    }, set: { draft.overrides[store.engine.key(for: overrideDate)] = $0 })) {
                        Text(L10n.tr("恢复地区规则")).tag(DayOverride?.none)
                        Text(L10n.tr("班")).tag(Optional(DayOverride.work))
                        Text(L10n.tr("休")).tag(Optional(DayOverride.rest))
                    }
                    ForEach(draft.overrides.keys.sorted(), id: \.self) { key in
                        LabeledContent(key, value: L10n.tr(draft.overrides[key]?.rawValue ?? ""))
                    }
                }
                Section {
                    Text(store.impactPreview(template: draft)).font(.footnote)
                    if let saveError { Text(saveError).foregroundStyle(.red).font(.footnote) }
                }
            }.navigationTitle(L10n.tr("作息模板"))
                .disabled(store.isBusy)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("取消")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.tr("保存")) {
                            guard !isSaving, !store.isBusy, !store.loadFailed else { return }
                            saveError = nil
                            isSaving = true
                            Task {
                                defer { isSaving = false }
                                guard !store.isBusy, !store.loadFailed else { return }
                                await store.saveTemplate(draft)
                                if let error = store.errorMessage { saveError = error }
                                else { dismiss() }
                            }
                        }.disabled(store.isBusy || draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (draft.rule.skipsHolidays && draft.rule.regions.isEmpty))
                    }
                }
        }
        .editorSavingOverlay(isSaving)
    }

    private func cycleField<T>(_ key: WritableKeyPath<WorkCycle, T>) -> Binding<T> {
        Binding(get: { (draft.rule.cycle ?? WorkCycle())[keyPath: key] }, set: { draft.rule.cycle?[keyPath: key] = $0 })
    }
}
