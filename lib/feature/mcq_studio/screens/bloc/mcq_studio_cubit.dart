// Cubit orchestrating the MCQ Studio: curriculum context loading with
// cascade resets, diagram upload, role-gated saving, and post-save reset.
// Pure draft edits live in mcq_studio_draft_editors.dart.
import 'imports/mcq_studio_cubit_imports.dart';

class McqStudioCubit extends Cubit<McqStudioState> {
  McqStudioCubit(
    this._repository,
    this._curriculumRepository, {
    this.questionId,
    AdminRole role = AdminRole.superAdmin,
  }) : super(McqStudioState(role: role));

  final McqStudioRepository _repository;
  final CurriculumRepository _curriculumRepository;
  final String? questionId;

  late final _load = LoadMcqForEditUseCase(_repository, _curriculumRepository);
  late final _save = SaveMcqStudioItemUseCase(_repository);
  late final _upload = UploadStimulusDiagramUseCase(_repository);

  Future<void> initialize() async {
    emit(state.copyWith(status: McqStudioLoadStatus.loading, clearError: true));
    try {
      final root = await _curriculumRepository.fetchRoot();
      final levelId = CurriculumListHelpers.pickPreferredId(
        state.selectedLevelId,
        root.levels.where((l) => !l.isArchived).map((l) => l.id).toList(),
      );
      final subjects = levelId == null
          ? const <Subject>[]
          : await _curriculumRepository.fetchSubjects(
              levelId: levelId,
              isActive: true,
            );
      emit(
        state.copyWith(
          levels: root.levels,
          boards: root.boards,
          subjects: subjects,
          selectedLevelId: levelId,
          clearSelectedLevel: levelId == null,
        ),
      );
      final questionId = this.questionId;
      if (questionId != null) {
        await _loadQuestion(questionId);
      } else {
        emitDraft(state.draft);
        emit(state.copyWith(status: McqStudioLoadStatus.ready));
      }
    } on AppFailure catch (failure) {
      _emitFailure(failure, status: McqStudioLoadStatus.error);
    }
  }

  Future<void> _loadQuestion(String questionId) async {
    final context = await _load(
      questionId,
      levels: state.levels,
      currentLevelId: state.selectedLevelId,
      currentSubjects: state.subjects,
    );
    if (context == null) {
      emit(
        state.copyWith(
          status: McqStudioLoadStatus.error,
          errorMessage: 'Question $questionId was not found.',
        ),
      );
      return;
    }
    final question = context.question;
    final draft = McqStudioDraft.fromQuestion(
      question,
      stimulus: context.stimulus,
    );
    emit(
      state.copyWith(
        status: McqStudioLoadStatus.ready,
        selectedLevelId: context.levelId,
        subjects: context.subjects,
        chapters: context.chapters,
        stimuli: context.stimuli,
        selectedSubjectId: question.subjectId,
        selectedChapterId: question.chapterId,
        selectedTopicId: question.topicId,
        draft: draft,
        loadedQuestion: question,
        fieldErrors: McqStudioValidator.validate(draft).fieldErrors,
      ),
    );
  }

  Future<void> selectLevel(String? levelId) async {
    if (levelId == state.selectedLevelId) return;
    final draft = state.draft
        .copyWith(
          clearSubjectId: true,
          clearChapterId: true,
          clearTopicId: true,
          clearBoardId: true,
        )
        .withoutStimulus();
    emit(
      state.copyWith(
        subjects: const [],
        chapters: const [],
        stimuli: const [],
        clearSelectedSubject: true,
        clearSelectedChapter: true,
        clearSelectedTopic: true,
        selectedLevelId: levelId,
        clearSelectedLevel: levelId == null,
        draft: draft,
        fieldErrors: McqStudioValidator.validate(draft).fieldErrors,
      ),
    );
    if (levelId == null) return;
    try {
      final subjects = await _curriculumRepository.fetchSubjects(
        levelId: levelId,
        isActive: true,
      );
      emit(state.copyWith(subjects: subjects));
    } on AppFailure catch (failure) {
      _emitFailure(failure);
    }
  }

