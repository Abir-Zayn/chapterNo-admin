// Tests for SupabaseMcqStudioRepository: save_mcq_studio_item RPC payload
// shaping, result parsing, Postgrest/Storage error mapping to AppFailure,
// and diagram upload validation. The Supabase client is mocked.
import 'dart:async';
import 'dart:typed_data';

import 'package:chapterno_admin/core/error/app_failure.dart';
import 'package:chapterno_admin/feature/mcq_studio/data/models/mcq_studio_payload.dart';
import 'package:chapterno_admin/feature/mcq_studio/data/repositories/supabase_mcq_studio_repository.dart';
import 'package:chapterno_admin/feature/mcq_studio/domain/entities/mcq_studio_draft.dart';
import 'package:chapterno_admin/feature/mcq_studio/types/mcq_studio_types.dart';
import 'package:chapterno_admin/feature/question_bank/domain/entities/mcq_question.dart';
import 'package:chapterno_admin/feature/question_bank/types/question_bank_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockStorageClient extends Mock implements SupabaseStorageClient {}

class _MockStorageFileApi extends Mock implements StorageFileApi {}

/// Awaitable stand-in for the PostgREST builder returned by `rpc`.
class _FakeRpcBuilder extends Fake implements PostgrestFilterBuilder<dynamic> {
  _FakeRpcBuilder(this._future);

  final Future<dynamic> _future;

  @override
  Future<R> then<R>(
    FutureOr<R> Function(dynamic value) onValue, {
    Function? onError,
  }) => _future.then(onValue, onError: onError);
}

const _stimulusDraft = McqStudioDraft(
  id: 'q-1',
  version: 3,
  externalCode: '  ',
  questionType: McqQuestionType.stimulus,
  subjectId: 1,
  chapterId: 2,
  topicId: 5,
  title: '  গাড়িটির বেগ কত?  ',
  statements: ['প্রথম', '  ', 'দ্বিতীয়'],
  options: [
    McqOption(key: 'A', text: '১০ মি/সে'),
    McqOption(key: 'B', text: '২০ মি/সে'),
  ],
  correctOption: 'B',
  explanation: r'$v = s/t$',
  sourceType: McqSourceType.board,
  boardId: 'brd-1',
  examYear: ' 2024 ',
  stimulusId: 's-1',
  stimulusContentBn: ' একটি গাড়ি সমবেগে চলছে। ',
  stimulusMediaUrl: 'https://cdn.example/2/a.png',
);

Map<String, dynamic> _questionRow({int version = 4}) => {
  'id': 'q-1',
  'subject_id': 1,
  'chapter_id': 2,
  'question_type': 'stimulus',
  'title': 'গাড়িটির বেগ কত?',
  'options': [
    {'key': 'A', 'text': '১০ মি/সে'},
    {'key': 'B', 'text': '২০ মি/সে'},
  ],
  'correct_option': 'B',
  'difficulty': 'l2',
  'source_type': 'board',
  'rights_status': 'internal',
  'status': 'published',
  'is_verified': true,
  'version': version,
  'stimulus_id': 's-1',
  'updated_at': '2026-12-04T10:00:00Z',
};

