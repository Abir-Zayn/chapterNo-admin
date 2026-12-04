// NCTB question format selector: Simple, Multiple Completion (i/ii/iii),
// or Stimulus — with a short format hint under the selector.
import 'imports/mcq_type_selector_imports.dart';

class McqTypeSelector extends StatelessWidget {
  const McqTypeSelector({super.key, required this.state, required this.cubit});

  final McqStudioState state;
  final McqStudioCubit cubit;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Question Format',
          style: typography.body.xs.copyWith(color: colors.mutedForeground),
        ),
        const SizedBox(height: 4),
        FSelect<McqQuestionType>.rich(
          label: const Text('NCTB format'),
          control: FSelectControl<McqQuestionType>.lifted(
            value: state.draft.questionType,
            onChange: (value) {
              if (value != null) cubit.setQuestionType(value);
            },
          ),
          format: (type) => type.label,
          children: [
            for (final type in McqQuestionType.values)
              FSelectItem<McqQuestionType>(
                value: type,
                title: Text(type.label),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _formatHint(state.draft.questionType),
          style: typography.body.xs.copyWith(color: colors.mutedForeground),
        ),
      ],
    );
  }

  String _formatHint(McqQuestionType type) => switch (type) {
    McqQuestionType.simple =>
      'Single Bangla stem with 4 options — badges ক, খ, গ, ঘ.',
    McqQuestionType.multipleCompletion =>
      'Lead-in stem plus numbered statements (i. ii. iii.); options are '
          'combinations like "i ও ii".',
    McqQuestionType.stimulus =>
      'Passage (উদ্দীপক) with optional diagram, then the stem and options.',
  };
}
