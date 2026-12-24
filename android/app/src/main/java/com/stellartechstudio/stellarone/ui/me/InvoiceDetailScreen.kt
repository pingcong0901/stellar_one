package com.stellartechstudio.stellarone.ui.me

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.PictureAsPdf
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import com.stellartechstudio.stellarone.R
import com.stellartechstudio.stellarone.data.AppViewModel
import com.stellartechstudio.stellarone.data.Invoice
import com.stellartechstudio.stellarone.data.Links
import com.stellartechstudio.stellarone.data.Order
import com.stellartechstudio.stellarone.ui.components.DetailScaffold
import com.stellartechstudio.stellarone.ui.components.Format
import com.stellartechstudio.stellarone.ui.theme.Dimens
import java.io.File
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/** Receipt for one so_invoices row, exportable as PDF or image. */
@Composable
fun InvoiceDetailScreen(vm: AppViewModel, invoiceId: String, onBack: () -> Unit) {
    val context = LocalContext.current
    val invoice = vm.invoices.firstOrNull { it.id == invoiceId }
    val doc = remember(invoice, vm.orders.size, vm.profile) {
        invoice?.let { buildReceipt(context, it, vm.orders.firstOrNull { o -> o.id == it.orderId }, vm.profile.name, vm.profile.email) }
    }
    var menu by remember { mutableStateOf(false) }

    DetailScaffold(
        title = stringResource(R.string.receipt_title),
        onBack = onBack,
        actions = {
            if (doc != null) {
                Box {
                    IconButton(onClick = { menu = true }) { Icon(Icons.Rounded.Share, stringResource(R.string.receipt_export)) }
                    DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                        DropdownMenuItem(
                            text = { Text(stringResource(R.string.receipt_export_pdf)) },
                            leadingIcon = { Icon(Icons.Rounded.PictureAsPdf, null) },
                            onClick = { menu = false; shareFile(context, ReceiptExport.pdf(context, doc), "application/pdf") },
                        )
                        DropdownMenuItem(
                            text = { Text(stringResource(R.string.receipt_export_image)) },
                            leadingIcon = { Icon(Icons.Rounded.Image, null) },
                            onClick = { menu = false; shareFile(context, ReceiptExport.png(context, doc), "image/png") },
                        )
                    }
                }
            }
        },
    ) { padding ->
        if (doc == null) return@DetailScaffold
        Column(
            Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Dimens.screenPadding, vertical = 16.dp),
        ) {
            ReceiptCard(doc)
        }
    }
}

/** Everything printed on the receipt, already localized. */
data class ReceiptDoc(
    val fileName: String,
    val company: String,
    val title: String,
    val number: String,
    val sellerTitle: String,
    val seller: List<Pair<String, String>>,
    val buyerTitle: String,
    val buyer: List<Pair<String, String>>,
    val meta: List<Pair<String, String>>,
    val columns: List<String>,
    val lines: List<List<String>>,
    val totals: List<Pair<String, String>>,
    val totalPaid: Pair<String, String>,
    val taxNote: String?,
    val footer: String,
    val stamp: String?,
)

