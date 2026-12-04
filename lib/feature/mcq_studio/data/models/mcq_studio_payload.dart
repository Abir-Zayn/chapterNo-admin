// RPC wire-format mapper for save_mcq_studio_item: shapes the draft + save
// action into the p_payload jsonb map and parses the returned question row
// back into the McqQuestion entity.
import 'imports/mcq_studio_payload_imports.dart';

final class McqStudioPayload {
  const McqStudioPayload._();

  /// Builds the p_payload map sent to the save_mcq_studio_item RPC.
  static Map<String, dynamic> toRpcPayload({
    required McqStudioDraft draft,
    required McqStudioSaveAction action,
  }) {
    final statements = draft.statements
        .map((statement) => statement.trim())
        .where((statement) => statement.isNotEmpty)
        .toList();
    final yearText = draft.examYear?.trim() ?? '';
    return <String, dynamic>{
      'id': draft.id,
      'external_code': _blankToNull(draft.externalCode),
      'subject_id': draft.subjectId,
      'chapter_id': draft.chapterId,
      'topic_id': draft.topicId,
      'question_type': draft.questionType.dbValue,
      'title': draft.title.trim(),
      'statements': statements.isEmpty ? null : statements,
      'options': [
        for (final option in draft.options)
          {'key': option.key, 'text': option.text},
      ],
      'correct_option': draft.correctOption,
      'explanation': _blankToNull(draft.explanation),
      'difficulty': draft.difficulty.dbValue,
      'source_type': draft.sourceType.dbValue,
      'board_id': draft.boardId,
      'exam_year': yearText.isEmpty ? null : int.tryParse(yearText),
      'rights_status': draft.rightsStatus.dbValue,
      'status': action.status.dbValue,
      'is_verified': action.verifies,
      'stimulus': _stimulusPayload(draft),
    };
  }

  /// Link mode sends only the id (reuse as-is); create mode sends id (when
  /// editing the loaded stimulus) + content + media so the RPC upserts.
  static Map<String, dynamic>? _stimulusPayload(McqStudioDraft draft) {
    if (!draft.isStimulus) return null;
    if (draft.stimulusMode == McqStimulusMode.link) {
      return draft.stimulusId == null
          ? null
          : <String, dynamic>{'id': draft.stimulusId};
    }
    return <String, dynamic>{
      if (draft.stimulusId != null) 'id': draft.stimulusId,
      'content_bn': draft.stimulusContentBn.trim(),
      'media_url': draft.stimulusMediaUrl,
    };
  }

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// Parses the RPC result {question: {...}, stimulus: {...}?} into the
  /// saved question entity, or null on an unexpected shape.
  static McqQuestion? parseQuestion(dynamic result) {
    if (result is! Map) return null;
    final dynamic question = result['question'];
    if (question is! Map) return null;
    return McqQuestionModel.fromJson(Map<String, dynamic>.from(question));
  }
}
