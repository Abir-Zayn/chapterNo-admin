// Live + on-submit validation for the studio draft across all 3 NCTB
// formats, including Bijoy ANSI rejection mapped to the offending field.
import 'imports/mcq_studio_validator_imports.dart';

/// Result of validating a draft: a map of field key -> user-facing message.
/// Field keys: subject, chapter, title, statements, statement_i, options,
/// option_i, correctOption, stimulus, examYear, explanation.
class McqStudioValidation {
  const McqStudioValidation(this.fieldErrors);

  final Map<String, String> fieldErrors;

  bool get isValid => fieldErrors.isEmpty;
}

abstract final class McqStudioValidator {
  static const int _minYear = 1990;
  static const int _maxYear = 2100;

  static McqStudioValidation validate(McqStudioDraft draft) {
    final errors = <String, String>{};

    if (draft.subjectId == null) errors['subject'] = 'Select a subject.';
    if (draft.chapterId == null) errors['chapter'] = 'Select a chapter.';
    if (draft.title.trim().isEmpty) {
      errors['title'] = 'Enter the question stem.';
    }

    final filledOptions = draft.options
        .where((option) => option.text.trim().isNotEmpty)
        .toList();
    if (filledOptions.length < 2) {
      errors['options'] = 'At least 2 non-empty options are required.';
    }
    final keys = draft.options.map((option) => option.key).toList();
    if (keys.toSet().length != keys.length) {
      errors['options'] = 'Option keys must be unique.';
    }
    if (filledOptions.isNotEmpty &&
        !filledOptions.any((option) => option.key == draft.correctOption)) {
      errors['correctOption'] =
          'Mark the correct option (it must be non-empty).';
    }

    if (draft.questionType == McqQuestionType.multipleCompletion) {
      final statementCount = draft.statements
          .where((statement) => statement.trim().isNotEmpty)
          .length;
      if (statementCount < 2) {
        errors['statements'] =
            'Multiple-completion questions need at least 2 statements.';
      }
    }

    if (draft.questionType == McqQuestionType.stimulus) {
      if (draft.stimulusMode == McqStimulusMode.link) {
        if (draft.stimulusId == null) {
          errors['stimulus'] =
              'Pick an existing stimulus or switch to create mode.';
        }
      } else if (draft.stimulusContentBn.trim().isEmpty) {
        errors['stimulus'] = 'Write the stimulus passage in UTF-8 Bangla.';
      }
    }

    final yearText = draft.examYear?.trim() ?? '';
    if (yearText.isNotEmpty) {
      final year = int.tryParse(yearText);
      if (year == null || year < _minYear || year > _maxYear) {
        errors['examYear'] =
            'Exam year must be an integer between $_minYear and $_maxYear.';
      }
    }

    _checkBijoy(errors, 'title', draft.title);
    for (var i = 0; i < draft.statements.length; i++) {
      _checkBijoy(errors, 'statement_$i', draft.statements[i]);
    }
    if (draft.questionType == McqQuestionType.stimulus &&
        draft.stimulusMode == McqStimulusMode.create) {
      _checkBijoy(errors, 'stimulus', draft.stimulusContentBn);
    }
    for (var i = 0; i < draft.options.length; i++) {
      _checkBijoy(errors, 'option_$i', draft.options[i].text);
    }
    _checkBijoy(errors, 'explanation', draft.explanation);

    return McqStudioValidation(errors);
  }

  static void _checkBijoy(
    Map<String, String> errors,
    String field,
    String? text,
  ) {
    if (BijoyDetector.check(text) != null) {
      errors[field] =
          'Legacy Bijoy ANSI detected — re-enter this text in UTF-8 Bangla.';
    }
  }
}
