// Shared constants for the MCQ Studio data layer: table names, RPC name,
// storage bucket, and diagram upload limits.
const String kSaveMcqStudioItemRpcName = 'save_mcq_studio_item';
const String kQuestionStimuliTable = 'question_stimuli';
const String kStimulusSelectColumns =
    'id,chapter_id,topic_id,content_bn,media_url,archived_at';
const String kMcqDiagramsBucket = 'mcq-diagrams';
const int kMaxDiagramBytes = 2 * 1024 * 1024;
const Set<String> kDiagramExtensions = {'png', 'jpg', 'jpeg', 'webp'};
