// question_stimuli row mapper: parses PostgREST/RPC maps into the domain
// QuestionStimulus entity (snake_case keys, tolerant of nulls).
import 'imports/question_stimulus_model_imports.dart';

final class QuestionStimulusModel {
  const QuestionStimulusModel._();

  static QuestionStimulus fromJson(Map<String, dynamic> json) {
    final dynamic archivedAt = json['archived_at'];
    return QuestionStimulus(
      id: '${json['id']}',
      // chapter_id is NOT NULL in the schema; 0 guards corrupt rows only.
      chapterId: _parseInt(json['chapter_id']) ?? 0,
      topicId: _parseInt(json['topic_id']),
      contentBn: '${json['content_bn'] ?? ''}',
      mediaUrl: json['media_url'] == null ? null : '${json['media_url']}',
      archivedAt: archivedAt == null ? null : DateTime.tryParse('$archivedAt'),
    );
  }

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
