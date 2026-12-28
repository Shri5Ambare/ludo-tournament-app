// lib/screens/settings/privacy_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../../core/theme/app_theme.dart';
import '../../widgets/ui/controls.dart';

/// The privacy policy, readable without a connection. The same text is on the
/// web page linked from Google Play (docs/privacy-policy.html).
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  static const String asset = 'assets/legal/privacy_policy.txt';

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  late final Future<String> _text = rootBundle.loadString(PrivacyScreen.asset);

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Privacy policy',
        child: FutureBuilder(
          future: _text,
          builder: (_, snap) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              // The first line is the page title, already in the bar
              for (final line in (snap.data ?? '').trim().split('\n').skip(1))
                if (line.startsWith('# '))
                  SectionTitle(line.substring(2))
                else
                  Padding(
                    padding: EdgeInsets.only(top: 8, left: line.startsWith('- ') ? 12 : 0),
                    child: Text(
                        line.startsWith('- ') ? '•  ${line.substring(2)}' : line,
                        style: AppType.body(fontSize: 16, height: 1.45)),
                  ),
            ],
          ),
        ),
      );
}
