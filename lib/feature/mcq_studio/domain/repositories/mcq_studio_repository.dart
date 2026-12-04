// Contract for the MCQ Studio backend: edit-bundle load, chapter stimulus
// lookup, atomic save via save_mcq_studio_item, and diagram upload.
import 'imports/mcq_studio_repository_imports.dart';

/// A question plus its linked stimulus, loaded together for edit mode.
typedef McqEditBundle = ({McqQuestion question, QuestionStimulus? stimulus});

abstract interface class McqStudioRepository {
  /// Loads one question with its embedded stimulus, or null when missing.
  Future<McqEditBundle?> loadMcqForEdit(String questionId);

  /// Non-archived stimuli of a chapter, newest first, for the link dropdown.
  Future<List<QuestionStimulus>> fetchChapterStimuli(int chapterId);

  /// Saves the draft (create or update) via the transactional RPC and
  /// returns the saved question row (id, version, updated_at).
  Future<McqQuestion> saveMcqStudioItem({
    required McqStudioDraft draft,
    required McqStudioSaveAction action,
  });

  /// Uploads diagram [bytes] to `mcq-diagrams/<chapterId>/<token>.<ext>`
  /// (extension taken from [fileName]) and returns its public URL. Bytes
  /// instead of a path keep this working on Flutter web.
  Future<String> uploadStimulusDiagram({
    required int chapterId,
    required Uint8List bytes,
    required String fileName,
  });
}
