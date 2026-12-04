// Role-gated save actions: Save Draft, Submit for Review, Save & Publish,
// the frozen-for-editors and reviewer-create notices, post-save toast +
// question bank refresh, New Question reset, and Back to Question Bank.
import 'imports/mcq_studio_action_bar_imports.dart';

class McqStudioActionBar extends StatelessWidget {
  const McqStudioActionBar({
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
    final isBusy = state.isSaving;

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
          if (state.isFrozenForEditor)
            FAlert(
              variant: .destructive,
              icon: const Icon(FPhosphorIcons.lockKey),
              title: const Text('Frozen for editors'),
              subtitle: const Text(
                'Published/verified questions are frozen for editors. Ask a '
                'reviewer or super admin to make changes.',
              ),
            )
          else if (state.draft.isNew && state.role == AdminRole.reviewer)
            FAlert(
              variant: .primary,
              icon: const Icon(FPhosphorIcons.shieldWarning),
              title: const Text('Read-only: reviewer create'),
              subtitle: const Text(
                'Reviewers can edit existing questions but cannot create '
                'brand-new ones (matches the import policy).',
              ),
            )
          else ...[
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FButton(
                  prefix: const Icon(FPhosphorIcons.floppyDisk, size: 16),
                  onPress: isBusy || !state.canSaveDraftOrSubmit
                      ? null
                      : () => _save(context, McqStudioSaveAction.saveDraft),
                  child: const Text('Save Draft'),
                ),
                FButton(
                  variant: .outline,
                  prefix: const Icon(FPhosphorIcons.paperPlaneRight, size: 16),
                  onPress: isBusy || !state.canSaveDraftOrSubmit
                      ? null
                      : () =>
                            _save(context, McqStudioSaveAction.submitForReview),
                  child: const Text('Submit for Review'),
                ),
                if (state.role == AdminRole.reviewer ||
                    state.role == AdminRole.superAdmin)
                  FButton(
                    variant: .outline,
                    prefix: const Icon(FPhosphorIcons.checkCircle, size: 16),
                    onPress: isBusy || !state.canPublish
                        ? null
                        : () => _save(
                            context,
                            McqStudioSaveAction.saveAndPublish,
                          ),
                    child: const Text('Save & Publish'),
                  ),
              ],
            ),
          ],
          if (state.isSaving) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: FCircularProgress(size: .sm),
                ),
                const SizedBox(width: 8),
                Text(
                  'Saving…',
                  style: typography.body.sm.copyWith(
                    color: colors.mutedForeground,
                  ),
                ),
              ],
            ),
          ],
          if (!state.draft.isNew) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (state.role != AdminRole.reviewer)
                  FButton(
                    variant: .outline,
                    size: .sm,
                    mainAxisSize: .min,
                    prefix: const Icon(FPhosphorIcons.notePencil, size: 15),
                    onPress: cubit.resetForNewQuestion,
                    child: const Text('New Question'),
                  ),
                FButton(
                  variant: .ghost,
                  size: .sm,
                  mainAxisSize: .min,
                  prefix: const Icon(FPhosphorIcons.arrowLeft, size: 15),
                  onPress: () => context.go('/question-bank'),
                  child: const Text('Back to Question Bank'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context, McqStudioSaveAction action) async {
    final saved = await cubit.save(action);
    if (saved && context.mounted) {
      showFToast(
        context: context,
        variant: .primary,
        title: Text('Saved · v${cubit.state.draft.version}'),
      );
      // Keep the question bank list fresh when it is in scope (edit flow).
      try {
        await context.read<QuestionBankCubit>().fetchCurrentPage();
      } catch (_) {
        // Studio opened directly: no bank cubit in scope, nothing to refresh.
      }
    }
  }
}
