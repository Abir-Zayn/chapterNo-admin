// Stimulus (উদ্দীপক) authoring: create/edit passage with LaTeX + diagram
// upload, or link an existing non-archived chapter stimulus.
import 'imports/mcq_stimulus_section_imports.dart';

class McqStimulusSection extends StatelessWidget {
  const McqStimulusSection({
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
    final isLink = draft.stimulusMode == McqStimulusMode.link;
    final mediaUrl = isLink
        ? state.linkedStimulus?.mediaUrl
        : draft.stimulusMediaUrl;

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
              Expanded(
                child: Text(
                  'Stimulus (উদ্দীপক)',
                  style: typography.body.lg.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FSwitch(
                value: isLink,
                onChange: (_) => cubit.setStimulusMode(
                  isLink ? McqStimulusMode.create : McqStimulusMode.link,
                ),
                label: Text('Link existing', style: typography.body.sm),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLink) ...[
            FSelect<String>.rich(
              label: const Text('Existing chapter stimuli'),
              enabled: state.stimuli.isNotEmpty,
              control: FSelectControl<String>.lifted(
                value: draft.stimulusId,
                onChange: (value) => cubit.setStimulusId(value),
              ),
              format: _stimulusLabel,
              children: [
                for (final stimulus in state.stimuli)
                  FSelectItem<String>(
                    value: stimulus.id,
                    title: Text(
                      _stimulusLabel(stimulus.id),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
              ],
            ),
            if (state.linkedStimulus != null) ...[
              const SizedBox(height: 10),
              _passageCard(context, state.linkedStimulus!.contentBn),
            ],
          ] else ...[
            McqSyncedTextField(
              text: draft.stimulusContentBn,
              onChanged: (text) => cubit.setStimulusContent(text),
              hint: 'Bangla UTF-8 passage — \$...\$ LaTeX supported',
              maxLines: 6,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FButton(
                  variant: .outline,
                  size: .sm,
                  mainAxisSize: .min,
                  prefix: state.isUploading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: FCircularProgress(size: .sm),
                        )
                      : const Icon(FPhosphorIcons.image, size: 15),
                  onPress: state.isUploading ? null : () => _pickDiagram(),
                  child: Text(
                    state.isUploading
                        ? 'Uploading…'
                        : mediaUrl == null
                        ? 'Upload Diagram (PNG/JPG/WebP ≤ 2 MB)'
                        : 'Replace Diagram',
                  ),
                ),
                if (mediaUrl != null) ...[
                  const SizedBox(width: 8),
                  FButton(
                    variant: .ghost,
                    size: .sm,
                    mainAxisSize: .min,
                    onPress: () => _removeDiagram(),
                    child: const Text('Remove'),
                  ),
                ],
              ],
            ),
          ],
          if (mediaUrl != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                mediaUrl,
                width: double.infinity,
                height: 130,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 60,
                  alignment: Alignment.center,
                  color: colors.muted,
                  child: Icon(
                    FPhosphorIcons.imageBroken,
                    size: 22,
                    color: colors.mutedForeground,
                  ),
                ),
              ),
            ),
          ],
          if (state.fieldErrors['stimulus'] != null) ...[
            const SizedBox(height: 8),
            Text(
              state.fieldErrors['stimulus']!,
              style: typography.body.xs.copyWith(color: colors.destructive),
            ),
          ],
        ],
      ),
    );
  }

  Widget _passageCard(BuildContext context, String content) {
    final colors = context.theme.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: SharedMathPreviewText(
        text: content,
        fontSize: 13.5,
        maxLines: 8,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  String _stimulusLabel(String id) {
    for (final stimulus in state.stimuli) {
      if (stimulus.id == id) {
        final collapsed = stimulus.contentBn
            .replaceAll('\n', ' ')
            .replaceAll('  ', ' ');
        final text = collapsed.length > 48
            ? '${collapsed.substring(0, 48)}…'
            : collapsed;
        return text;
      }
    }
    return id;
  }

  Future<void> _pickDiagram() async {
    // file_picker 13: static pickFiles returns a list; no .platform singleton.
    // Read bytes (not a path) so the upload also works on Flutter web.
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
    );
    final file = files.firstOrNull;
    if (file == null) return;
    final size = await file.length();
    if (size != null && size > 2 * 1024 * 1024) {
      cubit.reportError('Diagram must be 2 MB or smaller.');
      return;
    }
    final bytes = await file.readAsBytes();
    await cubit.uploadDiagram(bytes: bytes, fileName: file.name);
  }

  void _removeDiagram() {
    // Linked stimuli are shared: removing only detaches the local draft.
    if (state.draft.stimulusMode == McqStimulusMode.link) {
      cubit.setStimulusId(null);
    } else {
      cubit.removeDiagram();
    }
  }
}
