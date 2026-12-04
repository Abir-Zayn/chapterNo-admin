// Options editor: 2-6 option rows with Bangla badges (ক খ গ ঘ) and the
// correct-option selector, plus the explanation field with LaTeX hint.
import 'imports/mcq_options_editor_imports.dart';

class McqOptionsEditor extends StatelessWidget {
  const McqOptionsEditor({super.key, required this.state, required this.cubit});

  final McqStudioState state;
  final McqStudioCubit cubit;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    final draft = state.draft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Options',
                style: typography.body.lg.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (draft.questionType == McqQuestionType.multipleCompletion)
              FTooltip(
                tipBuilder: (_, _) =>
                    const Text('Fills options from statements i/ii/iii'),
                child: FButton(
                  variant: .outline,
                  size: .sm,
                  mainAxisSize: .min,
                  onPress: cubit.fillStandardCombinationOptions,
                  child: const Text('Fill standard i/ii/iii options'),
                ),
              ),
            const SizedBox(width: 8),
            FButton(
              variant: .ghost,
              size: .sm,
              mainAxisSize: .min,
              prefix: const Icon(FPhosphorIcons.plus, size: 14),
              onPress: draft.options.length < 6 ? cubit.addOption : null,
              child: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < draft.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 13),
                  child: Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.muted,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      BanglaOptionLabels.forIndex(i),
                      style: AppTypography.bangla(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.mutedForeground,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      McqSyncedTextField(
                        text: draft.options[i].text,
                        onChanged: (text) => cubit.updateOption(i, text),
                        hint: 'Option ${BanglaOptionLabels.forIndex(i)}',
                      ),
                      if (state.fieldErrors['option_$i'] != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          state.fieldErrors['option_$i']!,
                          style: typography.body.xs.copyWith(
                            color: colors.destructive,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: FTooltip(
                    tipBuilder: (_, _) => const Text('Mark as correct'),
                    child: FButton(
                      variant: draft.correctOption == draft.options[i].key
                          ? .primary
                          : .outline,
                      size: .sm,
                      mainAxisSize: .min,
                      onPress: () =>
                          cubit.setCorrectOption(draft.options[i].key),
                      child: Icon(
                        draft.correctOption == draft.options[i].key
                            ? FPhosphorIcons.checkCircle
                            : FPhosphorIcons.circle,
                        size: 16,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: FButton(
                    variant: .ghost,
                    size: .sm,
                    mainAxisSize: .min,
                    onPress: draft.options.length > 2
                        ? () => cubit.removeOption(i)
                        : null,
                    child: const Icon(FPhosphorIcons.x, size: 15),
                  ),
                ),
              ],
            ),
          ),
        if (state.fieldErrors['options'] != null)
          _errorText(context, state.fieldErrors['options']!),
        if (state.fieldErrors['correctOption'] != null) ...[
          const SizedBox(height: 4),
          _errorText(context, state.fieldErrors['correctOption']!),
        ],
        const SizedBox(height: 14),
        Text(
          'Explanation (answer key)',
          style: typography.body.xs.copyWith(color: colors.mutedForeground),
        ),
        const SizedBox(height: 4),
        McqSyncedTextField(
          text: draft.explanation,
          onChanged: (text) => cubit.setExplanation(text),
          hint: 'Shown to students after submission — \$...\$ LaTeX supported',
          maxLines: 4,
        ),
        if (state.fieldErrors['explanation'] != null) ...[
          const SizedBox(height: 4),
          _errorText(context, state.fieldErrors['explanation']!),
        ],
      ],
    );
  }

  Widget _errorText(BuildContext context, String message) {
    return Text(
      message,
      style: context.theme.typography.body.xs.copyWith(
        color: context.theme.colors.destructive,
      ),
    );
  }
}
