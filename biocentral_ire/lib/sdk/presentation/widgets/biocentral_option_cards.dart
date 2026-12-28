import 'package:biocentral/sdk/presentation/style/biocentral_spacing.dart';
import 'package:biocentral/sdk/presentation/style/biocentral_typography.dart';
import 'package:flutter/material.dart';

/// One choice in [BiocentralOptionCards]
class BiocentralOptionCard<T> {
  final T value;
  final String title;
  final String description;

  /// Optional: shown next to the title, e.g. 'Recommended'
  final String? badge;

  /// Optional: when this option is the right choice, shown below the description (T7). Starts with "Use this when"
  final String? whenToUse;

  /// Optional: why the option can't be chosen right now (S-05). The card stays visible but disabled
  final String? disabledReason;

  /// Optional: settings of this option, shown inside the card while it is selected
  final Widget Function()? buildSettings;

  const BiocentralOptionCard({
    required this.value,
    required this.title,
    required this.description,
    this.badge,
    this.whenToUse,
    this.disabledReason,
    this.buildSettings,
  });

  bool get enabled => disabledReason == null;
}

/// Single choice as a column of outlined cards: radio, title and one line of explanation per option.
/// The selected card shows its settings
class BiocentralOptionCards<T> extends StatelessWidget {
  final List<BiocentralOptionCard<T>> options;
  final T? selected;
  final void Function(T value) onSelected;

  const BiocentralOptionCards({required this.options, required this.selected, required this.onSelected, super.key});

  @override
  Widget build(BuildContext context) {
    return RadioGroup<T>(
      groupValue: selected,
      onChanged: (T? value) {
        if (value != null) {
          onSelected(value);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options) ...[
            _buildCard(context, option),
            if (option != options.last) const SizedBox(height: BiocentralSpacing.s),
          ],
        ],
      ),
    );
  }

  Widget _buildCard(BuildContext context, BiocentralOptionCard<T> option) {
    final ThemeData theme = Theme.of(context);
    final bool isSelected = option.value == selected;
    final Color disabledColor = theme.colorScheme.onSurface.withValues(alpha: 0.38);
    return Card.outlined(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BiocentralRadius.l),
        side: BorderSide(
          color: isSelected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
          width: isSelected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: option.enabled && !isSelected ? () => onSelected(option.value) : null,
        child: Padding(
          padding: const EdgeInsets.all(BiocentralSpacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Radio<T>(
                    value: option.value,
                    enabled: option.enabled,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: BiocentralSpacing.s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: BiocentralSpacing.s,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              option.title,
                              style: theme.textTheme.titleSmall?.copyWith(color: option.enabled ? null : disabledColor),
                            ),
                            if (option.badge != null && option.enabled)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: BiocentralSpacing.s,
                                  vertical: BiocentralSpacing.xxs,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(BiocentralRadius.s),
                                ),
                                child: Text(
                                  option.badge!,
                                  style: theme.textTheme.labelSmall
                                      ?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: BiocentralSpacing.xxs),
                        Text(option.description, style: BiocentralTypography.helper(context)),
                        // Set apart from the description by its italics, so "what it does" and "when to use it"
                        // are not read as one paragraph (T7)
                        if (option.whenToUse != null) ...[
                          const SizedBox(height: BiocentralSpacing.xxs),
                          Text(
                            option.whenToUse!,
                            style: BiocentralTypography.helper(context).copyWith(fontStyle: FontStyle.italic),
                          ),
                        ],
                        if (!option.enabled) ...[
                          const SizedBox(height: BiocentralSpacing.xxs),
                          Text(option.disabledReason!, style: BiocentralTypography.helper(context)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (isSelected && option.buildSettings != null)
                Padding(
                  padding: const EdgeInsets.only(top: BiocentralSpacing.m),
                  child: option.buildSettings!(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
