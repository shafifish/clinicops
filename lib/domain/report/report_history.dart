import 'report.dart';

/// FR10: newest first. Same date -> higher id first so the order is stable.
List<Report> sortNewestFirst(Iterable<Report> reports) {
  final list = reports.toList();
  list.sort((a, b) {
    final byDate = _day(b.date).compareTo(_day(a.date));
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  });
  return list;
}

/// FR10 filters. [from] and [to] are inclusive and compared by calendar day.
List<Report> filterReports(
  Iterable<Report> reports, {
  ReportKind? kind,
  DateTime? from,
  DateTime? to,
}) {
  return sortNewestFirst(
    reports.where((r) {
      if (kind != null && r.kind != kind) return false;
      if (from != null && _day(r.date).isBefore(_day(from))) return false;
      if (to != null && _day(r.date).isAfter(_day(to))) return false;
      return true;
    }),
  );
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
