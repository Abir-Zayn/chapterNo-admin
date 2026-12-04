// Regression tests for MCQ Studio bug fixes: topic state sync, stimulusId
// preservation after save, unique option keys after remove+add, boardId reset
// on level switch, and Bijoy validation scoping in stimulus link mode.
import 'package:chapterno_admin/feature/curriculum/domain/entities/curriculum_root.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/education_level.dart';
import 'package:chapterno_admin/feature/curriculum/domain/repositories/curriculum_repository.dart';
import 'package:chapterno_admin/feature/mcq_studio/domain/entities/mcq_studio_draft.dart';
import 'package:chapterno_admin/feature/mcq_studio/domain/repositories/mcq_studio_repository.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/bloc/mcq_studio_cubit.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/bloc/mcq_studio_draft_editors.dart';
import 'package:chapterno_admin/feature/mcq_studio/types/mcq_studio_types.dart';
import 'package:chapterno_admin/feature/mcq_studio/utils/mcq_studio_validator.dart';
import 'package:chapterno_admin/feature/question_bank/domain/entities/mcq_question.dart';
import 'package:chapterno_admin/feature/question_bank/types/question_bank_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockStudioRepository extends Mock implements McqStudioRepository {}

class _MockCurriculumRepository extends Mock implements CurriculumRepository {}

void main() {
  late _MockStudioRepository studioRepo;
  late _MockCurriculumRepository curriculumRepo;

  setUpAll(() {
    registerFallbackValue(McqStudioDraft.initial());
    registerFallbackValue(McqStudioSaveAction.saveDraft);
  });

  setUp(() {
    studioRepo = _MockStudioRepository();
    curriculumRepo = _MockCurriculumRepository();
  });

  McqQuestion sampleSaved({String? stimulusId}) {
    final now = DateTime.utc(2026, 12, 4);
    return McqQuestion(
      id: 'q-1',
      subjectId: 10,
      chapterId: 20,
      stimulusId: stimulusId,
      questionType: McqQuestionType.stimulus,
      title: 'উদ্দীপক অনুযায়ী উত্তর দাও',
      options: const [
        McqOption(key: 'A', text: 'প্রথম'),
        McqOption(key: 'B', text: 'দ্বিতীয়'),
      ],
      correctOption: 'A',
      difficulty: McqDifficulty.l2,
      sourceType: McqSourceType.curated,
      rightsStatus: McqRightsStatus.internal,
      status: McqStatus.draft,
      isVerified: false,
      version: 1,
      createdAt: now,
      updatedAt: now,
    );
  }

  test('selectTopic syncs state.selectedTopicId and survives reset', () async {
    final cubit = McqStudioCubit(studioRepo, curriculumRepo);
    addTearDown(cubit.close);

    cubit.selectTopic('42');
    expect(cubit.state.draft.topicId, 42);
    expect(cubit.state.selectedTopicId, 42);

    cubit.resetForNewQuestion();
    expect(cubit.state.draft.topicId, 42);
    expect(cubit.state.selectedTopicId, 42);

    cubit.selectTopic(null);
    expect(cubit.state.draft.topicId, isNull);
    expect(cubit.state.selectedTopicId, isNull);
  });

  test('removeOption + addOption never creates duplicate option keys', () {
    final cubit = McqStudioCubit(studioRepo, curriculumRepo);
    addTearDown(cubit.close);

    cubit.removeOption(1); // removes 'B' -> ['A', 'C', 'D']
    cubit.addOption();

    final keys = cubit.state.draft.options.map((o) => o.key).toList();
    expect(keys.toSet().length, keys.length);
    expect(keys, ['A', 'C', 'D', 'B']);
  });

  test(
    'save preserves stimulusId on draft to prevent duplicate rows',
    () async {
      when(
        () => studioRepo.saveMcqStudioItem(
          draft: any(named: 'draft'),
          action: any(named: 'action'),
        ),
      ).thenAnswer((_) async => sampleSaved(stimulusId: 'stim-99'));

      final cubit = McqStudioCubit(studioRepo, curriculumRepo);
      addTearDown(cubit.close);

      cubit.emitDraft(
        const McqStudioDraft(
          questionType: McqQuestionType.stimulus,
          subjectId: 10,
          chapterId: 20,
          stimulusContentBn: 'একটি গাড়ি স্থির অবস্থান থেকে যাত্রা শুরু করল।',
          title: 'ত্বরণ কত?',
          options: [
            McqOption(key: 'A', text: '২'),
            McqOption(key: 'B', text: '৪'),
          ],
          correctOption: 'A',
        ),
      );

      final ok = await cubit.save(McqStudioSaveAction.saveDraft);
      expect(ok, isTrue);
      expect(cubit.state.draft.stimulusId, 'stim-99');
    },
  );

  test('selectLevel clears boardId from previous level', () async {
    const level1 = EducationLevel(
      id: 'lvl-1',
      code: 'SSC',
      nameEn: 'SSC',
      nameBn: 'এসএসসি',
      displayOrder: 1,
      isActive: true,
    );
    const level2 = EducationLevel(
      id: 'lvl-2',
      code: 'HSC',
      nameEn: 'HSC',
      nameBn: 'এইচএসসি',
      displayOrder: 2,
      isActive: true,
    );
    when(() => curriculumRepo.fetchRoot()).thenAnswer(
      (_) async => const CurriculumRoot(levels: [level1, level2], boards: []),
    );
    when(
      () => curriculumRepo.fetchSubjects(
        levelId: any(named: 'levelId'),
        isActive: true,
      ),
    ).thenAnswer((_) async => const []);

    final cubit = McqStudioCubit(studioRepo, curriculumRepo);
    addTearDown(cubit.close);
    await cubit.initialize();

    cubit.setSourceType(McqSourceType.board);
    cubit.setBoardId('board-dhaka');
    expect(cubit.state.draft.boardId, 'board-dhaka');

    await cubit.selectLevel('lvl-2');
    expect(cubit.state.draft.boardId, isNull);
  });

  test('validator ignores stale Bijoy stimulusContentBn in link mode', () {
    const draft = McqStudioDraft(
      questionType: McqQuestionType.stimulus,
      stimulusMode: McqStimulusMode.link,
      stimulusId: 'stim-existing',
      stimulusContentBn: 'à¦¶à§à¦§à¦¿',
      subjectId: 1,
      chapterId: 2,
      title: 'উদ্দীপক অনুযায়ী উত্তর দাও',
      options: [
        McqOption(key: 'A', text: 'প্রথম'),
        McqOption(key: 'B', text: 'দ্বিতীয়'),
      ],
      correctOption: 'A',
    );

    final result = McqStudioValidator.validate(draft);
    expect(result.isValid, isTrue);
  });
}
