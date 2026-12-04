// Authoring draft for one MCQ across the 3 NCTB formats: context ids,
// stem/statements/options, metadata, and stimulus content or link.
// Mirrors an editable McqQuestion without any persistence concerns.
import 'imports/mcq_studio_draft_imports.dart';

class McqStudioDraft extends Equatable {
  const McqStudioDraft({
    this.id,
    this.version = 1,
    this.externalCode,
    required this.questionType,
    this.title = '',
    this.statements = const [],
    this.options = const [],
    this.correctOption = 'A',
    this.explanation = '',
    this.subjectId,
    this.chapterId,
    this.topicId,
    this.difficulty = McqDifficulty.l2,
    this.sourceType = McqSourceType.curated,
    this.boardId,
    this.examYear,
    this.rightsStatus = McqRightsStatus.internal,
    this.stimulusMode = McqStimulusMode.create,
    this.stimulusId,
    this.stimulusContentBn = '',
    this.stimulusMediaUrl,
  });

  /// Fresh create-mode draft with the standard 4 empty options.
  factory McqStudioDraft.initial({
    int? subjectId,
    int? chapterId,
    int? topicId,
  }) => McqStudioDraft(
    questionType: McqQuestionType.simple,
    subjectId: subjectId,
    chapterId: chapterId,
    topicId: topicId,
    options: defaultOptions,
    correctOption: 'A',
  );

  /// Edit-mode draft from a saved [question] and its linked stimulus.
  factory McqStudioDraft.fromQuestion(
    McqQuestion question, {
    QuestionStimulus? stimulus,
  }) => McqStudioDraft(
    id: question.id,
    version: question.version,
    externalCode: question.externalCode,
    questionType: question.questionType,
    title: question.title,
    statements: question.statements,
    options: question.options,
    correctOption: question.correctOption,
    explanation: question.explanation ?? '',
    subjectId: question.subjectId,
    chapterId: question.chapterId,
    topicId: question.topicId,
    difficulty: question.difficulty,
    sourceType: question.sourceType,
    boardId: question.boardId,
    examYear: question.examYear?.toString(),
    rightsStatus: question.rightsStatus,
    stimulusId: stimulus?.id,
    stimulusContentBn: stimulus?.contentBn ?? '',
    stimulusMediaUrl: stimulus?.mediaUrl,
  );

  static const List<McqOption> defaultOptions = [
    McqOption(key: 'A', text: ''),
    McqOption(key: 'B', text: ''),
    McqOption(key: 'C', text: ''),
    McqOption(key: 'D', text: ''),
  ];

  final String? id;
  final int version;
  final String? externalCode;
  final McqQuestionType questionType;
  final String title;
  final List<String> statements;
  final List<McqOption> options;
  final String correctOption;
  final String explanation;
  final int? subjectId;
  final int? chapterId;
  final int? topicId;
  final McqDifficulty difficulty;
  final McqSourceType sourceType;
  final String? boardId;
  final String? examYear;
  final McqRightsStatus rightsStatus;
  final McqStimulusMode stimulusMode;
  final String? stimulusId;
  final String stimulusContentBn;
  final String? stimulusMediaUrl;

  bool get isNew => id == null;
  bool get isStimulus => questionType == McqQuestionType.stimulus;

  /// Legacy imported questions keep numeric ('1'..'4') option keys.
  bool get usesNumericKeys =>
      options.isNotEmpty && int.tryParse(options.first.key) != null;

  McqStudioDraft copyWith({
    String? id,
    bool clearId = false,
    int? version,
    String? externalCode,
    bool clearExternalCode = false,
    McqQuestionType? questionType,
    String? title,
    List<String>? statements,
    List<McqOption>? options,
    String? correctOption,
    String? explanation,
    int? subjectId,
    bool clearSubjectId = false,
    int? chapterId,
    bool clearChapterId = false,
    int? topicId,
    bool clearTopicId = false,
    McqDifficulty? difficulty,
    McqSourceType? sourceType,
    String? boardId,
    bool clearBoardId = false,
    String? examYear,
    bool clearExamYear = false,
    McqRightsStatus? rightsStatus,
    McqStimulusMode? stimulusMode,
    String? stimulusId,
    bool clearStimulusId = false,
    String? stimulusContentBn,
    String? stimulusMediaUrl,
    bool clearStimulusMediaUrl = false,
  }) {
    return McqStudioDraft(
      id: clearId ? null : (id ?? this.id),
      version: version ?? this.version,
      externalCode: clearExternalCode
          ? null
          : (externalCode ?? this.externalCode),
      questionType: questionType ?? this.questionType,
      title: title ?? this.title,
      statements: statements ?? this.statements,
      options: options ?? this.options,
      correctOption: correctOption ?? this.correctOption,
      explanation: explanation ?? this.explanation,
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      chapterId: clearChapterId ? null : (chapterId ?? this.chapterId),
      topicId: clearTopicId ? null : (topicId ?? this.topicId),
      difficulty: difficulty ?? this.difficulty,
      sourceType: sourceType ?? this.sourceType,
      boardId: clearBoardId ? null : (boardId ?? this.boardId),
      examYear: clearExamYear ? null : (examYear ?? this.examYear),
      rightsStatus: rightsStatus ?? this.rightsStatus,
      stimulusMode: stimulusMode ?? this.stimulusMode,
      stimulusId: clearStimulusId ? null : (stimulusId ?? this.stimulusId),
      stimulusContentBn: stimulusContentBn ?? this.stimulusContentBn,
      stimulusMediaUrl: clearStimulusMediaUrl
          ? null
          : (stimulusMediaUrl ?? this.stimulusMediaUrl),
    );
  }

  McqStudioDraft withoutStimulus() => copyWith(
    clearStimulusId: true,
    clearStimulusMediaUrl: true,
    stimulusContentBn: '',
  );

  @override
  List<Object?> get props => [
    id,
    version,
    externalCode,
    questionType,
    title,
    statements,
    options,
    correctOption,
    explanation,
    subjectId,
    chapterId,
    topicId,
    difficulty,
    sourceType,
    boardId,
    examYear,
    rightsStatus,
    stimulusMode,
    stimulusId,
    stimulusContentBn,
    stimulusMediaUrl,
  ];
}
