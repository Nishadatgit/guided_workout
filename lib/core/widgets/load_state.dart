import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// Something read from storage.
sealed class LoadState<T> {
  const LoadState();
}

final class Loading<T> extends LoadState<T> {
  const Loading();
}

final class LoadFailed<T> extends LoadState<T> {
  const LoadFailed();
}

final class Loaded<T> extends LoadState<T> {
  const Loaded(this.value);

  final T value;
}

/// A list's place while it loads. The list is local and normally there within
/// a frame or two, so nothing flashes unless it is slow.
class LoadingRows extends StatelessWidget {
  const LoadingRows({super.key});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.of(context).rule;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Semantics(
      label: AppLocalizations.of(context).loading,
      child: TweenAnimationBuilder(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 400),
        curve: const Interval(.5, 1),
        builder: (context, opacity, child) =>
            Opacity(opacity: opacity, child: child),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final width in const [180.0, 130.0, 160.0]) ...[
              const SizedBox(height: 24),
              bar(width, 18),
              const SizedBox(height: 10),
              bar(width * .7, 13),
              const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }
}

/// What a list says when it has nothing to show.
class ListMessage extends StatelessWidget {
  const ListMessage({super.key, this.title, required this.body, this.onRetry});

  final String? title;
  final String body;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 60, 6, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title case final title?) ...[
            Text(title, style: text.headlineSmall),
            const SizedBox(height: 6),
          ],
          Text(
            body,
            style: text.bodyLarge!.copyWith(
              fontSize: 19,
              color: AppColors.of(context).inkSoft,
            ),
          ),
          if (onRetry case final onRetry?) ...[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 52),
                textStyle: text.labelLarge,
              ),
              child: Text(AppLocalizations.of(context).tryAgain),
            ),
          ],
        ],
      ),
    );
  }
}
