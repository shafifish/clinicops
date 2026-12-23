/// Daily activity model for FR5. Plain Dart, no Flutter.
library;

/// Why a draft activity cannot be saved (FR5 exceptions).
enum ActivityProblem {
  missingType,
  missingDescription,
}

extension ActivityProblemMessage on ActivityProblem {
  String get message => switch (this) {
        ActivityProblem.missingType => 'Choose an activity type',
        ActivityProblem.missingDescription => 'Enter a description',
      };
}

/// One recorded activity (FR5).
///
/// [date] is the day it happened; [recordedAt] is when it was saved. [author]
/// is kept for the activity list (FR5 acceptance criterion 2) but is never
/// sent to the AI, because [toAiRow] only exposes the allow-listed fields
/// (NFR12).
class Activity {
  const Activity({
    required this.id,
    required this.date,
    required this.type,
    required this.description,
    required this.author,
    required this.recordedAt,
    this.time,
    this.notes,
  });

  final String id;

  /// The day the activity is for. Time of day is ignored.
  final DateTime date;
  final String type;
  final String description;
  final String author;
  final DateTime recordedAt;

  /// Optional clock time, such as "09:15" (FR5 input: time is optional).
  final String? time;
  final String? notes;

  /// The day part of [date], so activities can be grouped and compared
  /// without the time of day getting in the way.
  DateTime get day => DateTime(date.year, date.month, date.day);

  /// Checks a draft before it is saved. Empty list means it can be saved.
  ///
  /// FR5 names a blank description as the exception; acceptance criterion 1
  /// also requires a type, so both are checked here.
  static List<ActivityProblem> validate({
    required String type,
    required String description,
  }) {
    return [
      if (type.trim().isEmpty) ActivityProblem.missingType,
      if (description.trim().isEmpty) ActivityProblem.missingDescription,
    ];
  }

  /// The row sent to the AI payload builder.
  ///
  /// The keys must stay exactly `AiPayloadBuilder.activityKeys`. Anything not
  /// on that list is dropped silently, so `author` and `notes` never leave the
  /// app. `time` is left out when it was not recorded, rather than invented.
  Map<String, Object?> toAiRow() => {
        if (time != null) 'time': time,
        'type': type,
        'description': description,
      };

  Activity copyWith({String? type, String? description, String? notes}) {
    return Activity(
      id: id,
      date: date,
      type: type ?? this.type,
      description: description ?? this.description,
      author: author,
      recordedAt: recordedAt,
      time: time,
      notes: notes ?? this.notes,
    );
  }
}

/// The activity types offered in the FR5 dropdown.
///
/// The SRS requires a type and rejects a blank one, but never lists the
/// allowed values (SDS table 16, activities.activityType is marked NOT
/// DECIDED). These are taken from the prototype's own types plus the clinic
/// tasks named in the client meeting, and are kept here so the team can agree
/// one list in one place.
const activityTypes = <String>[
  'Delivery',
  'Restock',
  'Stock count',
  'Maintenance',
  'Patient care',
  'Note',
];
