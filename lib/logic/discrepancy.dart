enum DiscrepancyStatus { shortage, excess, none }

extension DiscrepancyLabel on DiscrepancyStatus {
  String get label => switch (this) {
        DiscrepancyStatus.shortage => 'Shortage',
        DiscrepancyStatus.excess => 'Excess',
        DiscrepancyStatus.none => 'No discrepancy',
      };
}

class DiscrepancyResult {
  final int difference;
  final DiscrepancyStatus status;
  const DiscrepancyResult(this.difference, this.status);
}

/// FR3: difference = actual - expected. Returns null if either value is missing/invalid.
DiscrepancyResult? calculateDiscrepancy(int? expected, int? actual) {
  if (expected == null || actual == null || expected < 0 || actual < 0) return null;
  final d = actual - expected;
  return DiscrepancyResult(
    d,
    d < 0 ? DiscrepancyStatus.shortage : d > 0 ? DiscrepancyStatus.excess : DiscrepancyStatus.none,
  );
}

/// FR1/FR2: whole number, 0 or more. Returns null if invalid.
int? parseQuantity(Object? raw) {
  if (raw == null) return null;
  if (raw is int) return raw >= 0 ? raw : null;
  if (raw is double) {
    return (raw >= 0 && raw == raw.truncateToDouble()) ? raw.toInt() : null;
  }
  final s = raw.toString().trim();
  if (!RegExp(r'^\d{1,9}$').hasMatch(s)) return null;
  return int.tryParse(s);
}
