import 'package:flutter/widgets.dart';
import 'package:sling_puck/main.dart' show SlingPuckApp;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SlingPuckApp(offlineDemo: true));
}
