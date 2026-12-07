/// Prefer whole minutes from the server. Decimal hours support older responses.
String workDuration(Object? hours, {Object? minutes}) {
  final exact = num.tryParse('$minutes');
  final decimal = num.tryParse('$hours');
  final total = exact?.isFinite == true
      ? exact!.floor()
      : decimal?.isFinite == true
      ? (decimal! * 60).round()
      : 0;
  final safe = total < 0 ? 0 : total;
  return '${safe ~/ 60} ч ${safe % 60} мин';
}
