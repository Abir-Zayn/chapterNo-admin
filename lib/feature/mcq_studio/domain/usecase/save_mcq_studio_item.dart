// Use case persisting a studio draft (create or update) via the transactional
// save_mcq_studio_item RPC, returning the saved McqQuestion.
import 'imports/save_mcq_studio_item_imports.dart';

class SaveMcqStudioItemUseCase {
  const SaveMcqStudioItemUseCase(this._repository);

  final McqStudioRepository _repository;

  Future<McqQuestion> call({
    required McqStudioDraft draft,
    required McqStudioSaveAction action,
  }) => _repository.saveMcqStudioItem(draft: draft, action: action);
}
