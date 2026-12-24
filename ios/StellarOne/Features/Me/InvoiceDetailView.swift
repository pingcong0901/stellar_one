import SwiftUI
import UIKit

/// Receipt for one so_invoices row, with export (PDF, image) and print.
struct InvoiceDetailView: View {
    @Environment(AppState.self) private var app
    let invoice: Invoice

    @State private var pdfURL: URL?
    @State private var imageURL: URL?

    private var receipt: ReceiptData {
        ReceiptData(invoice: invoice,
                    order: app.orders.first { $0.id == invoice.orderId },
                    buyerName: app.profile.name,
                    buyerEmail: app.profile.email)
    }

    var body: some View {
        ScrollView {
            ReceiptView(data: receipt)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.vertical, 16)
        }
        .pageBackground()
        .navigationTitle(Text("receipt.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let pdfURL {
                        ShareLink(item: pdfURL) { Label("receipt.export_pdf", systemImage: "doc.richtext") }
                    }
                    if let imageURL {
                        ShareLink(item: imageURL) { Label("receipt.export_image", systemImage: "photo") }
                    }
                    Button(action: printReceipt) { Label("receipt.print", systemImage: "printer") }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(Text("receipt.export"))
            }
        }
        .task(id: invoice.id) { render() }
    }

    /// A4-width PDF and a 2× PNG in the temporary folder, named after the receipt number.
    @MainActor
    private func render() {
        let page = ReceiptView(data: receipt).frame(width: 595)
        let renderer = ImageRenderer(content: page)
        renderer.proposedSize = .init(width: 595, height: nil)
        let folder = FileManager.default.temporaryDirectory

        let pdf = folder.appendingPathComponent("\(invoice.invoiceNo).pdf")
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let context = CGContext(pdf as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
        pdfURL = pdf

        renderer.scale = 2
        if let data = renderer.uiImage?.pngData() {
            let png = folder.appendingPathComponent("\(invoice.invoiceNo).png")
            if (try? data.write(to: png)) != nil { imageURL = png }
        }
    }

    private func printReceipt() {
        guard let pdfURL else { return }
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = invoice.invoiceNo
        info.outputType = .general
        controller.printInfo = info
        controller.printingItem = pdfURL
        controller.present(animated: true)
    }
}

/// Everything printed on the receipt, resolved from the invoice and its order.
struct ReceiptData {
    let invoice: Invoice
    let order: Order?
    let buyerName: String
    let buyerEmail: String
}

/// The receipt itself: a white "paper" layout used on screen and for PDF / image export.
struct ReceiptView: View {
    let data: ReceiptData

