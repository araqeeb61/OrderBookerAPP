import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

String generateId([String prefix = 'id']) => '${prefix}_${_uuid.v4()}';

String formatProductCode(String prefix, int seq) {
  final clean = (prefix.trim().isEmpty ? 'PRD-' : prefix.trim()).toUpperCase();
  final normalized = clean.endsWith('-') ? clean : '$clean-';
  return '$normalized${seq.toString().padLeft(4, '0')}';
}

String formatReceiptNo(String prefix, int seq, [DateTime? date]) {
  final clean = (prefix.trim().isEmpty ? 'RCP-' : prefix.trim()).toUpperCase();
  final normalized = clean.endsWith('-') ? clean : '$clean-';
  final year = (date ?? DateTime.now()).year;
  return '$normalized$year-${seq.toString().padLeft(4, '0')}';
}

double roundMoney(double val) {
  if (val.isNaN || val.isInfinite) return 0;
  return (val * 100).roundToDouble() / 100;
}

String formatCurrency(double amount, [String symbol = r'$']) {
  final safe = (amount.isNaN || amount.isInfinite) ? 0.0 : amount;
  final isInt = safe == safe.roundToDouble();
  final formatter = NumberFormat(isInt ? '#,##0' : '#,##0.00');
  final formatted = formatter.format(safe.abs());
  final sign = safe < 0 ? '-' : '';
  final needsSpace = symbol.length > 1 && RegExp(r'[a-zA-Z]').hasMatch(symbol);
  return '$sign$symbol${needsSpace ? ' ' : ''}$formatted';
}

String formatDateTime(String iso) {
  final date = DateTime.tryParse(iso)?.toLocal();
  if (date == null) return iso;
  return DateFormat('MMM d, y · h:mm a').format(date);
}

String formatDateShort(String iso) {
  final date = DateTime.tryParse(iso)?.toLocal();
  if (date == null) return iso;
  return DateFormat('MMM d, y').format(date);
}

class DiscountResult {
  final double discountAmount;
  final double discountPercent;
  const DiscountResult({
    required this.discountAmount,
    required this.discountPercent,
  });
}

DiscountResult calculateDiscount(double originalPrice, double soldPrice) {
  final orig = roundMoney(originalPrice < 0 ? 0 : originalPrice);
  final sold = roundMoney(soldPrice < 0 ? 0 : soldPrice);
  final discountAmount = roundMoney(orig - sold);
  final discountPercent = orig > 0 ? roundMoney((discountAmount / orig) * 100) : 0.0;
  return DiscountResult(
    discountAmount: discountAmount,
    discountPercent: discountPercent,
  );
}

String derivePaymentStatus(double totalPaid, double soldPrice) {
  final paid = roundMoney(totalPaid);
  final total = roundMoney(soldPrice);
  if (total <= 0 || paid >= total - 0.009) return 'paid';
  if (paid > 0) return 'advance';
  return 'pending';
}

String getPaymentStatusLabel(String status) {
  if (status == 'paid') return 'Fully Paid';
  if (status == 'advance') return 'Advance Paid';
  return 'Unpaid';
}

String localDateKey(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return iso.length >= 10 ? iso.substring(0, 10) : iso;
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$m-$day';
}

String csvEscape(Object? val) {
  final str = val == null ? '' : val.toString();
  if (str.contains(',') || str.contains('"') || str.contains('\n') || str.contains('\r')) {
    return '"${str.replaceAll('"', '""')}"';
  }
  return str;
}
