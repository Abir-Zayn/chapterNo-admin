// Validator tests for the studio draft across the 3 NCTB formats: required
// context/stem/options, statement and stimulus rules, exam year range, and
// Bijoy ANSI rejection mapped to the offending field.
import 'package:chapterno_admin/feature/mcq_studio/domain/entities/mcq_studio_draft.dart';
import 'package:chapterno_admin/feature/mcq_studio/types/mcq_studio_types.dart';
import 'package:chapterno_admin/feature/mcq_studio/utils/mcq_studio_validator.dart';
import 'package:chapterno_admin/feature/question_bank/domain/entities/mcq_question.dart';
import 'package:chapterno_admin/feature/question_bank/types/question_bank_types.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bijoy = 'Legacy Bijoy ANSI detected';
  // UTF-8 Bangla bytes misread as Latin-1, the signature of Bijoy ANSI text.
  const mojibake = 'à¦¶à§à¦§à¦¿';

  const validSimple = McqStudioDraft(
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

  group('McqStudioValidator simple format', () {
    test('passes a complete simple question with LaTeX in the explanation', () {
      final result = McqStudioValidator.validate(
        validSimple.copyWith(explanation: r'$v = \frac{s}{t}$'),
      );

      expect(result.isValid, isTrue);
    });

    test('flags a missing subject, chapter, and stem', () {
      final errors = McqStudioValidator.validate(
        validSimple.copyWith(
          clearSubjectId: true,
          clearChapterId: true,
          title: '  ',
        ),
      ).fieldErrors;

      expect(errors['subject'], 'Select a subject.');
      expect(errors['chapter'], 'Select a chapter.');
      expect(errors['title'], 'Enter the question stem.');
    });

    test('needs at least two non-empty options', () {
      final errors = McqStudioValidator.validate(
        validSimple.copyWith(
          options: const [
            McqOption(key: 'A', text: 'স্থিতি'),
            McqOption(key: 'B', text: ' '),
          ],
        ),
      ).fieldErrors;

      expect(errors['options'], 'At least 2 non-empty options are required.');
    });

    test('flags duplicate option keys', () {
      final errors = McqStudioValidator.validate(
        validSimple.copyWith(
          options: const [
            McqOption(key: 'A', text: 'স্থিতি'),
            McqOption(key: 'A', text: 'গতি'),
          ],
        ),
      ).fieldErrors;

      expect(errors['options'], 'Option keys must be unique.');
    });

    test('flags a correct option that points at an empty option', () {
      final errors = McqStudioValidator.validate(
        validSimple.copyWith(correctOption: 'C'),
      ).fieldErrors;

      expect(
        errors['correctOption'],
        'Mark the correct option (it must be non-empty).',
      );
    });
  });

  group('McqStudioValidator multiple completion format', () {
    test('requires at least two non-empty statements', () {
      final errors = McqStudioValidator.validate(
        validSimple.copyWith(
          questionType: McqQuestionType.multipleCompletion,
          statements: const ['প্রথম উক্তি', ' '],
        ),
      ).fieldErrors;

      expect(
        errors['statements'],
        'Multiple-completion questions need at least 2 statements.',
      );
    });

    test('passes with two statements and combination options', () {
      final result = McqStudioValidator.validate(
        validSimple.copyWith(
          questionType: McqQuestionType.multipleCompletion,
          statements: const ['প্রথম উক্তি', 'দ্বিতীয় উক্তি'],
          options: const [
            McqOption(key: 'A', text: 'i ও ii'),
            McqOption(key: 'B', text: 'i ও iii'),
          ],
        ),
      );

      expect(result.isValid, isTrue);
    });
  });

  group('McqStudioValidator stimulus format', () {
    final stimulus = validSimple.copyWith(
      questionType: McqQuestionType.stimulus,
    );

    test('link mode needs a selected stimulus', () {
      final errors = McqStudioValidator.validate(
        stimulus.copyWith(stimulusMode: McqStimulusMode.link),
      ).fieldErrors;

      expect(
        errors['stimulus'],
        'Pick an existing stimulus or switch to create mode.',
      );
    });

    test('link mode passes with a linked stimulus', () {
      final result = McqStudioValidator.validate(
        stimulus.copyWith(
          stimulusMode: McqStimulusMode.link,
          stimulusId: 's-1',
        ),
      );

      expect(result.isValid, isTrue);
    });

    test('create mode needs the stimulus passage', () {
      final errors = McqStudioValidator.validate(stimulus).fieldErrors;

      expect(errors['stimulus'], 'Write the stimulus passage in UTF-8 Bangla.');
    });

    test('create mode passes with a passage', () {
      final result = McqStudioValidator.validate(
        stimulus.copyWith(
          stimulusContentBn: 'নিচের উদ্দীপকটি পড়ে প্রশ্নের উত্তর দাও।',
        ),
      );

      expect(result.isValid, isTrue);
    });
  });

  group('McqStudioValidator exam year', () {
    test('accepts the 1990-2100 range and no year at all', () {
      for (final year in [null, '1990', '2024', '2100']) {
        final result = McqStudioValidator.validate(
          validSimple.copyWith(examYear: year, clearExamYear: year == null),
        );

        expect(result.fieldErrors['examYear'], isNull, reason: '$year');
      }
    });

    test('rejects years outside 1990-2100 and non-integer text', () {
      for (final year in ['1989', '2101', '২০২৪', 'abc']) {
        final errors = McqStudioValidator.validate(
          validSimple.copyWith(examYear: year),
        ).fieldErrors;

        expect(errors['examYear'], isNotNull, reason: year);
      }
    });
  });

  group('McqStudioValidator Bijoy rejection', () {
    test('flags mojibake in the stem', () {
      final errors = McqStudioValidator.validate(
        validSimple.copyWith(title: mojibake),
      ).fieldErrors;

      expect(errors['title'], contains(bijoy));
    });

    test(
      'flags mojibake per field: statement, option, stimulus, explanation',
      () {
        final errors = McqStudioValidator.validate(
          validSimple.copyWith(
            questionType: McqQuestionType.stimulus,
            statements: const [mojibake, 'পৃথিবী গোলকাকার।'],
            options: const [
              McqOption(key: 'A', text: 'স্থিতি'),
              McqOption(key: 'B', text: mojibake),
            ],
            stimulusContentBn: mojibake,
            explanation: mojibake,
          ),
        ).fieldErrors;

        expect(errors['statement_0'], contains(bijoy));
        expect(errors['option_1'], contains(bijoy));
        expect(errors['stimulus'], contains(bijoy));
        expect(errors['explanation'], contains(bijoy));
      },
    );

    test('passes clean UTF-8 Bangla with LaTeX', () {
      final result = McqStudioValidator.validate(
        validSimple.copyWith(
          title: r'$F = ma$ সূত্রটি কার প্রদত্ত?',
          explanation: r'নিউটনের দ্বিতীয় সূত্র অনুযায়ী $a = \frac{F}{m}$',
        ),
      );

      expect(result.isValid, isTrue);
    });
  });
}
