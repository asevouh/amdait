import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Makes the Material date pickers match the digits used elsewhere.
  DateFormat.useNativeDigitsByDefaultFor('ar', false);
  runApp(const AmdaitApp());
}
