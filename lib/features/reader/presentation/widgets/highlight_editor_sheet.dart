import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/sun_reader_theme.dart';
import '../../domain/annotation.dart';

class HighlightEditorSheet extends StatefulWidget {
  const HighlightEditorSheet({
    super.key,
    required this.annotation,
    required this.onSave,
    required this.onDelete,
  });

  final ReaderAnnotation annotation;
  final void Function(String? note, int colorArgb) onSave;
  final VoidCallback onDelete;

  static const inkColors = [
    0x99FFD54F, // Amber
    0x9981C784, // Sage
    0x99E57373, // Rose
    0x9964B5F6, // Sky
  ];

  @override
  State<HighlightEditorSheet> createState() => _HighlightEditorSheetState();
}

class _HighlightEditorSheetState extends State<HighlightEditorSheet> {
  late final TextEditingController _noteController;
  late int _colorArgb;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.annotation.note ?? '');
    _colorArgb =
        widget.annotation.colorArgb ?? HighlightEditorSheet.inkColors.first;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.sunPalette;
    final quote = widget.annotation.locator.highlightText ?? '';

    return SunSheet(
      subtitle: 'Annotation',
      title: 'Highlight & Margin Note',
      avoidKeyboard: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (quote.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: Color(_colorArgb), width: 3.5),
                ),
              ),
              child: Text(
                quote,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontStyle: FontStyle.italic,
                  fontSize: 14.5,
                  height: 1.4,
                  color: palette.ink,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              for (final argb in HighlightEditorSheet.inkColors)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _colorArgb = argb),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Color(argb),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _colorArgb == argb
                              ? palette.ink
                              : palette.divider,
                          width: _colorArgb == argb ? 2.2 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _noteController,
            maxLines: 3,
            style: TextStyle(fontSize: 14, color: palette.ink),
            decoration: SunReaderTheme.inputDecoration(
              palette,
              hintText: 'Add a margin note…',
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: SunPillButton(
                  label: 'Delete',
                  style: SunPillStyle.outline,
                  expand: true,
                  onTap: widget.onDelete,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SunPillButton(
                  label: 'Save note',
                  style: SunPillStyle.primary,
                  expand: true,
                  onTap: () =>
                      widget.onSave(_noteController.text.trim(), _colorArgb),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
