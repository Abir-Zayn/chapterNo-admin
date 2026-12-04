// Uploads a stimulus diagram (raw bytes + original file name) to the
// mcq-diagrams storage bucket and returns its public URL.
import 'imports/upload_stimulus_diagram_imports.dart';

class UploadStimulusDiagramUseCase {
  const UploadStimulusDiagramUseCase(this._repository);

  final McqStudioRepository _repository;

  Future<String> call({
    required int chapterId,
    required Uint8List bytes,
    required String fileName,
  }) => _repository.uploadStimulusDiagram(
    chapterId: chapterId,
    bytes: bytes,
    fileName: fileName,
  );
}
