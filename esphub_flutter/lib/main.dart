import 'package:flutter/material.dart';

import 'app.dart';
import 'data/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = AppSettings();
  await settings.load();
  runApp(ESPhubApp(settings: settings));
}
