import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'services/app_state.dart';
import 'services/error_reporter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 2.0.0: monitoramento de erros (só fora do modo de desenvolvimento).
  if (!kDebugMode) ErrorReporter.install();
  final flutterOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    flutterOnError?.call(details);
    ErrorReporter.report('flutter', details.exception, details.stack);
  };
  final platformOnError = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorReporter.report('platform', error, stack);
    return platformOnError?.call(error, stack) ?? false;
  };
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..load(),
      child: const RpgSheetApp(),
    ),
  );
}
