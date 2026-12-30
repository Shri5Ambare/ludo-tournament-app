// lib/widgets/ui/controls.dart
import 'package:flutter/material.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import 'weave.dart';
import 'tap.dart';

/// The app's main button: a painted block that sinks when pressed.
class BlockButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final Color color;
  final Color? foreground;
  final EdgeInsets padding;
  final double radius;

  const BlockButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.color = AppColors.marigold,
    this.foreground,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    this.radius = 16,
  });

  factory BlockButton.text(String label,
          {Key? key,
          required VoidCallback? onPressed,
          Color color = AppColors.marigold,
          Color? foreground,
          IconData? icon}) =>
      BlockButton(
        key: key,
        onPressed: onPressed,
        color: color,
        foreground: foreground,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 8)],
            Flexible(
              child: Text(tr(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontFamily: 'Mukta', fontSize: 18, fontWeight: FontWeight.w800, height: 1.4)),
            ),
          ],
        ),
      );

  @override
  State<BlockButton> createState() => _BlockButtonState();
}

class _BlockButtonState extends State<BlockButton> {
  static const double _depth = 5;
  bool _down = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final onPressed = withTap(context, widget.onPressed);
    final enabled = onPressed != null;
    final color = enabled ? widget.color : AppColors.cottonEdge;
    final ink = !enabled
        ? AppColors.inkSoft
        : widget.foreground ??
            (color.computeLuminance() > .35 ? AppColors.ink : AppColors.cotton);
    final sink = _down ? _depth - 1 : 0.0;
    return Semantics(
      button: true,
      enabled: enabled,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (f) => setState(() => _focused = f),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => onPressed?.call()),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: onPressed,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.darken(color, .28),
              borderRadius: BorderRadius.circular(widget.radius),
              border: _focused
                  ? Border.all(color: Colors.white, width: 3, strokeAlign: 1)
                  : null,
            ),
            padding: EdgeInsets.only(top: sink, bottom: _depth - sink),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: widget.padding,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(widget.radius),
              ),
              child: IconTheme.merge(
                data: IconThemeData(color: ink),
                child: DefaultTextStyle.merge(
                    style: TextStyle(color: ink), child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reading and form pages: teal bar with a woven edge over a cotton page.
class PageFrame extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? bottom;
  final List<Widget>? actions;
  final VoidCallback? onBack;
  const PageFrame(
      {super.key, required this.title, required this.child, this.bottom, this.actions, this.onBack});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: WovenAppBar(title: title, onBack: onBack, actions: actions),
        bottomNavigationBar: bottom == null
            ? null
            : SafeArea(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: bottom)),
        // Android 15 draws pages behind the navigation bar
        body: SafeArea(top: false, child: child),
      );
}

class WovenAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  const WovenAppBar({super.key, required this.title, this.onBack, this.actions});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 14);

  @override
  Widget build(BuildContext context) => AppBar(
        title: Text(tr(title)),
        leading: BackButton(
            onPressed: withTap(
                context, onBack ?? () => Navigator.of(context).maybePop())),
        actions: actions,
        bottom: const PreferredSize(
            preferredSize: Size.fromHeight(14), child: WeaveBand()),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 10),
        child: Semantics(
          header: true,
          child: Text(tr(text), style: AppType.display(fontSize: 21, color: AppColors.ink)),
        ),
      );
}

/// Pick exactly one of a few options.
class ChoiceBar<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const ChoiceBar(
      {super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: AppColors.lightCard, borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            for (final (v, label) in options)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: v == value,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    enableFeedback: false,
                    onTap: withTap(context, () => onChanged(v)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: v == value ? AppColors.table : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(tr(label),
                          maxLines: 1,
                          style: AppType.body(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: v == value ? AppColors.cotton : AppColors.ink)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class CoinCount extends StatelessWidget {
  final int coins;
  final Color color;
  const CoinCount(this.coins, {super.key, this.color = AppColors.cotton});
  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('{n} coins', {'n': coins}),
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.marigold,
              border: Border.all(color: AppColors.marigoldDeep, width: 3),
            ),
          ),
          const SizedBox(width: 6),
          Text(digits(coins),
              style: AppType.body(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
        ]),
      );
}
