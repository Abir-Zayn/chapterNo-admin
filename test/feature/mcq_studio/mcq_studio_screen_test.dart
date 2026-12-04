// Widget tests for McqStudioScreen: create mode render, NCTB format switching,
// live 360dp preview updates, the answer/explanation reveal switch, Bijoy
// validation errors, and the narrow-screen Editor | Preview tabs.
import 'package:chapterno_admin/feature/auth/domain/admin_user.dart';
import 'package:chapterno_admin/feature/auth/domain/auth_repository.dart';
import 'package:chapterno_admin/feature/auth/screens/bloc/auth_cubit.dart';
import 'package:chapterno_admin/feature/auth/types/admin_role.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/board.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/curriculum_root.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/education_level.dart';
import 'package:chapterno_admin/feature/curriculum/domain/entities/subject.dart';
import 'package:chapterno_admin/feature/curriculum/domain/repositories/curriculum_repository.dart';
import 'package:chapterno_admin/feature/curriculum/types/academic_group.dart';
import 'package:chapterno_admin/feature/mcq_studio/domain/repositories/mcq_studio_repository.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/mcq_studio_screen.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/widgets/mcq_mobile_preview_card.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/widgets/mcq_preview_option_row.dart';
import 'package:chapterno_admin/feature/mcq_studio/screens/widgets/mcq_synced_text_field.dart';
import 'package:chapterno_admin/theme/theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockCurriculumRepository extends Mock implements CurriculumRepository {}

class _MockMcqStudioRepository extends Mock implements McqStudioRepository {}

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

// UTF-8 Bangla bytes misread as Latin-1: the Bijoy ANSI signature.
const _mojibake = 'à¦¶à§à¦§à¦¿';
const _bijoyError =
    'Legacy Bijoy ANSI detected — re-enter this text in UTF-8 Bangla.';

void main() {
  late _MockAuthRepository authRepository;
  late _MockCurriculumRepository curriculumRepository;
  late _MockMcqStudioRepository studioRepository;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    authRepository = _MockAuthRepository();
    curriculumRepository = _MockCurriculumRepository();
    studioRepository = _MockMcqStudioRepository();
    when(() => curriculumRepository.fetchRoot()).thenAnswer(
      (_) async => const CurriculumRoot(levels: [_level], boards: [_board]),
    );
    when(
      () =>
          curriculumRepository.fetchSubjects(levelId: 'lvl-1', isActive: true),
    ).thenAnswer((_) async => const [_subject]);
    when(() => studioRepository.fetchChapterStimuli(any()))
        .thenAnswer((_) async => const []);
  });

  Future<void> pumpStudio(
    WidgetTester tester, {
    Size size = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    when(() => authRepository.restoreSession()).thenAnswer(
      (_) async => const AdminUser(
        userId: 'u-1',
        email: 'admin@chapterno.com',
        displayName: 'Admin',
        role: AdminRole.superAdmin,
        isActive: true,
      ),
    );
    final authCubit = AuthCubit(authRepository);
    await authCubit.restoreSession();
    addTearDown(authCubit.close);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<CurriculumRepository>.value(
            value: curriculumRepository,
          ),
          RepositoryProvider<McqStudioRepository>.value(
            value: studioRepository,
          ),
        ],
        child: BlocProvider.value(
          value: authCubit,
          child: MaterialApp(
            supportedLocales: FLocalizations.supportedLocales,
            localizationsDelegates: const [
              ...FLocalizations.localizationsDelegates,
            ],
            theme: lightTheme.toApproximateMaterialTheme(),
            builder: (context, child) => FTheme(
              data: lightTheme,
              child: FToaster(child: FTooltipGroup(child: child!)),
            ),
            home: const Scaffold(body: McqStudioScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder stemField() => find.descendant(
    of: find.byType(McqSyncedTextField).first,
    matching: find.byType(EditableText),
  );

  /// Scrolls the lazily built editor ListView until [finder] is built.
  Future<void> scrollEditorTo(
    WidgetTester tester,
    Finder finder, {
    double delta = 250,
  }) => tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );

  Future<void> pickFormat(WidgetTester tester, String from, String to) async {
    await scrollEditorTo(tester, find.text('Question Format'), delta: -250);
    await tester.tap(find.text(from).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(to).last);
    await tester.pumpAndSettle();
  }

  testWidgets('renders create mode with the split-pane live preview', (
    tester,
  ) async {
    await pumpStudio(tester);

    expect(find.text('Bangla MCQ Studio'), findsOneWidget);
    expect(find.text('New question · saved as v1'), findsOneWidget);
    expect(find.text('360dp Student Preview'), findsOneWidget);
    await scrollEditorTo(tester, find.text('Save Draft'));
    expect(find.text('Save Draft'), findsOneWidget);
    expect(find.text('Save & Publish'), findsOneWidget);
    // Editor and preview are side by side: no Editor | Preview tabs.
    expect(find.text('Editor'), findsNothing);
  });

  testWidgets('typing the stem updates the 360dp preview immediately', (
    tester,
  ) async {
    await pumpStudio(tester);

    await tester.enterText(stemField(), 'বলের একক কী?');
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(McqMobilePreviewCard),
        matching: find.textContaining('বলের একক কী?', findRichText: true),
      ),
      findsOneWidget,
    );
  });

  testWidgets('switches between Simple, Multiple Completion, and Stimulus', (
    tester,
  ) async {
    await pumpStudio(tester);
    expect(find.text('Statements (i. ii. iii.)'), findsNothing);

    await pickFormat(tester, 'Simple', 'Multiple Completion');
    expect(find.text('Statements (i. ii. iii.)'), findsOneWidget);
    await scrollEditorTo(tester, find.text('Fill standard i/ii/iii options'));
    expect(find.text('Fill standard i/ii/iii options'), findsOneWidget);

    await tester.tap(find.text('Fill standard i/ii/iii options'));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(McqMobilePreviewCard),
        matching: find.textContaining('i, ii ও iii', findRichText: true),
      ),
      findsOneWidget,
    );

    await pickFormat(tester, 'Multiple Completion', 'Stimulus');
    expect(find.text('Stimulus (উদ্দীপক)'), findsOneWidget);

    await pickFormat(tester, 'Stimulus', 'Simple');
    expect(find.text('Stimulus (উদ্দীপক)'), findsNothing);
    expect(find.text('Statements (i. ii. iii.)'), findsNothing);
  });

  testWidgets('Show Answer & Explanation reveals the explanation box', (
    tester,
  ) async {
    await pumpStudio(tester);
    expect(find.byType(McqPreviewExplanationBox), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(McqMobilePreviewCard),
        matching: find.byType(FSwitch),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(McqPreviewExplanationBox), findsOneWidget);
  });

  testWidgets('Bijoy ANSI text in the stem shows the rejection error', (
    tester,
  ) async {
    await pumpStudio(tester);
    expect(find.text(_bijoyError), findsNothing);

    await tester.enterText(stemField(), _mojibake);
    await tester.pump();

    expect(find.text(_bijoyError), findsOneWidget);

    await tester.enterText(stemField(), 'শুদ্ধি');
    await tester.pump();

    expect(find.text(_bijoyError), findsNothing);
  });

  testWidgets('narrow screens get Editor | 360dp Preview tabs', (tester) async {
    await pumpStudio(tester, size: const Size(400, 860));

    expect(find.text('Editor'), findsOneWidget);
    expect(find.text('360dp Preview'), findsOneWidget);

    await tester.tap(find.text('360dp Preview'));
    await tester.pumpAndSettle();

    expect(find.text('360dp Student Preview'), findsOneWidget);
  });
}