fun buildReceipt(context: Context, invoice: Invoice, order: Order?, buyerName: String, buyerEmail: String): ReceiptDoc {
    fun s(id: Int) = context.getString(id)
    val seller = buildList {
        add(s(R.string.receipt_name) to invoice.issuerName)
        add(s(R.string.receipt_reg) to invoice.issuerRegNo)
        if (Links.TIN.isNotBlank()) add(s(R.string.receipt_tin) to Links.TIN)
        add(s(R.string.receipt_sst) to Links.SST.ifBlank { s(R.string.receipt_sst_none) })
        if (Links.ADDRESS.isNotBlank()) add(s(R.string.receipt_address) to Links.ADDRESS)
        add(s(R.string.receipt_email) to invoice.issuerEmail)
    }
    val stage = when (invoice.paymentStage) {
        "deposit_50" -> R.string.receipt_stage_deposit_50
        "milestone_30" -> R.string.receipt_stage_milestone_30
        "final_20" -> R.string.receipt_stage_final_20
        else -> R.string.receipt_stage_full
    }
    val issued = DateTimeFormatter.ofLocalizedDateTime(FormatStyle.MEDIUM, FormatStyle.SHORT)
        .withLocale(Locale.getDefault())
        .format(invoice.issuedAt.atZone(ZoneId.of("Asia/Kuala_Lumpur"))) + " (MYT)"
    val meta = buildList {
        add(s(R.string.receipt_date) to issued)
        order?.let { add(s(R.string.receipt_order) to it.orderNo) }
        add(s(R.string.receipt_payment_type) to s(stage))
        add(s(R.string.receipt_method) to s(R.string.receipt_method_online))
        add(s(R.string.receipt_currency) to "MYR")
    }
    val percent = (invoice.taxRate * 100).toBigDecimal().stripTrailingZeros().toPlainString() + "%"
    // Tax lines only for an SST-registered seller (or if tax was actually charged).
    val showsTax = Links.SST.isNotBlank() || invoice.taxAmountSen > 0
    val totals = buildList {
        if (order != null && order.contractTotalSen != invoice.totalPaidSen) add(s(R.string.receipt_contract_total) to Format.sen(order.contractTotalSen))
        if (showsTax) {
            add(s(R.string.receipt_subtotal) to Format.sen(invoice.subtotalExclTaxSen))
            add(context.getString(R.string.receipt_tax, percent) to Format.sen(invoice.taxAmountSen))
        }
    }
    return ReceiptDoc(
        fileName = invoice.invoiceNo,
        company = Links.COMPANY,
        title = s(R.string.receipt_title),
        number = invoice.invoiceNo,
        sellerTitle = s(R.string.receipt_seller),
        seller = seller,
        buyerTitle = s(R.string.receipt_buyer),
        buyer = listOf(
            s(R.string.receipt_name) to buyerName.ifBlank { "—" },
            s(R.string.receipt_email) to buyerEmail.ifBlank { "—" },
        ),
        meta = meta,
        columns = listOf(s(R.string.receipt_item), s(R.string.receipt_qty), s(R.string.receipt_unit_price), s(R.string.receipt_amount)),
        lines = order?.items.orEmpty().map {
            listOf(it.names.current, "${it.quantity}", Format.sen(it.unitPriceSen), Format.sen(it.unitPriceSen * it.quantity))
        },
        totals = totals,
        totalPaid = s(R.string.receipt_total_paid) to Format.sen(invoice.totalPaidSen),
        taxNote = if (showsTax && invoice.isTaxInclusive) s(R.string.receipt_tax_inclusive) else null,
        footer = s(R.string.receipt_footer),
        stamp = when (invoice.status) {
            "void" -> s(R.string.receipt_status_void)
            "refunded" -> s(R.string.receipt_status_refunded)
            else -> null
        },
    )
}

// ---------------- On screen ----------------

private val Ink = Color(0xFF000000)
private val Muted = Color(0xFF6B6B6B)
private val Rule = Color(0xFFDBDBDB)

/** White "paper" receipt, the same layout as the exported files. */
@Composable
fun ReceiptCard(doc: ReceiptDoc) {
    Box(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Dimens.cardRadius))
            .background(Color.White)
            .padding(24.dp),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Row(verticalAlignment = Alignment.Top) {
                Column(Modifier.weight(1f)) {
                    Text(doc.company, color = Ink, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Text(doc.title, color = Muted, style = MaterialTheme.typography.bodyMedium)
                }
                Text(doc.number, color = Ink, style = MaterialTheme.typography.titleSmall)
            }
            HorizontalDivider(color = Rule)
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Party(doc.sellerTitle, doc.seller, Modifier.weight(1f))
                Party(doc.buyerTitle, doc.buyer, Modifier.weight(1f))
            }
            HorizontalDivider(color = Rule)
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) { doc.meta.forEach { KeyValue(it) } }
            Column {
                LineRow(doc.columns, header = true)
                doc.lines.forEach { LineRow(it, header = false) }
            }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                doc.totals.forEach { KeyValue(it) }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(doc.totalPaid.first, color = Ink, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                    Text(doc.totalPaid.second, color = Ink, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                }
                doc.taxNote?.let { Text(it, color = Muted, style = MaterialTheme.typography.labelSmall, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.End) }
            }
            Text(doc.footer, color = Muted, style = MaterialTheme.typography.labelSmall, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
        }
        doc.stamp?.let {
            Text(
                it,
                color = Color.Red.copy(alpha = 0.35f),
                style = MaterialTheme.typography.displaySmall,
                fontWeight = FontWeight.Black,
                modifier = Modifier
                    .align(Alignment.Center)
                    .rotate(-18f)
                    .border(3.dp, Color.Red.copy(alpha = 0.35f), RoundedCornerShape(8.dp))
                    .padding(horizontal = 18.dp, vertical = 6.dp),
            )
        }
    }
}

