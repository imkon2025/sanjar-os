import SwiftUI
import TartibData
import UIKit

struct InvoiceLine: Identifiable, Equatable {
    let id = UUID()
    var title = ""
    var amount = 0
}

struct Invoice: Equatable {
    var number = ""
    var date = Date()
    var currency = Currency.TJS
    var lines = [InvoiceLine()]
    var note = ""

    var total: Int { lines.reduce(0) { $0 + $1.amount } }
    var isValid: Bool { !lines.isEmpty && lines.allSatisfy { filled($0.title) && $0.amount > 0 } }
}

/// Draws the invoice on A4 pages: black on white, so it prints well.
enum InvoicePDF {
    static func render(_ invoice: Invoice, from: Profile, to: Client) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 48
        let width = page.width - margin * 2
        let amountWidth: CGFloat = 130

        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            var y = margin
            context.beginPage()

            func attributes(_ size: CGFloat, _ weight: UIFont.Weight, _ color: UIColor, _ alignment: NSTextAlignment) -> [NSAttributedString.Key: Any] {
                let style = NSMutableParagraphStyle()
                style.alignment = alignment
                return [.font: UIFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: style]
            }
            func height(_ text: String, _ width: CGFloat, _ attributes: [NSAttributedString.Key: Any]) -> CGFloat {
                ceil((text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                     options: .usesLineFragmentOrigin, attributes: attributes, context: nil).height)
            }
            func newPageIfNeeded(_ needed: CGFloat) {
                guard y + needed > page.height - margin else { return }
                context.beginPage()
                y = margin
            }
            func text(_ value: String, size: CGFloat = 11, weight: UIFont.Weight = .regular, color: UIColor = .black, gap: CGFloat = 4) {
                guard !value.isEmpty else { return }
                let style = attributes(size, weight, color, .left)
                let h = height(value, width, style)
                newPageIfNeeded(h)
                (value as NSString).draw(in: CGRect(x: margin, y: y, width: width, height: h), withAttributes: style)
                y += h + gap
            }
            func row(_ title: String, _ amount: String, weight: UIFont.Weight = .regular, color: UIColor = .black) {
                let left = attributes(11, weight, color, .left)
                let right = attributes(11, weight, color, .right)
                let h = max(height(title, width - amountWidth - 12, left), height(amount, amountWidth, right))
                newPageIfNeeded(h + 12)
                (title as NSString).draw(in: CGRect(x: margin, y: y, width: width - amountWidth - 12, height: h), withAttributes: left)
                (amount as NSString).draw(in: CGRect(x: page.width - margin - amountWidth, y: y, width: amountWidth, height: h), withAttributes: right)
                y += h + 6
                UIColor(white: 0.85, alpha: 1).setFill()
                context.fill(CGRect(x: margin, y: y, width: width, height: 0.5))
                y += 6
            }

            text(L.t("Счёт на оплату", "Ҳисоб-фактура"), size: 24, weight: .semibold)
            text("№ \(invoice.number), \(L.date(invoice.date))", color: .darkGray, gap: 24)

            text(L.t("От кого", "Аз кӣ"), size: 9, color: .gray)
            text(from.name, size: 13, weight: .medium)
            text(from.job)
            text(from.phone)
            text(from.email)
            text(from.telegram.isEmpty ? "" : "Telegram: \(from.telegram)")
            y += 16

            text(L.t("Кому", "Ба кӣ"), size: 9, color: .gray)
            text(to.name, size: 13, weight: .medium)
            text(to.company)
            text(to.phone)
            text(to.address)
            y += 24

            row(L.t("Услуга", "Хизматрасонӣ"), L.t("Сумма", "Маблағ"), color: .gray)
            for line in invoice.lines { row(line.title, L.money(line.amount, invoice.currency)) }
            row(L.t("Итого", "Ҳамагӣ"), L.money(invoice.total, invoice.currency), weight: .semibold)
            y += 12
            text(invoice.note)
        }
    }
}

struct InvoiceView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let client: Client
    @State private var invoice = Invoice()
    @State private var file: URL?
    /// Payment details are the same on every invoice.
    @AppStorage("invoiceNote") private var savedNote = ""

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextField(L.t("Номер", "Рақам"), text: $invoice.number)
                        DatePicker(L.t("Дата", "Сана"), selection: $invoice.date, displayedComponents: .date)
                        EnumPicker(label: L.t("Валюта", "Асъор"), selection: $invoice.currency)
                    }
                    ForEach($invoice.lines) { $line in
                        Section {
                            TextField(L.t("Услуга", "Хизматрасонӣ"), text: $line.title).accessibilityIdentifier("lineTitle")
                            AmountField(label: L.t("Сумма", "Маблағ"), amount: $line.amount)
                            if invoice.lines.count > 1 {
                                Button(L.t("Убрать строку", "Нест кардани сатр"), role: .destructive) {
                                    invoice.lines.removeAll { $0.id == line.id }
                                }
                            }
                        }
                    }
                    Section {
                        Button(L.t("Добавить строку", "Илова кардани сатр")) { invoice.lines.append(InvoiceLine()) }
                        InfoRow(title: L.t("Итого", "Ҳамагӣ"), value: L.money(invoice.total, invoice.currency))
                    }
                    Section {
                        LongField(label: L.t("Реквизиты и примечание", "Реквизит ва эзоҳ"), text: $invoice.note)
                    }
                    Section {
                        if let file {
                            ShareLink(item: file) { Label(L.t("Отправить PDF", "Фиристодани PDF"), systemImage: "square.and.arrow.up") }
                                .accessibilityIdentifier("shareInvoice")
                        } else {
                            Button(L.t("Создать PDF", "Сохтани PDF"), action: create)
                                .disabled(!invoice.isValid)
                                .accessibilityIdentifier("createInvoice")
                        }
                        EmptyRow(text: L.t("Счёт не записывается в финансы. Когда клиент заплатит, добавьте платёж.",
                                           "Ҳисоб-фактура дар молия сабт намешавад. Вақте муштарӣ пардохт кунад, пардохтро илова кунед."))
                    }
                }
                .listRowBackground(Theme.Palette.card)
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Palette.background)
            .navigationTitle(L.t("Счёт", "Ҳисоб-фактура"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.t("Закрыть", "Пӯшидан")) { dismiss() } }
            }
            // A changed invoice needs a new file.
            .onChange(of: invoice) { _, new in
                file = nil
                savedNote = new.note
            }
            .onAppear {
                guard invoice.number.isEmpty else { return }
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyyMMdd-HHmm"
                invoice.number = formatter.string(from: Date())
                invoice.note = savedNote
            }
        }
        .preferredColorScheme(.light)
    }

    private func create() {
        let data = InvoicePDF.render(invoice, from: model.data.profile ?? Profile(), to: client)
        file = model.temporaryFile(data, name: "Invoice-\(invoice.number).pdf")
    }
}
