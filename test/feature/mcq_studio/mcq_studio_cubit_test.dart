// Cubit tests for the MCQ Studio: context loading with cascading resets,
// edit-mode loading, NCTB format switching, role-gated saving, and
// diagram uploads. Repositories are mocked — no network calls.
import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:chapterno_admin/core/error/app_failure.dart';
import 'package:chapterno_admin/feature/auth/types/admin_role.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/board.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/chapter.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/curriculum_root.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/education_level.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/subject.dart';
import 'package:chapterno_admin/feature/curriculum/domain/repositories/curriculum_repository.dart';
import 'package:chapterno_admin/feature/curriculum/types/academic_group.dart';
import 'package:chapterno_admin/feature/mcq_studio/domain/entities/mcq_studio_draft.dart';
import 'package:chapterno_admin/feature/mcq_studio/domain/entities/question_stimulus.dart';
import 'package:chapterno_admin/feature/mcq_studio/domain/repositories/mcq_studio_repository.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/bloc/mcq_studio_cubit.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/bloc/mcq_studio_draft_editors.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/bloc/mcq_studio_state.dart';
import 'package:chapterno_admin/feature/mcq_studio/types/mcq_studio_types.dart';
import 'package:chapterno_admin/feature/question_bank/domain/entities/mcq_question.dart';
import 'package:chapterno_admin/feature/question_bank/types/question_bank_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockMcqStudioRepository extends Mock implements McqStudioRepository {}

class _MockCurriculumRepository extends Mock implements CurriculumRepository {}

const _level = EducationLevel(
  id: 'lvl-1',
  code: 'ssc',
  nameBn: 'এসএসসি',
  nameEn: 'SSC',
  displayOrder: 1,
  isActive: true,
);

const _board = Board(
  id: 'brd-1',
  educationLevelId: 'lvl-1',
  code: 'dhaka',
  nameBn: 'ঢাকা',
  nameEn: 'Dhaka',
  displayOrder: 1,
  isActive: true,
);

const _subject = Subject(
  id: '1',
  educationLevelId: 'lvl-1',
  code: 'phy',
  academicGroup: AcademicGroup.science,
  nameBn: 'পদার্থবিজ্ঞান',
  nameEn: 'Physics',
  displayOrder: 1,
  isActive: true,
);

const _chapter = Chapter(
  id: '2',
  subjectId: '1',
  chapterNumber: 2,
  code: 'ch02',
  nameBn: 'গতি',
  nameEn: 'Motion',
  displayOrder: 2,
  isActive: true,
);

const _stimulus = QuestionStimulus(
  id: 's-1',
  chapterId: 2,
  contentBn: 'একটি গাড়ি সমবেগে চলছে।',
);

