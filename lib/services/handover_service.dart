
import 'package:cloud_firestore/cloud_firestore.dart';

/// A saved shift handover.
class HandoverRecord {
  const HandoverRecord({
    required this.id,
    required this.shift,
    required this.notes,
    required this.selectedTasks,
    required this.createdBy,
    required this.createdAt,
  });

  final String id;
  final String shift;
  final String notes;
  final List<Map<String, dynamic>> selectedTasks;
  final String createdBy;
  final DateTime createdAt;

  factory HandoverRecord.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data()!;

    final rawTasks = data['selectedTasks'] as List<dynamic>? ?? [];

    return HandoverRecord(
      id: doc.id,
      shift: data['shift'] as String? ?? '',
      notes: data['notes'] as String? ?? '',
      selectedTasks: rawTasks
          .map((task) => Map<String, dynamic>.from(task as Map))
          .toList(),
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ??
          DateTime.now(),
    );
  }
}

/// Handles saving and retrieving handovers in Firestore.
class HandoverService {
  HandoverService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _handovers =>
      _db.collection('handovers');

  /// Saves a handover and returns its Firestore document ID.
  Future<String> saveHandover({
    required String shift,
    required String notes,
    required List<Map<String, dynamic>> selectedTasks,
    required String createdBy,
  }) async {
    final cleanNotes = notes.trim();

    if (cleanNotes.isEmpty && selectedTasks.isEmpty) {
      throw ArgumentError(
        'Enter handover notes or select at least one unfinished task.',
      );
    }

    if (createdBy.trim().isEmpty) {
      throw ArgumentError('A signed-in user is required.');
    }

    final doc = await _handovers.add({
      'shift': shift,
      'notes': cleanNotes,
      'selectedTasks': selectedTasks,
      'createdBy': createdBy,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return doc.id;
  }

  /// Watches saved handovers, newest first.
  Stream<List<HandoverRecord>> watchHandovers() {
    return _handovers
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(HandoverRecord.fromDoc)
              .toList(),
        );
  }
}