    private var invoice: Invoice { data.invoice }
    /// Tax lines only for an SST-registered seller (or if tax was actually charged).
    private var showsTax: Bool { !AppConfig.companySST.isEmpty || invoice.taxAmountSen > 0 }
    private let ink = Color.black
    private let muted = Color(white: 0.42)
    private let rule = Color(white: 0.86)

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            Divider().overlay(rule)
            HStack(alignment: .top, spacing: 16) {
                party(titleKey: "receipt.seller", lines: sellerLines)
                party(titleKey: "receipt.buyer", lines: buyerLines)
            }
            Divider().overlay(rule)
            meta
            lineItems
            totals
            Text("receipt.footer")
                .font(.caption2)
                .foregroundStyle(muted)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
        }
        .padding(24)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        .overlay(alignment: .center) { stamp }
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: AppConfig.companyName)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(ink)
                Text("receipt.title")
                    .font(.subheadline)
                    .foregroundStyle(muted)
            }
            Spacer()
            Text(verbatim: invoice.invoiceNo)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(ink)
        }
    }

    private var sellerLines: [(String, String)] {
        var lines: [(String, String)] = [
            (L("receipt.name"), invoice.issuerName),
            (L("receipt.reg"), invoice.issuerRegNo),
        ]
        if !AppConfig.companyTIN.isEmpty { lines.append((L("receipt.tin"), AppConfig.companyTIN)) }
        lines.append((L("receipt.sst"), AppConfig.companySST.isEmpty ? L("receipt.sst_none") : AppConfig.companySST))
        if !AppConfig.companyAddress.isEmpty { lines.append((L("receipt.address"), AppConfig.companyAddress)) }
        lines.append((L("receipt.email"), invoice.issuerEmail))
        return lines
    }

    private var buyerLines: [(String, String)] {
        [
            (L("receipt.name"), data.buyerName.isEmpty ? "—" : data.buyerName),
            (L("receipt.email"), data.buyerEmail.isEmpty ? "—" : data.buyerEmail),
        ]
    }

    private func party(titleKey: String, lines: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(key: titleKey)
                .font(.caption.weight(.semibold))
                .foregroundStyle(muted)
                .textCase(.uppercase)
            ForEach(lines.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: lines[i].0).font(.caption2).foregroundStyle(muted)
                    Text(verbatim: lines[i].1).font(.caption).foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var meta: some View {
        VStack(spacing: 8) {
            row(L("receipt.date"), ReceiptFormat.dateTime(invoice.issuedAt))
            if let order = data.order { row(L("receipt.order"), order.orderNo) }
            row(L("receipt.payment_type"), L("receipt.stage.\(invoice.paymentStage)"))
            row(L("receipt.method"), L("receipt.method_online"))
            row(L("receipt.currency"), "MYR")
        }
    }

    private var lineItems: some View {
        VStack(spacing: 0) {
            HStack {
                Text("receipt.item").frame(maxWidth: .infinity, alignment: .leading)
                Text("receipt.qty").frame(width: 44, alignment: .trailing)
                Text("receipt.unit_price").frame(width: 92, alignment: .trailing)
                Text("receipt.amount").frame(width: 92, alignment: .trailing)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(muted)
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) { rule.frame(height: 1) }

            ForEach(Array((data.order?.items ?? []).enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top) {
                    Text(verbatim: item.names.current)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: "\(item.quantity)").frame(width: 44, alignment: .trailing)
                    Text(verbatim: Format.sen(item.unitPriceSen)).frame(width: 92, alignment: .trailing)
                    Text(verbatim: Format.sen(item.unitPriceSen * item.quantity)).frame(width: 92, alignment: .trailing)
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(ink)
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { rule.frame(height: 1) }
            }
        }
    }

    private var totals: some View {
        VStack(spacing: 8) {
            if let order = data.order, order.contractTotalSen != invoice.totalPaidSen {
                row(L("receipt.contract_total"), Format.sen(order.contractTotalSen))
            }
            if showsTax {
                row(L("receipt.subtotal"), Format.sen(invoice.subtotalExclTaxSen))
                row(L("receipt.tax", ReceiptFormat.percent(invoice.taxRate)), Format.sen(invoice.taxAmountSen))
            }
            HStack {
                Text("receipt.total_paid").font(.subheadline.weight(.bold))
                Spacer()
                Text(verbatim: Format.sen(invoice.totalPaidSen)).font(.title3.weight(.bold).monospacedDigit())
            }
            .foregroundStyle(ink)
            .padding(.top, 4)
            if showsTax && invoice.isTaxInclusive {
                Text("receipt.tax_inclusive")
                    .font(.caption2)
                    .foregroundStyle(muted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    @ViewBuilder
    private var stamp: some View {
        if invoice.status == "void" || invoice.status == "refunded" {
            Text(key: invoice.status == "void" ? "receipt.status_void" : "receipt.status_refunded")
                .font(.largeTitle.weight(.heavy))
                .foregroundStyle(Color.red.opacity(0.35))
                .padding(.horizontal, 18)
                .padding(.vertical, 6)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.red.opacity(0.35), lineWidth: 3))
                .rotationEffect(.degrees(-18))
                .allowsHitTesting(false)
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(verbatim: title).foregroundStyle(muted)
            Spacer(minLength: 12)
            Text(verbatim: value).foregroundStyle(ink).multilineTextAlignment(.trailing).monospacedDigit()
        }
        .font(.caption)
    }
}

enum ReceiptFormat {
    /// Issue time in Malaysia time, e.g. "24 Dec 2026, 16:18 (MYT)".
    static func dateTime(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.day().month(.abbreviated).year().hour().minute()
        style.timeZone = TimeZone(identifier: "Asia/Kuala_Lumpur") ?? .current
        return date.formatted(style) + " (MYT)"
    }

    static func percent(_ rate: Double) -> String {
        (rate * 100).formatted(.number.precision(.fractionLength(0...2))) + "%"
    }
}