void main() {
  late _MockSupabaseClient client;
  late SupabaseMcqStudioRepository repository;

  setUpAll(() {
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(const FileOptions());
  });

  setUp(() {
    client = _MockSupabaseClient();
    repository = SupabaseMcqStudioRepository(client);
  });

  group('McqStudioPayload.toRpcPayload', () {
    test('trims text, drops blank statements, and maps the save action', () {
      final payload = McqStudioPayload.toRpcPayload(
        draft: _stimulusDraft,
        action: McqStudioSaveAction.saveAndPublish,
      );

      expect(payload['id'], 'q-1');
      expect(payload['external_code'], isNull);
      expect(payload['title'], 'গাড়িটির বেগ কত?');
      expect(payload['statements'], ['প্রথম', 'দ্বিতীয়']);
      expect(payload['options'], [
        {'key': 'A', 'text': '১০ মি/সে'},
        {'key': 'B', 'text': '২০ মি/সে'},
      ]);
      expect(payload['question_type'], 'stimulus');
      expect(payload['exam_year'], 2024);
      expect(payload['status'], 'published');
      expect(payload['is_verified'], isTrue);
      expect(payload['stimulus'], {
        'id': 's-1',
        'content_bn': 'একটি গাড়ি সমবেগে চলছে।',
        'media_url': 'https://cdn.example/2/a.png',
      });
    });

    test('link mode sends only the stimulus id; simple sends none', () {
      final linked = McqStudioPayload.toRpcPayload(
        draft: _stimulusDraft.copyWith(stimulusMode: McqStimulusMode.link),
        action: McqStudioSaveAction.saveDraft,
      );
      expect(linked['stimulus'], {'id': 's-1'});
      expect(linked['status'], 'draft');
      expect(linked['is_verified'], isFalse);

      final simple = McqStudioPayload.toRpcPayload(
        draft: _stimulusDraft.copyWith(
          questionType: McqQuestionType.simple,
          statements: const [],
          clearId: true,
        ),
        action: McqStudioSaveAction.submitForReview,
      );
      expect(simple['id'], isNull);
      expect(simple['stimulus'], isNull);
      expect(simple['statements'], isNull);
      expect(simple['status'], 'in_review');
    });
  });

  group('saveMcqStudioItem', () {
    test('calls the RPC with p_payload and parses the saved row', () async {
      Map<String, dynamic>? sentParams;
      when(
        () => client.rpc<dynamic>(any(), params: any(named: 'params')),
      ).thenAnswer((invocation) {
        expect(invocation.positionalArguments.first, 'save_mcq_studio_item');
        sentParams =
            invocation.namedArguments[#params] as Map<String, dynamic>?;
        return _FakeRpcBuilder(
          Future.value({'question': _questionRow(), 'stimulus': null}),
        );
      });

      final saved = await repository.saveMcqStudioItem(
        draft: _stimulusDraft,
        action: McqStudioSaveAction.saveAndPublish,
      );

      final payload = sentParams?['p_payload'] as Map<String, dynamic>;
      expect(payload['id'], 'q-1');
      expect(payload['status'], 'published');
      expect(saved.id, 'q-1');
      expect(saved.version, 4);
      expect(saved.status, McqStatus.published);
      expect(saved.stimulusId, 's-1');
    });

    test('an unexpected result shape becomes UnexpectedFailure', () async {
      when(() => client.rpc<dynamic>(any(), params: any(named: 'params')))
          .thenAnswer((_) => _FakeRpcBuilder(Future.value('nope')));

      await expectLater(
        repository.saveMcqStudioItem(
          draft: _stimulusDraft,
          action: McqStudioSaveAction.saveDraft,
        ),
        throwsA(isA<UnexpectedFailure>()),
      );
    });

    test('a 42501 Postgres error becomes ForbiddenFailure', () async {
      when(() => client.rpc<dynamic>(any(), params: any(named: 'params')))
          .thenAnswer(
            (_) => _FakeRpcBuilder(
              Future.error(
                const PostgrestException(
                  message: 'Forbidden: editors cannot publish or verify MCQs',
                  code: '42501',
                ),
              ),
            ),
          );

      await expectLater(
        repository.saveMcqStudioItem(
          draft: _stimulusDraft,
          action: McqStudioSaveAction.saveAndPublish,
        ),
        throwsA(isA<ForbiddenFailure>()),
      );
    });
  });

  group('mapError', () {
    AppFailure map(String code) => SupabaseMcqStudioRepository.mapError(
      PostgrestException(message: 'boom', code: code),
      'save question',
    );

    test('maps Postgres codes to typed failures', () {
      expect(map('42501'), isA<ForbiddenFailure>());
      expect(map('22023'), isA<ValidationFailure>());
      expect(map('23514'), isA<ValidationFailure>());
      expect(map('23505'), isA<ConflictFailure>());
      expect(map('08006'), isA<NetworkFailure>());
    });

    test('maps storage and unknown errors to NetworkFailure', () {
      expect(
        SupabaseMcqStudioRepository.mapError(
          const StorageException('Payload too large'),
          'upload diagram',
        ),
        isA<NetworkFailure>(),
      );
      expect(
        SupabaseMcqStudioRepository.mapError(Exception('x'), 'load'),
        isA<NetworkFailure>(),
      );
    });
  });

  group('uploadStimulusDiagram', () {
    test('rejects unsupported extensions, empty and oversized files', () async {
      await expectLater(
        repository.uploadStimulusDiagram(
          chapterId: 2,
          bytes: Uint8List.fromList([1]),
          fileName: 'diagram.gif',
        ),
        throwsA(isA<ValidationFailure>()),
      );
      await expectLater(
        repository.uploadStimulusDiagram(
          chapterId: 2,
          bytes: Uint8List(0),
          fileName: 'diagram.png',
        ),
        throwsA(isA<ValidationFailure>()),
      );
      await expectLater(
        repository.uploadStimulusDiagram(
          chapterId: 2,
          bytes: Uint8List(2 * 1024 * 1024 + 1),
          fileName: 'diagram.png',
        ),
        throwsA(isA<ValidationFailure>()),
      );
      verifyNever(() => client.storage);
    });

    test('uploads under <chapterId>/ and returns the public URL', () async {
      final storage = _MockStorageClient();
      final fileApi = _MockStorageFileApi();
      when(() => client.storage).thenReturn(storage);
      when(() => storage.from('mcq-diagrams')).thenReturn(fileApi);
      when(
        () => fileApi.uploadBinary(
          any(),
          any(),
          fileOptions: any(named: 'fileOptions'),
        ),
      ).thenAnswer((_) async => 'mcq-diagrams/2/x.webp');
      when(
        () => fileApi.getPublicUrl(any()),
      ).thenAnswer((i) => 'https://cdn.example/${i.positionalArguments.first}');

      final url = await repository.uploadStimulusDiagram(
        chapterId: 2,
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'Diagram.WEBP',
      );

      final captured = verify(
        () => fileApi.uploadBinary(
          captureAny(),
          any(),
          fileOptions: captureAny(named: 'fileOptions'),
        ),
      ).captured;
      final path = captured[0] as String;
      expect(path, matches(RegExp(r'^2/[0-9a-f]{32}\.webp$')));
      expect((captured[1] as FileOptions).contentType, 'image/webp');
      expect(url, 'https://cdn.example/$path');
    });
  });
}
