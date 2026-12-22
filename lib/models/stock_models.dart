import 'package:cloud_firestore/cloud_firestore.dart';
import '../logic/discrepancy.dart';

class ExpectedItem {
  final String id, medicineName;
  final int expectedQuantity;
  const ExpectedItem(this.id, this.medicineName, this.expectedQuantity);
  factory ExpectedItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      ExpectedItem(d.id, d['medicineName'] as String, d['expectedQuantity'] as int);
}

class CountEntry {
  final String id, medicineName;
  final int expectedQuantity, countedQuantity, difference;
  final DiscrepancyStatus status;
  const CountEntry(this.id, this.medicineName, this.expectedQuantity, this.countedQuantity,
      this.difference, this.status);
  factory CountEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) => CountEntry(
        d.id,
        d['medicineName'] as String,
        d['expectedQuantity'] as int,
        d['countedQuantity'] as int,
        d['difference'] as int,
        DiscrepancyStatus.values.byName(d['status'] as String),
      );
}
