import 'package:flutter/material.dart';

import 'l10n/app_localizations.dart';

void main() => runApp(const AmdaitApp());

class AmdaitApp extends StatelessWidget {
  const AmdaitApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(),
  );
}
