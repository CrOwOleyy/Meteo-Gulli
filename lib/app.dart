import 'package:material_ui/material_ui.dart';

import 'core/constants.dart';
import 'core/theme.dart';
import 'ui/screens/splash_screen.dart';

class MeteoTobooApp extends StatelessWidget {
  const MeteoTobooApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const SplashScreen(),
    );
  }
}