@Composable
private fun Party(title: String, lines: List<Pair<String, String>>, modifier: Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(title.uppercase(), color = Muted, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
        lines.forEach { (k, v) ->
            Column {
                Text(k, color = Muted, style = MaterialTheme.typography.labelSmall)
                Text(v, color = Ink, style = MaterialTheme.typography.bodySmall)
            }
        }
    }
}

@Composable
private fun KeyValue(pair: Pair<String, String>) {
    Row {
        Text(pair.first, color = Muted, style = MaterialTheme.typography.bodySmall, modifier = Modifier.weight(1f))
        Spacer(Modifier.width(12.dp))
        Text(pair.second, color = Ink, style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.End)
    }
}

@Composable
private fun LineRow(cells: List<String>, header: Boolean) {
    val style = if (header) MaterialTheme.typography.labelSmall else MaterialTheme.typography.bodySmall
    val color = if (header) Muted else Ink
    Column {
        Row(Modifier.padding(vertical = 8.dp), verticalAlignment = Alignment.Top) {
            Text(cells[0], color = color, style = style, modifier = Modifier.weight(1f))
            Text(cells[1], color = color, style = style, textAlign = TextAlign.End, modifier = Modifier.width(36.dp))
            Text(cells[2], color = color, style = style, textAlign = TextAlign.End, modifier = Modifier.width(84.dp))
            Text(cells[3], color = color, style = style, textAlign = TextAlign.End, modifier = Modifier.width(84.dp))
        }
        Box(Modifier.fillMaxWidth().height(1.dp).background(Rule))
    }
}

// ---------------- Export ----------------

/** Draws the receipt onto a canvas (A4 width, 595 pt) for PDF and PNG export. */
object ReceiptExport {
    private const val WIDTH = 595f
    private const val PAD = 36f

    fun pdf(context: Context, doc: ReceiptDoc): File {
        val height = draw(null, doc)
        val pdf = PdfDocument()
        val page = pdf.startPage(PdfDocument.PageInfo.Builder(WIDTH.toInt(), height.toInt(), 1).create())
        draw(page.canvas, doc)
        pdf.finishPage(page)
        val file = file(context, "${doc.fileName}.pdf")
        file.outputStream().use { pdf.writeTo(it) }
        pdf.close()
        return file
    }

    fun png(context: Context, doc: ReceiptDoc): File {
        val scale = 2f
        val height = draw(null, doc)
        val bitmap = Bitmap.createBitmap((WIDTH * scale).toInt(), (height * scale).toInt(), Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.scale(scale, scale)
        draw(canvas, doc)
        val file = file(context, "${doc.fileName}.png")
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        bitmap.recycle()
        return file
    }

    private fun file(context: Context, name: String): File =
        File(context.cacheDir, "receipts").apply { mkdirs() }.let { File(it, name) }

    private fun paint(size: Float, color: Int = 0xFF000000.toInt(), bold: Boolean = false) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        textSize = size
        this.color = color
        typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
    }

    private val muted = 0xFF6B6B6B.toInt()
    private val rule = 0xFFDBDBDB.toInt()

