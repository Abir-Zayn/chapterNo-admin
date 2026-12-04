// Bangla MCQ Studio screen: role-scoped cubit, load-status switch, and the
// responsive editor + live 360dp preview (two columns ≥1024px, FTabs below).
import 'imports/mcq_studio_screen_imports.dart';

class McqStudioScreen extends StatelessWidget {
  const McqStudioScreen({super.key, this.questionId});

  final String? questionId;

  @override
  Widget build(BuildContext context) {
    final role = context.select(
      (AuthCubit c) => c.state.adminUser?.role ?? AdminRole.reviewer,
    );

    return BlocProvider(
      // Keyed so navigating between two questions rebuilds the cubit.
      key: ValueKey(questionId),
      create: (ctx) => McqStudioCubit(
        RepositoryProvider.of<McqStudioRepository>(ctx),
        RepositoryProvider.of<CurriculumRepository>(ctx),
        questionId: questionId,
        role: role,
      )..initialize(),
      child: BlocConsumer<McqStudioCubit, McqStudioState>(
        listenWhen: (previous, current) =>
            previous.errorMessage != current.errorMessage,
        listener: (context, state) {
          if (state.errorMessage != null) {
            showAppErrorSnackBar(
              context,
              message: state.errorMessage!,
              statusCode: state.errorStatusCode,
            );
            // Clear once shown so an identical later error shows again; the
            // error status keeps its message for the retry view.
            if (state.status == McqStudioLoadStatus.ready) {
              context.read<McqStudioCubit>().clearError();
            }
          }
        },
        builder: (context, state) => switch (state.status) {
          McqStudioLoadStatus.initial || McqStudioLoadStatus.loading =>
            const AppLoadingView(message: 'Loading MCQ Studio…'),
          McqStudioLoadStatus.error => AppRetryView(
            message: state.errorMessage ?? 'Failed to load the studio.',
            onRetry: () => context.read<McqStudioCubit>().initialize(),
          ),
          McqStudioLoadStatus.ready => _buildStudio(context, state),
        },
      ),
    );
  }

  Widget _buildStudio(BuildContext context, McqStudioState state) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    final cubit = context.read<McqStudioCubit>();
    final draft = state.draft;

    final editor = ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Text(
          'Bangla MCQ Studio',
          style: typography.body.xl2.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.foreground,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          draft.isNew
              ? 'New question · saved as v1'
              : 'Editing v${draft.version} · saving bumps the version',
          style: typography.body.sm.copyWith(color: colors.mutedForeground),
        ),
        const SizedBox(height: 14),
        McqContextSection(state: state, cubit: cubit),
        const SizedBox(height: 12),
        McqTypeSelector(state: state, cubit: cubit),
        const SizedBox(height: 12),
        if (draft.isStimulus) ...[
          McqStimulusSection(state: state, cubit: cubit),
          const SizedBox(height: 12),
        ],
        McqStemAndStatementsForm(state: state, cubit: cubit),
        const SizedBox(height: 12),
        McqOptionsEditor(state: state, cubit: cubit),
        const SizedBox(height: 12),
        McqMetadataSection(state: state, cubit: cubit),
        const SizedBox(height: 12),
        McqStudioActionBar(state: state, cubit: cubit),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1024) {
          // The editor scrolls in its own column, so the preview stays put.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: editor),
              const SizedBox(width: 16),
              McqMobilePreviewCard(state: state),
            ],
          );
        }
        // expands: the editor ListView needs a bounded tab content height.
        return FTabs(
          expands: true,
          children: [
            FTabEntry(label: const Text('Editor'), child: editor),
            FTabEntry(
              label: const Text('360dp Preview'),
              child: Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: McqMobilePreviewCard(state: state),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
