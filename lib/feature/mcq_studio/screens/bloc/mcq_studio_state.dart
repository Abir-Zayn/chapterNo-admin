// Immutable state for the MCQ Studio screen: load phase, curriculum lists,
// selections, the editable draft, chapter stimuli, live validation errors,
// and role-gated save affordances.
import 'imports/mcq_studio_state_imports.dart';

class McqStudioState extends Equatable {
  const McqStudioState({
    this.status = McqStudioLoadStatus.initial,
    this.role = AdminRole.superAdmin,
    this.levels = const [],
    this.boards = const [],
    this.subjects = const [],
    this.chapters = const [],
    this.stimuli = const [],
    this.selectedLevelId,
    this.selectedSubjectId,
    this.selectedChapterId,
    this.selectedTopicId,
    this.draft = _initialDraft,
    this.loadedQuestion,
    this.isLoadingChapters = false,
    this.isUploading = false,
    this.isSaving = false,
    this.fieldErrors = const {},
    this.errorMessage,
    this.errorStatusCode,
  });

  /// Create-mode draft with the standard 4 empty option slots.
  static const McqStudioDraft _initialDraft = McqStudioDraft(
    questionType: McqQuestionType.simple,
    options: McqStudioDraft.defaultOptions,
    correctOption: 'A',
  );

  final McqStudioLoadStatus status;
  final AdminRole role;
  final List<EducationLevel> levels;
  final List<Board> boards;
  final List<Subject> subjects;
  final List<Chapter> chapters;
  final List<QuestionStimulus> stimuli;
  final String? selectedLevelId;
  final int? selectedSubjectId;
  final int? selectedChapterId;
  final int? selectedTopicId;
  final McqStudioDraft draft;
  final McqQuestion? loadedQuestion;
  final bool isLoadingChapters;
  final bool isUploading;
  final bool isSaving;
  final Map<String, String> fieldErrors;
  final String? errorMessage;
  final int? errorStatusCode;

  List<Chapter> get activeChapters =>
      chapters.where((chapter) => !chapter.isArchived).toList();

  List<Board> get boardsForLevel => boards
      .where(
        (board) =>
            !board.isArchived &&
            (selectedLevelId == null ||
                board.educationLevelId == selectedLevelId),
      )
      .toList();

  List<Topic> get topicsForSelectedChapter {
    final chapterId = selectedChapterId;
    if (chapterId == null) return const [];
    for (final chapter in activeChapters) {
      if (int.tryParse(chapter.id) == chapterId) {
        return chapter.topics.where((topic) => !topic.isArchived).toList();
      }
    }
    return const [];
  }

  /// The stimulus selected in link mode, resolved from the chapter list.
  QuestionStimulus? get linkedStimulus {
    if (draft.stimulusMode != McqStimulusMode.link ||
        draft.stimulusId == null) {
      return null;
    }
    for (final stimulus in stimuli) {
      if (stimulus.id == draft.stimulusId) return stimulus;
    }
    return null;
  }

  /// Editors cannot touch already published/verified questions (0003 gate).
  bool get isFrozenForEditor =>
      role == AdminRole.editor && (loadedQuestion?.isFrozenForEditor ?? false);

  /// Reviewers align with the 0003 INSERT policy: no brand-new questions.
  bool get canCreate => role != AdminRole.reviewer;

  bool get canSaveDraftOrSubmit =>
      !isFrozenForEditor && (draft.isNew ? canCreate : true);

  bool get canPublish =>
      (role == AdminRole.reviewer || role == AdminRole.superAdmin) &&
      (draft.isNew ? canCreate : true);

  McqStudioState copyWith({
    McqStudioLoadStatus? status,
    AdminRole? role,
    List<EducationLevel>? levels,
    List<Board>? boards,
    List<Subject>? subjects,
    List<Chapter>? chapters,
    List<QuestionStimulus>? stimuli,
    String? selectedLevelId,
    bool clearSelectedLevel = false,
    int? selectedSubjectId,
    bool clearSelectedSubject = false,
    int? selectedChapterId,
    bool clearSelectedChapter = false,
    int? selectedTopicId,
    bool clearSelectedTopic = false,
    McqStudioDraft? draft,
    McqQuestion? loadedQuestion,
    bool clearLoadedQuestion = false,
    bool? isLoadingChapters,
    bool? isUploading,
    bool? isSaving,
    Map<String, String>? fieldErrors,
    String? errorMessage,
    int? errorStatusCode,
    bool clearError = false,
  }) {
    return McqStudioState(
      status: status ?? this.status,
      role: role ?? this.role,
      levels: levels ?? this.levels,
      boards: boards ?? this.boards,
      subjects: subjects ?? this.subjects,
      chapters: chapters ?? this.chapters,
      stimuli: stimuli ?? this.stimuli,
      selectedLevelId: clearSelectedLevel
          ? null
          : (selectedLevelId ?? this.selectedLevelId),
      selectedSubjectId: clearSelectedSubject
          ? null
          : (selectedSubjectId ?? this.selectedSubjectId),
      selectedChapterId: clearSelectedChapter
          ? null
          : (selectedChapterId ?? this.selectedChapterId),
      selectedTopicId: clearSelectedTopic
          ? null
          : (selectedTopicId ?? this.selectedTopicId),
      draft: draft ?? this.draft,
      loadedQuestion: clearLoadedQuestion
          ? null
          : (loadedQuestion ?? this.loadedQuestion),
      isLoadingChapters: isLoadingChapters ?? this.isLoadingChapters,
      isUploading: isUploading ?? this.isUploading,
      isSaving: isSaving ?? this.isSaving,
      fieldErrors: fieldErrors ?? this.fieldErrors,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorStatusCode: clearError
          ? null
          : (errorStatusCode ?? this.errorStatusCode),
    );
  }

  @override
  List<Object?> get props => [
    status,
    role,
    levels,
    boards,
    subjects,
    chapters,
    stimuli,
    selectedLevelId,
    selectedSubjectId,
    selectedChapterId,
    selectedTopicId,
    draft,
    loadedQuestion,
    isLoadingChapters,
    isUploading,
    isSaving,
    fieldErrors,
    errorMessage,
    errorStatusCode,
  ];
}