    /** Lays out (and, with a canvas, draws) the receipt; returns the total height. */
    private fun draw(canvas: Canvas?, doc: ReceiptDoc): Float {
        canvas?.drawColor(0xFFFFFFFF.toInt())
        val contentWidth = WIDTH - PAD * 2
        var y = PAD

        fun text(s: String, p: TextPaint, x: Float, width: Float, align: Layout.Alignment = Layout.Alignment.ALIGN_NORMAL): Float {
            val layout = StaticLayout.Builder.obtain(s, 0, s.length, p, width.toInt().coerceAtLeast(1)).setAlignment(align).build()
            canvas?.let { c -> c.save(); c.translate(x, y); layout.draw(c); c.restore() }
            return layout.height.toFloat()
        }
        fun line() {
            canvas?.drawRect(PAD, y, WIDTH - PAD, y + 0.75f, Paint().apply { color = rule })
            y += 0.75f
        }
        fun keyValue(k: String, v: String, kp: TextPaint = paint(9.5f, muted), vp: TextPaint = paint(9.5f)) {
            val h1 = text(k, kp, PAD, contentWidth * 0.45f)
            val h2 = text(v, vp, PAD + contentWidth * 0.45f, contentWidth * 0.55f, Layout.Alignment.ALIGN_OPPOSITE)
            y += maxOf(h1, h2) + 6f
        }

        // Header
        val h1 = text(doc.company, paint(14f, bold = true), PAD, contentWidth * 0.6f)
        text(doc.number, paint(11f, bold = true), PAD + contentWidth * 0.6f, contentWidth * 0.4f, Layout.Alignment.ALIGN_OPPOSITE)
        y += h1 + 2f
        y += text(doc.title, paint(10.5f, muted), PAD, contentWidth) + 12f
        line(); y += 12f

        // Seller / buyer columns
        val colWidth = (contentWidth - 16f) / 2
        val top = y
        fun party(title: String, rows: List<Pair<String, String>>, x: Float): Float {
            y = top
            y += text(title.uppercase(), paint(8.5f, muted, bold = true), x, colWidth) + 4f
            rows.forEach { (k, v) ->
                y += text(k, paint(8f, muted), x, colWidth)
                y += text(v, paint(9.5f), x, colWidth) + 4f
            }
            return y
        }
        val end = maxOf(party(doc.sellerTitle, doc.seller, PAD), party(doc.buyerTitle, doc.buyer, PAD + colWidth + 16f))
        y = end + 8f
        line(); y += 12f

        doc.meta.forEach { keyValue(it.first, it.second) }
        y += 6f

        // Line items
        val widths = floatArrayOf(contentWidth - 36f - 84f - 84f, 36f, 84f, 84f)
        fun cells(values: List<String>, p: TextPaint) {
            var x = PAD
            var h = 0f
            values.forEachIndexed { i, v ->
                h = maxOf(h, text(v, p, x, widths[i], if (i == 0) Layout.Alignment.ALIGN_NORMAL else Layout.Alignment.ALIGN_OPPOSITE))
                x += widths[i]
            }
            y += h + 6f
            line(); y += 6f
        }
        cells(doc.columns, paint(8.5f, muted, bold = true))
        doc.lines.forEach { cells(it, paint(9.5f)) }
        y += 6f

        doc.totals.forEach { keyValue(it.first, it.second) }
        keyValue(doc.totalPaid.first, doc.totalPaid.second, paint(11f, bold = true), paint(14f, bold = true))
        doc.taxNote?.let { y += text(it, paint(8f, muted), PAD, contentWidth, Layout.Alignment.ALIGN_OPPOSITE) + 10f }
        y += 8f
        y += text(doc.footer, paint(8f, muted), PAD, contentWidth, Layout.Alignment.ALIGN_CENTER)

        doc.stamp?.let { stamp ->
            canvas?.let { c ->
                c.save()
                c.rotate(-18f, WIDTH / 2, y / 2)
                val p = paint(36f, 0x59FF0000, bold = true).apply { textAlign = Paint.Align.CENTER }
                c.drawText(stamp, WIDTH / 2, y / 2, p)
                c.restore()
            }
        }
        return y + PAD
    }
}

private fun shareFile(context: Context, file: File, mime: String) {
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.files", file)
    val intent = Intent(Intent.ACTION_SEND).apply {
        type = mime
        putExtra(Intent.EXTRA_STREAM, uri)
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    context.startActivity(Intent.createChooser(intent, file.name))
}
