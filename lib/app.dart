import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/app_database.dart';
import 'data/quote_book.dart';
import 'l10n/app_localizations.dart';
import 'platform/native_bridge.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';
import 'ui/common/formatting.dart';
import 'ui/home/home_screen.dart';
import 'ui/icons/task_icon.dart';

class AmdaitApp extends StatefulWidget {
  const AmdaitApp({super.key});

  @override
  State<AmdaitApp> createState() => _AmdaitAppState();
}

class _AmdaitAppState extends State<AmdaitApp> {
  AppController? _controller;
  QuoteBook _quotes = const QuoteBook([]);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final (database, quotes) = await (
        AppDatabase.open(),
        QuoteBook.load(),
      ).wait;
      final native = NativeBridge();
      unawaited(native.setIcons(iconCodePoints()));
      final controller = AppController(database: database, native: native);
      await controller.initialize();
      if (!mounted) return;
      setState(() {
        _controller = controller;
        _quotes = quotes;
        _failed = false;
      });
    } catch (error, stackTrace) {
      developer.log('Startup failed', error: error, stackTrace: stackTrace);
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final app = MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => context.l10n.appName,
      theme: AppTheme.dark(),
      locale: const Locale('ar'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemBars,
        child: child!,
      ),
      home: _failed
          ? _StartupError(onRetry: _start)
          : controller == null
          ? const Scaffold()
          : HomeScreen(quotes: _quotes),
    );
    return controller == null
        ? app
        : AppScope(controller: controller, child: app);
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            spacing: 12,
            children: [
              Text(
                context.l10n.startupError,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              Text(
                context.l10n.startupErrorHint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              FilledButton(onPressed: onRetry, child: Text(context.l10n.retry)),
            ],
          ),
        ),
      ),
    ),
  );
}
