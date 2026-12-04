// Metadata & provenance editor: difficulty, source type, board + exam year
// (board source only), rights status, and optional external code.
import 'imports/mcq_metadata_section_imports.dart';

class McqMetadataSection extends StatelessWidget {
  const McqMetadataSection({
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
    final draft = state.draft;
    final isBoard = draft.sourceType == McqSourceType.board;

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
          Text(
            'Metadata & Provenance',
            style: typography.body.lg.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildField(
                context,
                label: 'Difficulty',
                width: 170,
                child: FSelect<McqDifficulty>.rich(
                  label: const Text('Difficulty'),
                  control: FSelectControl<McqDifficulty>.lifted(
                    value: draft.difficulty,
                    onChange: (value) {
                      if (value != null) cubit.setDifficulty(value);
                    },
                  ),
                  format: (difficulty) => difficulty.label,
                  children: [
                    for (final difficulty in McqDifficulty.values)
                      FSelectItem<McqDifficulty>(
                        value: difficulty,
                        title: Text(difficulty.label),
                      ),
                  ],
                ),
              ),
              _buildField(
                context,
                label: 'Source Type',
                width: 180,
                child: FSelect<McqSourceType>.rich(
                  label: const Text('Source'),
                  control: FSelectControl<McqSourceType>.lifted(
                    value: draft.sourceType,
                    onChange: (value) {
                      if (value != null) cubit.setSourceType(value);
                    },
                  ),
                  format: (sourceType) => sourceType.label,
                  children: [
                    for (final sourceType in McqSourceType.values)
                      FSelectItem<McqSourceType>(
                        value: sourceType,
                        title: Text(sourceType.label),
                      ),
                  ],
                ),
              ),
              if (isBoard) ...[
                _buildField(
                  context,
                  label: 'Board',
                  width: 200,
                  child: FSelect<String?>.rich(
                    label: const Text('Board'),
                    control: FSelectControl<String?>.lifted(
                      value: draft.boardId,
                      onChange: cubit.setBoardId,
                    ),
                    format: _boardLabel,
                    children: [
                      const FSelectItem<String?>(
                        value: null,
                        title: Text('None'),
                      ),
                      for (final board in state.boardsForLevel)
                        FSelectItem<String?>(
                          value: board.id,
                          title: Text(
                            board.nameBn.isNotEmpty
                                ? board.nameBn
                                : board.nameEn,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
                _buildField(
                  context,
                  label: 'Exam Year (1990–2100)',
                  width: 170,
                  error: state.fieldErrors['examYear'],
                  child: McqSyncedTextField(
                    text: draft.examYear ?? '',
                    onChanged: (text) => cubit.setExamYear(text),
                    hint: 'e.g. 2025',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
              _buildField(
                context,
                label: 'Rights Status',
                width: 190,
                child: FSelect<McqRightsStatus>.rich(
                  label: const Text('Rights'),
                  control: FSelectControl<McqRightsStatus>.lifted(
                    value: draft.rightsStatus,
                    onChange: (value) {
                      if (value != null) cubit.setRightsStatus(value);
                    },
                  ),
                  format: (rightsStatus) => rightsStatus.label,
                  children: [
                    for (final rightsStatus in McqRightsStatus.values)
                      FSelectItem<McqRightsStatus>(
                        value: rightsStatus,
                        title: Text(rightsStatus.label),
                      ),
                  ],
                ),
              ),
              _buildField(
                context,
                label: 'External Code (optional)',
                width: 220,
                child: McqSyncedTextField(
                  text: draft.externalCode ?? '',
                  onChanged: (text) => cubit.setExternalCode(text),
                  hint: 'Unique idempotent code',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _boardLabel(String? id) {
    if (id == null) return 'None';
    for (final board in state.boards) {
      if (board.id == id) {
        return board.nameBn.isNotEmpty ? board.nameBn : board.nameEn;
      }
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
