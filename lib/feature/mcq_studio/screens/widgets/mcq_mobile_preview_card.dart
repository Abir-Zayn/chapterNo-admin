// Live 360dp student phone preview: stimulus card + diagram, stem,
// statements, ক-ঘ option rows, metadata chips, and the answer/explanation
// reveal switch in the header. Solid surfaces only — no blur.
import 'imports/mcq_mobile_preview_card_imports.dart';

class McqMobilePreviewCard extends StatefulWidget {
  const McqMobilePreviewCard({super.key, required this.state});

  final McqStudioState state;

  @override
  State<McqMobilePreviewCard> createState() => _McqMobilePreviewCardState();
}

class _McqMobilePreviewCardState extends State<McqMobilePreviewCard> {
  bool _showAnswer = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    final draft = widget.state.draft;
    final isLink = draft.stimulusMode == McqStimulusMode.link;
    final linked = widget.state.linkedStimulus;
    final stimulusContent = isLink
        ? (linked?.contentBn ?? '')
        : draft.stimulusContentBn;
    final stimulusMedia = isLink ? linked?.mediaUrl : draft.stimulusMediaUrl;
    final boardLabel = _boardLabel(draft.boardId);

    return Container(
      width: 360,
      constraints: const BoxConstraints(maxHeight: 720),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.muted,
              border: Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '360dp Student Preview',
                    style: typography.body.sm.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FSwitch(
                  value: _showAnswer,
                  onChange: (value) => setState(() => _showAnswer = value),
                  label: Text(
                    'Show Answer & Explanation',
                    style: typography.body.xs,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (draft.isStimulus &&
                      (stimulusContent.trim().isNotEmpty ||
                          stimulusMedia != null)) ...[
                    _stimulusCard(context, stimulusContent, stimulusMedia),
                    const SizedBox(height: 12),
                  ],
                  SharedMathPreviewText(
                    text: draft.title.isEmpty
                        ? 'প্রশ্ন (stem will appear here…)'
                        : draft.title,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                  if (draft.statements.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (var i = 0; i < draft.statements.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: SharedMathPreviewText(
                          text:
                              '${_romanNumeral(i + 1)}. ${draft.statements[i]}',
                          fontSize: 13.5,
                        ),
                      ),
                  ],
                  const SizedBox(height: 12),
                  for (var i = 0; i < draft.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: McqPreviewOptionRow(
                        index: i,
                        option: draft.options[i],
                        isCorrect:
                            _showAnswer &&
                            draft.options[i].key == draft.correctOption,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusBadge.neutral(draft.difficulty.label),
                      StatusBadge.neutral(draft.sourceType.label),
                      if (boardLabel != null || draft.examYear != null)
                        StatusBadge.neutral(
                          [?boardLabel, ?draft.examYear].join(' · '),
                        ),
                    ],
                  ),
                  if (_showAnswer) ...[
                    const SizedBox(height: 12),
                    McqPreviewExplanationBox(
                      explanation: draft.explanation,
                      correctOption: draft.correctOption,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stimulusCard(BuildContext context, String content, String? mediaUrl) {
    final colors = context.theme.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (content.trim().isNotEmpty)
            SharedMathPreviewText(
              text: content,
              fontSize: 13.5,
              maxLines: 10,
              overflow: TextOverflow.ellipsis,
            ),
          if (mediaUrl != null) ...[
            if (content.trim().isNotEmpty) const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                mediaUrl,
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => SizedBox(
                  height: 40,
                  child: Icon(
                    FPhosphorIcons.imageBroken,
                    size: 20,
                    color: colors.mutedForeground,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _boardLabel(String? boardId) {
    if (boardId == null) return null;
    for (final board in widget.state.boards) {
      if (board.id == boardId) {
        return board.nameBn.isNotEmpty ? board.nameBn : board.nameEn;
      }
    }
    return boardId;
  }

  String _romanNumeral(int n) {
    const numerals = ['i', 'ii', 'iii', 'iv', 'v', 'vi'];
    if (n >= 1 && n <= numerals.length) return numerals[n - 1];
    return '$n';
  }
}