  Future<void> selectSubject(String subjectId) async {
    final id = int.tryParse(subjectId);
    if (id == null || id == state.selectedSubjectId) return;
    final draft = state.draft
        .copyWith(subjectId: id, clearChapterId: true, clearTopicId: true)
        .withoutStimulus();
    emit(
      state.copyWith(
        chapters: const [],
        stimuli: const [],
        isLoadingChapters: true,
        selectedSubjectId: id,
        clearSelectedChapter: true,
        clearSelectedTopic: true,
        draft: draft,
        fieldErrors: McqStudioValidator.validate(draft).fieldErrors,
      ),
    );
    try {
      final chapters = await _curriculumRepository.fetchChaptersWithTopics(
        subjectId: subjectId,
      );
      emit(state.copyWith(chapters: chapters, isLoadingChapters: false));
    } on AppFailure catch (failure) {
      _emitFailure(failure);
      emit(state.copyWith(isLoadingChapters: false));
    }
  }

  Future<void> selectChapter(String chapterId) async {
    final id = int.tryParse(chapterId);
    if (id == null || id == state.selectedChapterId) return;
    final draft = state.draft
        .copyWith(chapterId: id, clearTopicId: true)
        .withoutStimulus();
    emit(
      state.copyWith(
        stimuli: const [],
        selectedChapterId: id,
        clearSelectedTopic: true,
        draft: draft,
        fieldErrors: McqStudioValidator.validate(draft).fieldErrors,
      ),
    );
    try {
      final stimuli = await _repository.fetchChapterStimuli(id);
      emit(state.copyWith(stimuli: stimuli));
    } on AppFailure catch (failure) {
      _emitFailure(failure);
    }
  }

  Future<void> uploadDiagram({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final chapterId = state.draft.chapterId;
    if (state.isUploading) return;
    if (chapterId == null) {
      emit(state.copyWith(errorMessage: 'Select a chapter before uploading.'));
      return;
    }
    emit(state.copyWith(isUploading: true, clearError: true));
    try {
      final url = await _upload(
        chapterId: chapterId,
        bytes: bytes,
        fileName: fileName,
      );
      emit(
        state.copyWith(
          isUploading: false,
          draft: state.draft.copyWith(stimulusMediaUrl: url),
        ),
      );
    } on AppFailure catch (failure) {
      _emitFailure(failure);
      emit(state.copyWith(isUploading: false));
    }
  }

  /// Validates + saves (create or update). Returns whether it succeeded.
  Future<bool> save(McqStudioSaveAction action) async {
    if (state.isSaving) return false;
    final allowed = action == McqStudioSaveAction.saveAndPublish
        ? state.canPublish
        : state.canSaveDraftOrSubmit;
    if (!allowed) return false;
    final validation = McqStudioValidator.validate(state.draft);
    if (!validation.isValid) {
      emit(
        state.copyWith(fieldErrors: validation.fieldErrors, clearError: true),
      );
      return false;
    }
    emit(state.copyWith(isSaving: true, clearError: true));
    try {
      final saved = await _save(draft: state.draft, action: action);
      final draft = state.draft.copyWith(
        id: saved.id,
        version: saved.version,
        stimulusId: saved.stimulusId,
        clearStimulusId: saved.stimulusId == null,
      );
      emit(
        state.copyWith(
          isSaving: false,
          loadedQuestion: saved,
          draft: draft,
          fieldErrors: McqStudioValidator.validate(draft).fieldErrors,
        ),
      );
      return true;
    } on AppFailure catch (failure) {
      _emitFailure(failure);
      emit(state.copyWith(isSaving: false));
      return false;
    }
  }

  /// Resets to a fresh create-mode draft, keeping the selected
  /// Subject/Chapter/Topic for fast consecutive authoring.
  void resetForNewQuestion() {
    final draft = McqStudioDraft.initial(
      subjectId: state.selectedSubjectId,
      chapterId: state.selectedChapterId,
      topicId: state.selectedTopicId,
    );
    emit(
      state.copyWith(
        draft: draft,
        clearLoadedQuestion: true,
        fieldErrors: McqStudioValidator.validate(draft).fieldErrors,
        clearError: true,
      ),
    );
  }

  void clearError() => emit(state.copyWith(clearError: true));

  /// Surfaces a UI-side error (e.g. an oversized picked file).
  void reportError(String message) =>
      emit(state.copyWith(errorMessage: message));

  /// Emits [draft] with freshly computed live field errors and topic sync.
  void emitDraft(McqStudioDraft draft) => emit(
    state.copyWith(
      draft: draft,
      selectedTopicId: draft.topicId,
      clearSelectedTopic: draft.topicId == null,
      fieldErrors: McqStudioValidator.validate(draft).fieldErrors,
    ),
  );

  void _emitFailure(AppFailure failure, {McqStudioLoadStatus? status}) => emit(
    state.copyWith(
      status: status,
      errorMessage: failure.message,
      errorStatusCode: failure.statusCode,
    ),
  );
}
