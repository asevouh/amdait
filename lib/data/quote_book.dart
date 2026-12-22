import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/day.dart';

/// Motivational phrases bundled with the app, one per day.
class QuoteBook {
  const QuoteBook(this._quotes);

  final List<String> _quotes;

  static Future<QuoteBook> load({String languageCode = 'ar'}) async {
    final source = await rootBundle.loadString(
      'assets/quotes/quotes_$languageCode.json',
    );
    return QuoteBook((jsonDecode(source) as List<Object?>).cast<String>());
  }

  /// The same phrase for the whole of [day]. Null if there are no phrases.
  String? quoteFor(Day day) =>
      _quotes.isEmpty ? null : _quotes[day.epoch % _quotes.length];
}
