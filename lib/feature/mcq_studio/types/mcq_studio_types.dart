// Enums for the Bangla MCQ Studio: screen load phase, stimulus authoring
// mode (create vs link existing), and the role-gated save actions.

import 'imports/mcq_studio_types_imports.dart';

/// Load phase of the studio screen.
enum McqStudioLoadStatus { initial, loading, ready, error }

/// How the stimulus (উদ্দীপক) of a stimulus question is sourced.
enum McqStimulusMode {
  create('Create / Edit Stimulus'),
  link('Link Existing Stimulus');

  const McqStimulusMode(this.label);
  final String label;
}

/// Save intent chosen in the action bar; drives status + is_verified.
enum McqStudioSaveAction {
  saveDraft('Save Draft', McqStatus.draft, false),
  submitForReview('Submit for Review', McqStatus.inReview, false),
  saveAndPublish('Save & Publish', McqStatus.published, true);

  const McqStudioSaveAction(this.label, this.status, this.verifies);
  final String label;
  final McqStatus status;
  final bool verifies;
}
