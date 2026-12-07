import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_theme.dart';
import '../localization/locale_controller.dart';

class BrandBadge extends StatelessWidget {
  const BrandBadge({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.orange,
      borderRadius: BorderRadius.circular(size * 0.24),
    ),
    child: Text(
      'T',
      style: TextStyle(
        color: Colors.white,
        fontSize: size * 0.54,
        height: 1,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class SummaryMetricCard extends StatelessWidget {
  const SummaryMetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.valueColor,
    this.background,
  });

  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color? valueColor;
  final Color? background;

  @override
  Widget build(BuildContext context) => Card(
    color: background,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, size: 19, color: valueColor ?? AppColors.muted),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              color: valueColor ?? AppColors.ink,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
    ),
  );
}

enum TentStatusTone { orange, green, red, neutral }

class TentStatusPill extends StatelessWidget {
  const TentStatusPill({
    super.key,
    required this.label,
    this.tone = TentStatusTone.neutral,
  });
  final String label;
  final TentStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      TentStatusTone.orange => (AppColors.amberSoft, AppColors.amber),
      TentStatusTone.green => (AppColors.greenSoft, AppColors.green),
      TentStatusTone.red => (AppColors.redSoft, AppColors.red),
      TentStatusTone.neutral => (AppColors.orangeSoft, AppColors.ink),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class TentDateBadge extends StatelessWidget {
  const TentDateBadge({super.key, required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 58,
    decoration: BoxDecoration(
      color: AppColors.orangeSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${date.day}',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: 20,
            color: AppColors.orange,
          ),
        ),
        Text(
          DateFormat.MMM(
            Localizations.localeOf(context).toLanguageTag(),
          ).format(date).toUpperCase(),
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: AppColors.orange),
        ),
      ],
    ),
  );
}

class TentBottomNavigation extends StatelessWidget {
  const TentBottomNavigation({
    super.key,
    required this.labels,
    required this.icons,
    required this.selectedIndex,
    required this.onSelected,
  });
  final List<String> labels;
  final List<IconData> icons;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: AppColors.surface,
      border: Border(top: BorderSide(color: AppColors.line)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 68,
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selectedIndex,
                  label: labels[i],
                  child: InkWell(
                    onTap: () => onSelected(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icons[i],
                          size: 22,
                          color: i == selectedIndex
                              ? AppColors.orange
                              : AppColors.muted,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: i == selectedIndex
                                    ? AppColors.orange
                                    : AppColors.muted,
                                fontWeight: i == selectedIndex
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.orangeSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, size: 30, color: AppColors.orange),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    String language,
  ) async {
    try {
      await ref.read(localeControllerProvider.notifier).setLanguage(language);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).languageSaveFailed),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final selected = ref.watch(localeControllerProvider).languageCode;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: Text(strings.english),
          selected: selected == 'en',
          onSelected: (_) => _choose(context, ref, 'en'),
        ),
        ChoiceChip(
          label: Text(strings.hindi),
          selected: selected == 'hi',
          onSelected: (_) => _choose(context, ref, 'hi'),
        ),
      ],
    );
  }
}
