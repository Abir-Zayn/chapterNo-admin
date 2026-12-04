// Stimulus (উদ্দীপক) passage linked to a chapter/topic with an optional
// diagram media URL. Pure entity mirrored by QuestionStimulusModel for rows.
import 'imports/question_stimulus_imports.dart';

class QuestionStimulus extends Equatable {
  const QuestionStimulus({
    required this.id,
    required this.chapterId,
    this.topicId,
    required this.contentBn,
    this.mediaUrl,
    this.archivedAt,
  });

  final String id;
  final int chapterId;
  final int? topicId;
  final String contentBn;
  final String? mediaUrl;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  @override
  List<Object?> get props => [
    id,
    chapterId,
    topicId,
    contentBn,
    mediaUrl,
    archivedAt,
  ];
}
