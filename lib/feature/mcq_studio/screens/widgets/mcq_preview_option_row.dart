// Answer-aware pieces of the student preview: the option row (green when it
// is the correct answer and the reveal switch is on) and the explanation box.
// Solid success surfaces only — no blur.
import 'imports/mcq_preview_option_row_imports.dart';

({Color background, Color foreground, Color border}) _successColors(
  bool dark,
) => dark
    ? (
        background: const Color(0xFF0F291A),
        foreground: const Color(0xFF4ADE80),
        border: const Color(0xFF166534),
      )
    : (
        background: const Color(0xFFF0FDF4),
        foreground: const Color(0xFF16A34A),
        border: const Color(0xFFBBF7D0),
      );

class McqPreviewOptionRow extends StatelessWidget {
  const McqPreviewOptionRow({
    super.key,
    required this.index,
    required this.option,
    required this.isCorrect,
  });

  final int index;
  final McqOption option;
  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final success = _successColors(colors.brightness == Brightness.dark);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isCorrect ? success.background : colors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isCorrect ? success.border : colors.border,
          width: isCorrect ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isCorrect ? success.foreground : colors.muted,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              BanglaOptionLabels.forIndex(index),
              style: AppTypography.bangla(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isCorrect ? success.background : colors.mutedForeground,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SharedMathPreviewText(
              text: option.text.isEmpty ? '—' : option.text,
              fontSize: 14,
            ),
          ),
          if (isCorrect)
            Icon(
              FPhosphorIcons.checkCircle,
              size: 18,
              color: success.foreground,
            ),
        ],
      ),
    );
  }
}

class McqPreviewExplanationBox extends StatelessWidget {
  const McqPreviewExplanationBox({
    super.key,
    required this.explanation,
    required this.correctOption,
  });

  final String explanation;
  final String correctOption;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final success = _successColors(colors.brightness == Brightness.dark);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: success.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: success.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                FPhosphorIcons.checkCircle,
                size: 14,
                color: success.foreground,
              ),
              const SizedBox(width: 6),
              Text(
                'Explanation',
                style: context.theme.typography.body.xs.copyWith(
                  fontWeight: FontWeight.w700,
                  color: success.foreground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SharedMathPreviewText(
            text: explanation.trim().isEmpty
                ? 'Correct option: '
                      '${BanglaOptionLabels.forKey(correctOption)}'
                : explanation,
            fontSize: 13.5,
          ),
        ],
      ),
    );
  }
}
