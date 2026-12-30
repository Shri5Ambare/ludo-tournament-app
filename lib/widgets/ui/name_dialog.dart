import 'package:flutter/material.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import 'tap.dart';

/// Asks for the player's name. Null if they close it.
Future<String?> askForName(BuildContext context,
    {required String title, required String current}) {
  final field = TextEditingController(text: current);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr(title)),
      content: TextField(
        controller: field,
        autofocus: true,
        maxLength: 14,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(
            onPressed: withTap(ctx, () => Navigator.pop(ctx, field.text)),
            child: Text(tr('Save name'),
                style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary))),
      ],
    ),
  );
}
