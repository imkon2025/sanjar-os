import TartibData
import SwiftUI

struct TitleField: View {
    let label: String
    @Binding var text: String

    var body: some View {
        TextField(label, text: $text).accessibilityIdentifier("title")
    }
}

struct LongField: View {
    let label: String
    @Binding var text: String

    var body: some View {
        TextField(label, text: $text, axis: .vertical).lineLimit(3...12).accessibilityIdentifier(label)
    }
}

struct EnumPicker<Value: Labeled>: View {
    let label: String
    @Binding var selection: Value

    var body: some View {
        Picker(label, selection: $selection) {
            ForEach(Array(Value.allCases), id: \.self) { Text($0.label).tag($0) }
        }
    }
}

struct OptionalDate: View {
    let label: String
    @Binding var date: Date?
    var components: DatePickerComponents = .date

    var body: some View {
        Toggle(label, isOn: Binding(get: { date != nil }, set: { date = $0 ? Date() : nil }))
        if date != nil {
            DatePicker(label, selection: Binding(get: { date ?? Date() }, set: { date = $0 }), displayedComponents: components)
                .labelsHidden()
        }
    }
}

struct ProjectPicker: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selection: String?

    var body: some View {
        Picker(L.t("Проект", "Лоиҳа"), selection: $selection) {
            Text(L.t("Нет", "Не")).tag(String?.none)
            ForEach(model.data.projects) { Text($0.name).tag(String?.some($0.id)) }
        }
    }
}

struct ClientPicker: View {
    @EnvironmentObject private var model: AppModel
    @Binding var selection: String?

    var body: some View {
        Picker(L.t("Клиент", "Муштарӣ"), selection: $selection) {
            Text(L.t("Нет", "Не")).tag(String?.none)
            ForEach(model.data.clients) { Text($0.name).tag(String?.some($0.id)) }
        }
    }
}

/// Money typed as text, stored as minor units. Invalid input stores zero.
struct AmountField: View {
    let label: String
    @Binding var amount: Int
    @State private var text = ""

    var body: some View {
        LabeledContent(label) {
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .accessibilityIdentifier("amount")
        }
        .onAppear { if amount > 0 { text = Amount.text(amount) } }
        .onChange(of: text) { _, value in amount = Amount.parse(value) ?? 0 }
    }
}

struct CountField: View {
    let label: String
    @Binding var value: Int

    var body: some View {
        LabeledContent(label) {
            TextField("0", text: Binding(
                get: { value == 0 ? "" : String(value) },
                set: { value = Int($0.filter(\.isNumber).prefix(12)) ?? 0 }))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
    }
}

func filled(_ text: String) -> Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

struct AddButton: View {
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: "plus").symbolEffect(.bounce, value: taps)
        }
            .accessibilityLabel(L.t("Добавить", "Илова кардан"))
            .accessibilityIdentifier("add")
    }
}
