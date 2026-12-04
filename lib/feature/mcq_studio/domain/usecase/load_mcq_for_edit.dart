// Loads a question with its linked stimulus for studio edit mode, plus the
// curriculum context it lives in (level, subjects, chapters, chapter stimuli)
// so the cascading pickers open pre-selected.
import 'imports/load_mcq_for_edit_imports.dart';

/// Everything the studio needs to open an existing question for editing.
typedef McqEditContext = ({
  McqQuestion question,
  QuestionStimulus? stimulus,
  String? levelId,
  List<Subject> subjects,
  List<Chapter> chapters,
  List<QuestionStimulus> stimuli,
});

class LoadMcqForEditUseCase {
  const LoadMcqForEditUseCase(this._repository, this._curriculumRepository);

  final McqStudioRepository _repository;
  final CurriculumRepository _curriculumRepository;

  /// Returns null when the question does not exist. [currentSubjects] are
  /// the already-loaded subjects of [currentLevelId]; other active [levels]
  /// are scanned only when the question's subject is not among them.
  Future<McqEditContext?> call(
    String questionId, {
    required List<EducationLevel> levels,
    String? currentLevelId,
    List<Subject> currentSubjects = const [],
  }) async {
    final bundle = await _repository.loadMcqForEdit(questionId);
    if (bundle == null) return null;
    final question = bundle.question;

    bool hasSubject(List<Subject> list) =>
        list.any((s) => int.tryParse(s.id) == question.subjectId);
    var levelId = currentLevelId;
    var subjects = currentSubjects;
    // shortcut: linear scan over levels, fine while there are only a few.
    if (!hasSubject(subjects)) {
      for (final level in levels.where((l) => !l.isArchived)) {
        final candidates = await _curriculumRepository.fetchSubjects(
          levelId: level.id,
          isActive: true,
        );
        if (hasSubject(candidates)) {
          levelId = level.id;
          subjects = candidates;
          break;
        }
      }
    }
    final chapters = await _curriculumRepository.fetchChaptersWithTopics(
      subjectId: question.subjectId.toString(),
    );
    final stimuli = await _repository.fetchChapterStimuli(question.chapterId);
    return (
      question: question,
      stimulus: bundle.stimulus,
      levelId: levelId,
      subjects: subjects,
      chapters: chapters,
      stimuli: stimuli,
    );
  }
}
