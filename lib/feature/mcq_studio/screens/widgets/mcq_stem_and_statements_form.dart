// Bangla stem editor plus the dynamic statements list (i. ii. iii.) for
// multiple-completion and stimulus questions, with reorder + remove.
import 'imports/mcq_stem_and_statements_form_imports.dart';

class McqStemAndStatementsForm extends StatelessWidget {
  const McqStemAndStatementsForm({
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
    final showStatements = draft.questionType != McqQuestionType.simple;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Question Stem',
          style: typography.body.xs.copyWith(color: colors.mutedForeground),
        ),
        const SizedBox(height: 4),
        McqSyncedTextField(
          text: draft.title,
          onChanged: (text) => cubit.setTitle(text),
          hint: 'Bangla UTF-8 stem — use \$...\$ for LaTeX',
          maxLines: 4,
        ),
        if (state.fieldErrors['title'] != null) ...[
          const SizedBox(height: 4),
          _errorText(context, state.fieldErrors['title']!),
        ],
        if (showStatements) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Statements (i. ii. iii.)',
                  style: typography.body.xs.copyWith(
                    color: colors.mutedForeground,
                  ),
                ),
              ),
              FButton(
                variant: .outline,
                size: .sm,
                mainAxisSize: .min,
                prefix: const Icon(FPhosphorIcons.plus, size: 14),
                onPress: cubit.addStatement,
                child: const Text('Add statement'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < draft.statements.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 15),
                    child: SizedBox(
                      width: 22,
                      child: Text(
                        '${_romanNumeral(i + 1)}.',
                        style: typography.body.sm.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        McqSyncedTextField(
                          text: draft.statements[i],
                          onChanged: (text) => cubit.updateStatement(i, text),
                          hint: 'Statement ${_romanNumeral(i + 1)} in Bangla',
                        ),
                        if (state.fieldErrors['statement_$i'] != null) ...[
                          const SizedBox(height: 4),
                          _errorText(
                            context,
                            state.fieldErrors['statement_$i']!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Row(
                      children: [
                        FButton(
                          variant: .ghost,
                          size: .sm,
                          mainAxisSize: .min,
                          onPress: i > 0
                              ? () => cubit.moveStatement(i, -1)
                              : null,
                          child: const Icon(FPhosphorIcons.arrowUp, size: 15),
                        ),
                        FButton(
                          variant: .ghost,
                          size: .sm,
                          mainAxisSize: .min,
                          onPress: i < draft.statements.length - 1
                              ? () => cubit.moveStatement(i, 1)
                              : null,
                          child: const Icon(FPhosphorIcons.arrowDown, size: 15),
                        ),
                        FButton(
                          variant: .ghost,
                          size: .sm,
                          mainAxisSize: .min,
                          onPress: () => cubit.removeStatement(i),
                          child: const Icon(FPhosphorIcons.x, size: 15),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (state.fieldErrors['statements'] != null) ...[
            const SizedBox(height: 4),
            _errorText(context, state.fieldErrors['statements']!),
          ],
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

  String _romanNumeral(int n) {
    const numerals = ['i', 'ii', 'iii', 'iv', 'v', 'vi'];
    if (n >= 1 && n <= numerals.length) return numerals[n - 1];
    return '$n';
  }
}
