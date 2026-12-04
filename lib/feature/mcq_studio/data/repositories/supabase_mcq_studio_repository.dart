// Supabase implementation of McqStudioRepository: PostgREST reads, the
// save_mcq_studio_item RPC, and mcq-diagrams storage uploads; maps
// Postgrest/Storage errors to typed AppFailures.
import 'imports/supabase_mcq_studio_repository_imports.dart';

final class SupabaseMcqStudioRepository implements McqStudioRepository {
  SupabaseMcqStudioRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<McqEditBundle?> loadMcqForEdit(String questionId) async {
    try {
      final row = await _client
          .from(kMcqQuestionsTable)
          .select(
            '$kMcqQuestionSelectColumns, '
            'stimulus:question_stimuli($kStimulusSelectColumns)',
          )
          .eq('id', questionId)
          .maybeSingle();
      if (row == null) return null;
      return (
        question: McqQuestionModel.fromJson(row),
        stimulus: _parseStimulus(row['stimulus']),
      );
    } catch (error) {
      throw mapError(error, 'load question');
    }
  }

  @override
  Future<List<QuestionStimulus>> fetchChapterStimuli(int chapterId) async {
    try {
      final rows = await _client
          .from(kQuestionStimuliTable)
          .select(kStimulusSelectColumns)
          .eq('chapter_id', chapterId)
          .isFilter('archived_at', null)
          .order('created_at');
      return [
        for (final row in rows)
          QuestionStimulusModel.fromJson(Map<String, dynamic>.from(row)),
      ];
    } catch (error) {
      throw mapError(error, 'fetch stimuli');
    }
  }

  @override
  Future<McqQuestion> saveMcqStudioItem({
    required McqStudioDraft draft,
    required McqStudioSaveAction action,
  }) async {
    try {
      final result = await _client.rpc(
        kSaveMcqStudioItemRpcName,
        params: {
          'p_payload': McqStudioPayload.toRpcPayload(
            draft: draft,
            action: action,
          ),
        },
      );
      final question = McqStudioPayload.parseQuestion(result);
      if (question == null) {
        throw const UnexpectedFailure(
          'Unexpected response from save_mcq_studio_item.',
        );
      }
      return question;
    } on AppFailure {
      rethrow;
    } catch (error) {
      throw mapError(error, 'save question');
    }
  }

  @override
  Future<String> uploadStimulusDiagram({
    required int chapterId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    if (!kDiagramExtensions.contains(ext)) {
      throw const ValidationFailure(
        'Diagram must be a PNG, JPG, or WebP image.',
      );
    }
    if (bytes.isEmpty) {
      throw const ValidationFailure('The diagram file is empty.');
    }
    if (bytes.length > kMaxDiagramBytes) {
      throw const ValidationFailure('Diagram must be 2 MB or smaller.');
    }
    // Random token instead of a uuid package: no direct uuid dependency.
    final objectPath = '$chapterId/${_randomToken()}.$ext';
    try {
      await _client.storage
          .from(kMcqDiagramsBucket)
          .uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(contentType: _mimeFor(ext)),
          );
      return _client.storage.from(kMcqDiagramsBucket).getPublicUrl(objectPath);
    } catch (error) {
      throw mapError(error, 'upload diagram');
    }
  }

  /// PostgREST embeds can arrive as a list on ambiguous joins; accept both.
  QuestionStimulus? _parseStimulus(dynamic raw) {
    if (raw is Map) {
      return QuestionStimulusModel.fromJson(Map<String, dynamic>.from(raw));
    }
    if (raw is List && raw.isNotEmpty && raw.first is Map) {
      return QuestionStimulusModel.fromJson(
        Map<String, dynamic>.from(raw.first as Map),
      );
    }
    return null;
  }

  String _randomToken() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }

  String _mimeFor(String ext) => switch (ext) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    _ => 'application/octet-stream',
  };

  /// Maps Postgrest/Storage errors to typed failures: 42501 -> Forbidden,
  /// 22023/23514 -> Validation, 23505 (duplicate external code) -> Conflict,
  /// everything else -> Network.
  static AppFailure mapError(Object error, String action) {
    if (error is PostgrestException) {
      if (error.code == '42501') {
        return ForbiddenFailure(
          'Permission denied (42501) while trying to $action: ${error.message}',
        );
      }
      if (error.code == '22023' || error.code == '23514') {
        return ValidationFailure('Server validation failed: ${error.message}');
      }
      if (error.code == '23505') {
        return ConflictFailure(
          'Duplicate value while trying to $action: ${error.message}',
        );
      }
      return NetworkFailure('Failed to $action: ${error.message}');
    }
    if (error is StorageException) {
      return NetworkFailure('Failed to $action: ${error.message}');
    }
    return NetworkFailure('Failed to $action: $error');
  }
}
