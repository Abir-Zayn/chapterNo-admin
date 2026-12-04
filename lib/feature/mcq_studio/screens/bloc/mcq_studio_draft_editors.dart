// Pure draft edits for the studio, as an extension on McqStudioCubit:
// format switching, statements, options, metadata, and stimulus fields.
// Every edit re-runs live validation through emitDraft.
import 'imports/mcq_studio_draft_editors_imports.dart';

extension McqStudioDraftEditors on McqStudioCubit {
  void selectTopic(String? topicId) {
    final id = topicId == null ? null : int.tryParse(topicId);
    emitDraft(state.draft.copyWith(topicId: id, clearTopicId: id == null));
  }

  void setQuestionType(McqQuestionType type) {
    var draft = state.draft.copyWith(questionType: type);
    if (type == McqQuestionType.simple) {
      draft = draft.copyWith(statements: const []);
    } else if (type == McqQuestionType.multipleCompletion &&
        draft.statements.isEmpty) {
      draft = draft.copyWith(statements: const ['', '', '']);
    }
    if (type != McqQuestionType.stimulus) {
      draft = draft.copyWith(
        clearStimulusId: true,
        clearStimulusMediaUrl: true,
        stimulusContentBn: '',
      );
    }
    if (draft.options.length < 4) {
      final options = [...draft.options];
      while (options.length < 4) {
        options.add(McqOption(key: _nextKey(options), text: ''));
      }
      draft = draft.copyWith(options: options);
    }
    emitDraft(draft);
  }

  void setTitle(String title) => emitDraft(state.draft.copyWith(title: title));

  void setExplanation(String explanation) =>
      emitDraft(state.draft.copyWith(explanation: explanation));

  void updateStatement(int index, String text) {
    final statements = state.draft.statements;
    if (index < 0 || index >= statements.length) return;
    emitDraft(
      state.draft.copyWith(statements: [...statements]..[index] = text),
    );
  }

  void addStatement() => emitDraft(
    state.draft.copyWith(statements: [...state.draft.statements, '']),
  );

  void removeStatement(int index) {
    final statements = state.draft.statements;
    final minCount =
        state.draft.questionType == McqQuestionType.multipleCompletion ? 2 : 0;
    if (index < 0 ||
        index >= statements.length ||
        statements.length <= minCount) {
      return;
    }
    emitDraft(
      state.draft.copyWith(statements: [...statements]..removeAt(index)),
    );
  }

  void moveStatement(int index, int delta) {
    final statements = state.draft.statements;
    final target = index + delta;
    if (index < 0 ||
        index >= statements.length ||
        target < 0 ||
        target >= statements.length) {
      return;
    }
    final updated = [...statements]
      ..removeAt(index)
      ..insert(target, statements[index]);
    emitDraft(state.draft.copyWith(statements: updated));
  }

  /// One-click helper: the 4 standard combination options for statements
  /// i/ii/iii, keys kept in the draft's existing style.
  void fillStandardCombinationOptions() {
    final numeric = state.draft.usesNumericKeys;
    String keyAt(int index) =>
        numeric ? '${index + 1}' : String.fromCharCode(65 + index);
    emitDraft(
      state.draft.copyWith(
        options: [
          McqOption(key: keyAt(0), text: 'i ও ii'),
          McqOption(key: keyAt(1), text: 'i ও iii'),
          McqOption(key: keyAt(2), text: 'ii ও iii'),
          McqOption(key: keyAt(3), text: 'i, ii ও iii'),
        ],
        correctOption: keyAt(0),
      ),
    );
  }

  void updateOption(int index, String text) {
    final options = state.draft.options;
    if (index < 0 || index >= options.length) return;
    emitDraft(
      state.draft.copyWith(
        options: [...options]
          ..[index] = McqOption(key: options[index].key, text: text),
      ),
    );
  }

  void addOption() {
    final options = state.draft.options;
    if (options.length >= 6) return;
    emitDraft(
      state.draft.copyWith(
        options: [
          ...options,
          McqOption(key: _nextKey(options), text: ''),
        ],
      ),
    );
  }

  void removeOption(int index) {
    final options = state.draft.options;
    if (options.length <= 2 || index < 0 || index >= options.length) return;
    final updated = [...options]..removeAt(index);
    final correct = state.draft.correctOption == options[index].key
        ? updated.first.key
        : state.draft.correctOption;
    emitDraft(state.draft.copyWith(options: updated, correctOption: correct));
  }

  void setCorrectOption(String key) =>
      emitDraft(state.draft.copyWith(correctOption: key));

  void setDifficulty(McqDifficulty difficulty) =>
      emitDraft(state.draft.copyWith(difficulty: difficulty));

  void setSourceType(McqSourceType sourceType) {
    var draft = state.draft.copyWith(sourceType: sourceType);
    if (sourceType != McqSourceType.board) {
      draft = draft.copyWith(clearBoardId: true, clearExamYear: true);
    }
    emitDraft(draft);
  }

  void setBoardId(String? boardId) => emitDraft(
    state.draft.copyWith(boardId: boardId, clearBoardId: boardId == null),
  );

  void setExamYear(String examYear) =>
      emitDraft(state.draft.copyWith(examYear: examYear));

  void setRightsStatus(McqRightsStatus rightsStatus) =>
      emitDraft(state.draft.copyWith(rightsStatus: rightsStatus));

  void setExternalCode(String externalCode) =>
      emitDraft(state.draft.copyWith(externalCode: externalCode));

  void setStimulusMode(McqStimulusMode mode) {
    var draft = state.draft.copyWith(stimulusMode: mode);
    final linked = state.linkedStimulus;
    // A linked stimulus other than the question's own is shared: copy its
    // text but drop the id so saving inserts a new row instead of editing it.
    if (mode == McqStimulusMode.create &&
        linked != null &&
        draft.stimulusId != state.loadedQuestion?.stimulusId) {
      draft = draft.copyWith(
        clearStimulusId: true,
        stimulusContentBn: linked.contentBn,
        stimulusMediaUrl: linked.mediaUrl,
      );
    }
    emitDraft(draft);
  }

  void setStimulusId(String? stimulusId) => emitDraft(
    state.draft.copyWith(
      stimulusId: stimulusId,
      clearStimulusId: stimulusId == null,
    ),
  );

  void setStimulusContent(String content) =>
      emitDraft(state.draft.copyWith(stimulusContentBn: content));

  void removeDiagram() =>
      emitDraft(state.draft.copyWith(clearStimulusMediaUrl: true));
}

/// First unused option key in the draft's style ('A'..'Z' or '1'..'26').
String _nextKey(List<McqOption> options) {
  final used = options.map((o) => o.key).toSet();
  final numeric = options.isNotEmpty && int.tryParse(options.first.key) != null;
  for (var i = 0; i < 26; i++) {
    final candidate = numeric ? '${i + 1}' : String.fromCharCode(65 + i);
    if (!used.contains(candidate)) return candidate;
  }
  return '${options.length + 1}';
}
