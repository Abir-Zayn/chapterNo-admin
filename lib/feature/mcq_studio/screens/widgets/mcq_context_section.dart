// Cascading curriculum context picker for the studio: Level -> Subject ->
// Chapter -> Topic (optional); the cubit resets downstream selections.
import 'imports/mcq_context_section_imports.dart';

class McqContextSection extends StatelessWidget {
  const McqContextSection({
    super.key,
    required this.state,
    required this.cubit,
  });

  final McqStudioState state;
  final McqStudioCubit cubit;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    final levels = state.levels.where((level) => !level.isArchived).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(FPhosphorIcons.crosshair, size: 18),
              const SizedBox(width: 8),
              Text(
                'Question Context',
                style: typography.body.lg.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildField(
                context,
                label: 'Education Level',
                width: 220,
                child: FSelect<String>.rich(
                  label: const Text('Level'),
                  enabled: levels.isNotEmpty,
                  control: FSelectControl<String>.lifted(
                    value: state.selectedLevelId,
                    onChange: (value) {
                      if (value != null) cubit.selectLevel(value);
                    },
                  ),
                  format: _levelLabel,
                  children: [
                    for (final level in levels)
                      FSelectItem<String>(
                        value: level.id,
                        title: Text(
                          '${level.nameEn} (${level.code})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              _buildField(
                context,
                label: 'Subject',
                width: 240,
                error: state.fieldErrors['subject'],
                child: FSelect<String>.rich(
                  label: const Text('Subject'),
                  enabled: state.subjects.isNotEmpty,
                  control: FSelectControl<String>.lifted(
                    value: state.selectedSubjectId?.toString(),
                    onChange: (value) {
                      if (value != null) cubit.selectSubject(value);
                    },
                  ),
                  format: _subjectLabel,
                  children: [
                    for (final subject in state.subjects)
                      FSelectItem<String>(
                        value: subject.id,
                        title: Text(
                          subject.nameBn.isNotEmpty
                              ? subject.nameBn
                              : subject.nameEn,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bangla(fontSize: 13.5),
                        ),
                      ),
                  ],
                ),
              ),
              _buildField(
                context,
                label: 'Chapter',
                width: 240,
                error: state.fieldErrors['chapter'],
                child: state.isLoadingChapters
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: FCircularProgress(size: .sm),
                        ),
                      )
                    : FSelect<String>.rich(
                        label: const Text('Chapter'),
                        enabled: state.activeChapters.isNotEmpty,
                        control: FSelectControl<String>.lifted(
                          value: state.selectedChapterId?.toString(),
                          onChange: (value) {
                            if (value != null) cubit.selectChapter(value);
                          },
                        ),
                        format: _chapterLabel,
                        children: [
                          for (final chapter in state.activeChapters)
                            FSelectItem<String>(
                              value: chapter.id,
                              title: Text(
                                '${chapter.code} — ${chapter.nameBn}',
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bangla(fontSize: 13.5),
                              ),
                            ),
                        ],
                      ),
              ),
              _buildField(
                context,
                label: 'Topic (optional)',
                width: 220,
                child: FSelect<String?>.rich(
                  label: const Text('Topic'),
                  control: FSelectControl<String?>.lifted(
                    value: state.selectedTopicId?.toString(),
                    onChange: cubit.selectTopic,
                  ),
                  format: _topicLabel,
                  children: [
                    const FSelectItem<String?>(
                      value: null,
                      title: Text('None'),
                    ),
                    for (final topic in state.topicsForSelectedChapter)
                      FSelectItem<String?>(
                        value: topic.id,
                        title: Text(
                          '${topic.code} — ${topic.nameBn}',
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bangla(fontSize: 13.5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _levelLabel(String id) {
    for (final level in state.levels) {
      if (level.id == id) return '${level.nameEn} (${level.code})';
    }
    return id;
  }

  String _subjectLabel(String id) {
    for (final subject in state.subjects) {
      if (subject.id == id) {
        return subject.nameBn.isNotEmpty ? subject.nameBn : subject.nameEn;
      }
    }
    return id;
  }

  String _chapterLabel(String id) {
    for (final chapter in state.chapters) {
      if (chapter.id == id) return '${chapter.code} — ${chapter.nameBn}';
    }
    return id;
  }

  String _topicLabel(String? id) {
    if (id == null) return 'None';
    for (final topic in state.topicsForSelectedChapter) {
      if (topic.id == id) return '${topic.code} — ${topic.nameBn}';
    }
    return id;
  }

  Widget _buildField(
    BuildContext context, {
    required String label,
    required double width,
    required Widget child,
    String? error,
  }) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: typography.body.xs.copyWith(color: colors.mutedForeground),
          ),
          const SizedBox(height: 4),
          child,
          if (error != null) ...[
            const SizedBox(height: 4),
            Text(
              error,
              style: typography.body.xs.copyWith(color: colors.destructive),
            ),
          ],
        ],
      ),
    );
  }
}