// Legacy imported questions keep numeric option keys.
McqQuestion _question({
  String id = 'q-1',
  int version = 1,
  McqStatus status = McqStatus.draft,
}) => McqQuestion(
  id: id,
  subjectId: 1,
  chapterId: 2,
  questionType: McqQuestionType.simple,
  title: 'স্থির বস্তুর অবস্থাকে কী বলে?',
  options: const [
    McqOption(key: '1', text: 'স্থিতি'),
    McqOption(key: '2', text: 'গতি'),
  ],
  correctOption: '1',
  difficulty: McqDifficulty.l1,
  sourceType: McqSourceType.curated,
  rightsStatus: McqRightsStatus.internal,
  status: status,
  isVerified: false,
  version: version,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

const _validDraft = McqStudioDraft(
  questionType: McqQuestionType.simple,
  subjectId: 1,
  chapterId: 2,
  title: 'স্থির বস্তুর অবস্থাকে কী বলে?',
  options: [
    McqOption(key: 'A', text: 'স্থিতি'),
    McqOption(key: 'B', text: 'গতি'),
  ],
  correctOption: 'A',
);

final _diagramBytes = Uint8List.fromList([1, 2, 3]);

void main() {
  late _MockMcqStudioRepository repository;
  late _MockCurriculumRepository curriculumRepository;

  setUpAll(() {
    registerFallbackValue(McqStudioDraft.initial());
    registerFallbackValue(McqStudioSaveAction.saveDraft);
  });

  setUp(() {
    repository = _MockMcqStudioRepository();
    curriculumRepository = _MockCurriculumRepository();
    when(() => curriculumRepository.fetchRoot()).thenAnswer(
      (_) async => const CurriculumRoot(levels: [_level], boards: [_board]),
    );
    when(
      () =>
          curriculumRepository.fetchSubjects(levelId: 'lvl-1', isActive: true),
    ).thenAnswer((_) async => const [_subject]);
    when(() => curriculumRepository.fetchChaptersWithTopics(subjectId: '1'))
        .thenAnswer((_) async => const [_chapter]);
    when(() => repository.fetchChapterStimuli(any()))
        .thenAnswer((_) async => const []);
  });

  McqStudioCubit buildCubit({String? questionId, AdminRole? role}) {
    final cubit = McqStudioCubit(
      repository,
      curriculumRepository,
      questionId: questionId,
      role: role ?? AdminRole.superAdmin,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  group('McqStudioCubit initialize', () {
    test('loads the curriculum context and opens in create mode', () async {
      final cubit = buildCubit();
      await cubit.initialize();

      final state = cubit.state;
      expect(state.status, McqStudioLoadStatus.ready);
      expect(state.selectedLevelId, 'lvl-1');
      expect(state.subjects, [_subject]);
      expect(state.boards, [_board]);
      expect(state.draft.isNew, isTrue);
      expect(state.draft.questionType, McqQuestionType.simple);
      expect(state.fieldErrors['subject'], isNotNull);
    });

    test(
      'edit mode loads the question into the draft with its context',
      () async {
        when(() => repository.loadMcqForEdit('q-1'))
            .thenAnswer((_) async => (question: _question(), stimulus: null));

        final cubit = buildCubit(questionId: 'q-1');
        await cubit.initialize();

        final state = cubit.state;
        expect(state.status, McqStudioLoadStatus.ready);
        expect(state.draft.id, 'q-1');
        expect(state.draft.version, 1);
        expect(state.draft.usesNumericKeys, isTrue);
        expect(state.selectedSubjectId, 1);
        expect(state.selectedChapterId, 2);
        expect(state.chapters, [_chapter]);
        expect(state.loadedQuestion, _question());
        expect(state.fieldErrors, isEmpty);
      },
    );

    test('edit mode copies the bundled stimulus into the draft', () async {
      when(
        () => repository.loadMcqForEdit('q-1'),
      ).thenAnswer((_) async => (question: _question(), stimulus: _stimulus));

      final cubit = buildCubit(questionId: 'q-1');
      await cubit.initialize();

      expect(cubit.state.draft.stimulusId, 's-1');
      expect(cubit.state.draft.stimulusContentBn, 'একটি গাড়ি সমবেগে চলছে।');
    });

    test('edit mode reports a missing question', () async {
      when(() => repository.loadMcqForEdit('q-404'))
          .thenAnswer((_) async => null);

      final cubit = buildCubit(questionId: 'q-404');
      await cubit.initialize();

      expect(cubit.state.status, McqStudioLoadStatus.error);
      expect(cubit.state.errorMessage, 'Question q-404 was not found.');
    });

    test('a load failure surfaces as an error state', () async {
      when(() => repository.loadMcqForEdit('q-1'))
          .thenThrow(const ForbiddenFailure('denied'));

      final cubit = buildCubit(questionId: 'q-1');
      await cubit.initialize();

      expect(cubit.state.status, McqStudioLoadStatus.error);
      expect(cubit.state.errorMessage, 'denied');
    });
  });

  group('McqStudioCubit draft edits', () {
    blocTest<McqStudioCubit, McqStudioState>(
      'setTitle clears the live stem error',
      seed: () => McqStudioState(role: AdminRole.superAdmin),
      build: () => McqStudioCubit(repository, curriculumRepository),
      act: (cubit) => cubit.setTitle('নতুন প্রশ্ন'),
      expect: () => [
        isA<McqStudioState>()
            .having((s) => s.draft.title, 'title', 'নতুন প্রশ্ন')
            .having(
              (s) => s.fieldErrors.containsKey('title'),
              'titleError',
              isFalse,
            ),
      ],
    );

    test(
      'multiple completion seeds 3 statements and standard options',
      () async {
        final cubit = buildCubit();
        await cubit.initialize();
        cubit.setQuestionType(McqQuestionType.multipleCompletion);

        expect(cubit.state.draft.statements, ['', '', '']);

        cubit.fillStandardCombinationOptions();

        expect(cubit.state.draft.options.map((o) => o.key), [
          'A',
          'B',
          'C',
          'D',
        ]);
        expect(cubit.state.draft.options.map((o) => o.text), [
          'i ও ii',
          'i ও iii',
          'ii ও iii',
          'i, ii ও iii',
        ]);
        expect(cubit.state.draft.correctOption, 'A');

        cubit.setQuestionType(McqQuestionType.simple);

        expect(cubit.state.draft.statements, isEmpty);
      },
    );

    test(
      'standard options keep the numeric key style of legacy questions',
      () async {
        final cubit = buildCubit();
        await cubit.initialize();
        cubit.emitDraft(
          _validDraft.copyWith(
            questionType: McqQuestionType.multipleCompletion,
            options: const [
              McqOption(key: '1', text: ''),
              McqOption(key: '2', text: ''),
            ],
            correctOption: '1',
          ),
        );

        cubit.fillStandardCombinationOptions();

        expect(cubit.state.draft.options.map((o) => o.key), [
          '1',
          '2',
          '3',
          '4',
        ]);
        expect(cubit.state.draft.correctOption, '1');
      },
    );

    test('moveStatement reorders statements in both directions', () async {
      final cubit = buildCubit();
      await cubit.initialize();
      cubit
        ..setQuestionType(McqQuestionType.multipleCompletion)
        ..updateStatement(0, 'a')
        ..updateStatement(1, 'b')
        ..updateStatement(2, 'c');

      cubit.moveStatement(0, 1);

      expect(cubit.state.draft.statements, ['b', 'a', 'c']);

      cubit.moveStatement(2, -1);

      expect(cubit.state.draft.statements, ['b', 'c', 'a']);
    });

    test('multiple completion never drops below two statements', () async {
      final cubit = buildCubit();
      await cubit.initialize();
      cubit.setQuestionType(McqQuestionType.multipleCompletion);

      cubit
        ..removeStatement(0)
        ..removeStatement(0)
        ..removeStatement(0);

      expect(cubit.state.draft.statements.length, 2);
    });

    test(
      'options stay between 2 and 6 and keep a valid correct option',
      () async {
        final cubit = buildCubit();
        await cubit.initialize();

        cubit
          ..addOption()
          ..addOption()
          ..addOption();

        expect(cubit.state.draft.options.length, 6);

        cubit
          ..removeOption(0)
          ..removeOption(0)
          ..removeOption(0)
          ..removeOption(0);

        // 'A' was removed, so the correct option falls back to the first one.
        final options = cubit.state.draft.options;
        expect(options.length, 2);
        expect(options.map((o) => o.key), ['E', 'F']);
        expect(cubit.state.draft.correctOption, 'E');
      },
    );
  });

  group('McqStudioCubit context cascade', () {
    test(
      'selecting a subject loads chapters and a chapter loads stimuli',
      () async {
        final cubit = buildCubit();
        await cubit.initialize();

        await cubit.selectSubject('1');

        expect(cubit.state.selectedSubjectId, 1);
        expect(cubit.state.draft.subjectId, 1);
        expect(cubit.state.chapters, [_chapter]);
        expect(cubit.state.isLoadingChapters, isFalse);

        when(() => repository.fetchChapterStimuli(2))
            .thenAnswer((_) async => const [_stimulus]);
        await cubit.selectChapter('2');
        cubit.selectTopic(null);

        expect(cubit.state.selectedChapterId, 2);
        expect(cubit.state.draft.chapterId, 2);
        expect(cubit.state.stimuli, [_stimulus]);
      },
    );

    test('changing the level resets subject, chapter, and topic', () async {
      final cubit = buildCubit();
      await cubit.initialize();
      await cubit.selectSubject('1');
      await cubit.selectChapter('2');

      await cubit.selectLevel(null);

      final state = cubit.state;
      expect(state.selectedLevelId, isNull);
      expect(state.selectedSubjectId, isNull);
      expect(state.selectedChapterId, isNull);
      expect(state.subjects, isEmpty);
      expect(state.chapters, isEmpty);
      expect(state.draft.subjectId, isNull);
      expect(state.draft.chapterId, isNull);
    });

    test('changing the chapter detaches the draft from its stimulus', () async {
      when(() => repository.fetchChapterStimuli(2))
          .thenAnswer((_) async => const [_stimulus]);
      final cubit = buildCubit();
      await cubit.initialize();
      await cubit.selectSubject('1');
      await cubit.selectChapter('2');
      cubit
        ..setQuestionType(McqQuestionType.stimulus)
        ..setStimulusMode(McqStimulusMode.link)
        ..setStimulusId('s-1');

      expect(cubit.state.linkedStimulus?.id, 's-1');

      await cubit.selectChapter('3');

      expect(cubit.state.draft.stimulusId, isNull);
      expect(cubit.state.draft.stimulusContentBn, '');
    });

    test(
      'switching a shared stimulus to create mode copies it without the id',
      () async {
        when(() => repository.fetchChapterStimuli(2))
            .thenAnswer((_) async => const [_stimulus]);
        final cubit = buildCubit();
        await cubit.initialize();
        await cubit.selectSubject('1');
        await cubit.selectChapter('2');
        cubit
          ..setQuestionType(McqQuestionType.stimulus)
          ..setStimulusMode(McqStimulusMode.link)
          ..setStimulusId('s-1');

        cubit.setStimulusMode(McqStimulusMode.create);

        expect(cubit.state.draft.stimulusId, isNull);
        expect(cubit.state.draft.stimulusContentBn, 'একটি গাড়ি সমবেগে চলছে।');
      },
    );
  });

  group('McqStudioCubit save', () {
    test(
      'saving a valid new question stores the returned id and version',
      () async {
        McqStudioDraft? sentDraft;
        McqStudioSaveAction? sentAction;
        when(
          () => repository.saveMcqStudioItem(
            draft: any(named: 'draft'),
            action: any(named: 'action'),
          ),
        ).thenAnswer((invocation) async {
          sentDraft = invocation.namedArguments[#draft] as McqStudioDraft;
          sentAction =
              invocation.namedArguments[#action] as McqStudioSaveAction;
          return _question(id: 'q-new', version: 1);
        });
        final cubit = buildCubit();
        await cubit.initialize();
        cubit.emitDraft(_validDraft);

        expect(await cubit.save(McqStudioSaveAction.saveDraft), isTrue);
        expect(sentDraft?.title, 'স্থির বস্তুর অবস্থাকে কী বলে?');
        expect(sentAction, McqStudioSaveAction.saveDraft);
        expect(cubit.state.draft.id, 'q-new');
        expect(cubit.state.draft.version, 1);
        expect(cubit.state.draft.isNew, isFalse);
        expect(cubit.state.loadedQuestion?.id, 'q-new');
        expect(cubit.state.isSaving, isFalse);
      },
    );

    test(
      'an invalid draft is blocked and reported before any save call',
      () async {
        final cubit = buildCubit();
        await cubit.initialize();
        cubit.setTitle('ক');

        expect(await cubit.save(McqStudioSaveAction.saveDraft), isFalse);
        expect(cubit.state.fieldErrors['subject'], isNotNull);
        expect(cubit.state.fieldErrors['options'], isNotNull);
        verifyNever(
          () => repository.saveMcqStudioItem(
            draft: any(named: 'draft'),
            action: any(named: 'action'),
          ),
        );
      },
    );

    test(
      'a repository failure returns false and surfaces the message',
      () async {
        when(
          () => repository.saveMcqStudioItem(
            draft: any(named: 'draft'),
            action: any(named: 'action'),
          ),
        ).thenThrow(const NetworkFailure('offline'));
        final cubit = buildCubit();
        await cubit.initialize();
        cubit.emitDraft(_validDraft);

        expect(await cubit.save(McqStudioSaveAction.saveDraft), isFalse);
        expect(cubit.state.errorMessage, 'offline');
        expect(cubit.state.isSaving, isFalse);
        expect(cubit.state.draft.isNew, isTrue);
      },
    );

    test('an editor cannot save a published question', () async {
      when(() => repository.loadMcqForEdit('q-1')).thenAnswer(
        (_) async =>
            (question: _question(status: McqStatus.published), stimulus: null),
      );
      final cubit = buildCubit(questionId: 'q-1', role: AdminRole.editor);
      await cubit.initialize();

      expect(cubit.state.isFrozenForEditor, isTrue);
      expect(await cubit.save(McqStudioSaveAction.submitForReview), isFalse);
      verifyNever(
        () => repository.saveMcqStudioItem(
          draft: any(named: 'draft'),
          action: any(named: 'action'),
        ),
      );
    });

    test('an editor can submit a draft question for review', () async {
      McqStudioSaveAction? sentAction;
      when(() => repository.loadMcqForEdit('q-1'))
          .thenAnswer((_) async => (question: _question(), stimulus: null));
      when(
        () => repository.saveMcqStudioItem(
          draft: any(named: 'draft'),
          action: any(named: 'action'),
        ),
      ).thenAnswer((invocation) async {
        sentAction = invocation.namedArguments[#action] as McqStudioSaveAction;
        return _question(version: 2);
      });
      final cubit = buildCubit(questionId: 'q-1', role: AdminRole.editor);
      await cubit.initialize();

      expect(await cubit.save(McqStudioSaveAction.submitForReview), isTrue);
      expect(sentAction, McqStudioSaveAction.submitForReview);
      expect(cubit.state.draft.version, 2);
    });

    test(
      'a reviewer cannot create but can publish an existing question',
      () async {
        McqStudioSaveAction? sentAction;
        when(
          () => repository.saveMcqStudioItem(
            draft: any(named: 'draft'),
            action: any(named: 'action'),
          ),
        ).thenAnswer((invocation) async {
          sentAction =
              invocation.namedArguments[#action] as McqStudioSaveAction;
          return _question(version: 2, status: McqStatus.published);
        });

        final createCubit = buildCubit(role: AdminRole.reviewer);
        await createCubit.initialize();
        createCubit.emitDraft(_validDraft);

        expect(createCubit.state.canCreate, isFalse);
        expect(await createCubit.save(McqStudioSaveAction.saveDraft), isFalse);
        expect(
          await createCubit.save(McqStudioSaveAction.saveAndPublish),
          isFalse,
        );
        verifyNever(
          () => repository.saveMcqStudioItem(
            draft: any(named: 'draft'),
            action: any(named: 'action'),
          ),
        );

        when(() => repository.loadMcqForEdit('q-1'))
            .thenAnswer((_) async => (question: _question(), stimulus: null));
        final cubit = buildCubit(questionId: 'q-1', role: AdminRole.reviewer);
        await cubit.initialize();

        expect(cubit.state.canPublish, isTrue);
        expect(await cubit.save(McqStudioSaveAction.saveAndPublish), isTrue);
        expect(sentAction, McqStudioSaveAction.saveAndPublish);
        expect(cubit.state.loadedQuestion?.status, McqStatus.published);
      },
    );
  });

  group('McqStudioCubit stimulus diagram + reset', () {
    test('diagram upload needs a chapter and stores the public URL', () async {
      when(
        () => repository.uploadStimulusDiagram(
          chapterId: 2,
          bytes: _diagramBytes,
          fileName: 'd.png',
        ),
      ).thenAnswer((_) async => 'https://cdn.example/2/abc.png');
      final cubit = buildCubit();
      await cubit.initialize();

      await cubit.uploadDiagram(bytes: _diagramBytes, fileName: 'd.png');

      verifyNever(
        () => repository.uploadStimulusDiagram(
          chapterId: 2,
          bytes: _diagramBytes,
          fileName: 'd.png',
        ),
      );

      await cubit.selectSubject('1');
      await cubit.selectChapter('2');
      await cubit.uploadDiagram(bytes: _diagramBytes, fileName: 'd.png');

      expect(
        cubit.state.draft.stimulusMediaUrl,
        'https://cdn.example/2/abc.png',
      );
      expect(cubit.state.isUploading, isFalse);

      cubit.removeDiagram();

      expect(cubit.state.draft.stimulusMediaUrl, isNull);
    });

    test(
      'a failed upload surfaces the message and clears the busy flag',
      () async {
        when(
          () => repository.uploadStimulusDiagram(
            chapterId: 2,
            bytes: _diagramBytes,
            fileName: 'd.png',
          ),
        ).thenThrow(
          const ValidationFailure('Diagram must be 2 MB or smaller.'),
        );
        final cubit = buildCubit();
        await cubit.initialize();
        await cubit.selectSubject('1');
        await cubit.selectChapter('2');

        await cubit.uploadDiagram(bytes: _diagramBytes, fileName: 'd.png');

        expect(cubit.state.errorMessage, 'Diagram must be 2 MB or smaller.');
        expect(cubit.state.isUploading, isFalse);
        expect(cubit.state.draft.stimulusMediaUrl, isNull);
      },
    );

    test(
      'resetForNewQuestion keeps the context and clears the question',
      () async {
        when(() => repository.loadMcqForEdit('q-1'))
            .thenAnswer((_) async => (question: _question(), stimulus: null));
        final cubit = buildCubit(questionId: 'q-1');
        await cubit.initialize();

        cubit.resetForNewQuestion();

        final state = cubit.state;
        expect(state.draft.isNew, isTrue);
        expect(state.draft.questionType, McqQuestionType.simple);
        expect(state.draft.title, '');
        expect(state.draft.subjectId, 1);
        expect(state.draft.chapterId, 2);
        expect(state.loadedQuestion, isNull);
        expect(state.fieldErrors, isNot(isEmpty));
      },
    );
  });
}
