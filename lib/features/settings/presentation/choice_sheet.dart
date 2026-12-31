import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_icon.dart';

/// Picks one of any number of options. Each is written in its own language, so
/// the list also works for someone who cannot read the current one.
Future<void> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required Map<T, String> options,
  required T selected,
  required ValueChanged<T> onSelected,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 26, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
              child: Text(title, style: text.headlineSmall),
            ),
            for (final MapEntry(key: value, value: label) in options.entries)
              Semantics(
                button: true,
                inMutuallyExclusiveGroup: true,
                selected: value == selected,
                child: InkWell(
                  onTap: () {
                    onSelected(value);
                    Navigator.pop(context);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(label, style: text.titleMedium)),
                        if (value == selected) const AppIcon(AppGlyph.check),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  },
);
