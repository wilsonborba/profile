import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Capture the browser launch URI before URL strategy initialization so
  // /sync?auth_exchange_token=... callbacks stay intact on frame 1.
  final Uri initialUri = Uri.base;
  usePathUrlStrategy();
  runApp(ProfileApp(launchUri: initialUri));
}
