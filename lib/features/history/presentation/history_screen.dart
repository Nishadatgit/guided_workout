import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/display_text.dart';
import '../../../core/widgets/load_state.dart';
import '../../../core/widgets/rep_marks.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/session_record.dart';
import 'history_cubit.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.padding});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = context.watch<HistoryCubit>().state;
    final rows = switch (state) {
      Loading() => const [LoadingRows()],
      LoadFailed() => [
        ListMessage(
          body: l10n.historyLoadFailed,
          onRetry: context.read<HistoryCubit>().load,
        ),
      ],
      Loaded(value: []) => [
        ListMessage(title: l10n.emptyHistoryTitle, body: l10n.emptyHistoryBody),
      ],
      Loaded(value: final records) => _byDay(records),
    };
    return ListView.builder(
      padding: padding,
      itemCount: rows.length + 1,
      itemBuilder: (context, index) => index == 0
          ? DisplayText(
              l10n.historyTitle,
              style: Theme.of(context).textTheme.headlineLarge!,
            )
          : rows[index - 1],
    );
  }

  static List<Widget> _byDay(List<SessionRecord> records) {
    final rows = <Widget>[];
    DateTime? day;
    for (final record in records) {
      final recordDay = DateUtils.dateOnly(record.finishedAt);
      if (recordDay != day) rows.add(_DayHeading(recordDay));
      day = recordDay;
      rows.add(_SessionRow(record, key: ValueKey(record.id)));
    }
    return rows;
  }
}

/// The app may only be translated to "English", but 25 December and December 25
/// are both that. The phone knows which, as long as it is the same language.
String _dateLocale(BuildContext context) {
  final app = Localizations.localeOf(context);
  final phone = View.of(context).platformDispatcher.locale;
  return phone.languageCode == app.languageCode &&
          DateFormat.localeExists(phone.toString())
      ? phone.toString()
      : app.toString();
}

class _DayHeading extends StatelessWidget {
  const _DayHeading(this.day);

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final locale = _dateLocale(context);
    final label = switch (day) {
      _ when DateUtils.isSameDay(day, now) => l10n.today,
      _ when DateUtils.isSameDay(day, yesterday) => l10n.yesterday,
      _ when day.year == now.year => DateFormat.MMMMEEEEd(locale).format(day),
      _ => DateFormat.yMMMMEEEEd(locale).format(day),
    };
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 2),
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleSmall!
              .copyWith(color: AppColors.of(context).inkSoft),
        ),
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow(this.record, {super.key});

  final SessionRecord record;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final soft = text.bodyMedium!.copyWith(color: colors.inkSoft);
    final locale = _dateLocale(context);
    final time = MediaQuery.alwaysUse24HourFormatOf(context)
        ? DateFormat.Hm(locale)
        : DateFormat.jm(locale);

    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.deleteSession): () =>
            _delete(context),
      },
      child: Dismissible(
        key: ValueKey(record.id),
        onDismissed: (_) => _delete(context),
        background: ColoredBox(
          color: colors.discard,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [AppIcon(AppGlyph.trash), AppIcon(AppGlyph.trash)],
            ),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: colors.ground,
            border: Border(bottom: BorderSide(color: colors.rule, width: 1.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: DisplayText(
                      record.exerciseName,
                      style: text.titleLarge!.copyWith(fontSize: 19),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(time.format(record.finishedAt), style: soft),
                ],
              ),
              Text(
                record.isComplete
                    ? l10n.sessionComplete(
                        l10n.setCount(record.sets),
                        l10n.repCount(record.plannedReps),
                      )
                    : l10n.sessionPartial(
                        record.completedReps,
                        record.plannedReps,
                      ),
                style: soft,
              ),
              const SizedBox(height: 9),
              RepMarks(
                sets: record.sets,
                reps: record.repsPerSet,
                completed: record.completedReps,
                markSize: const Size(9, 16),
                done: colors.done,
                notDone: colors.rule,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    // The row is gone by the time these are needed.
    final cubit = context.read<HistoryCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final isDeleted = await cubit.delete(record);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        isDeleted
            ? SnackBar(
                content: Text(l10n.sessionDeleted),
                persist: false,
                duration: const Duration(seconds: 5),
                action: SnackBarAction(
                  label: l10n.undo,
                  onPressed: () => cubit.restore(record),
                ),
              )
            : SnackBar(content: Text(l10n.historyDeleteFailed)),
      );
  }
}
