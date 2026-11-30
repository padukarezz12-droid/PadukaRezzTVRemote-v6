import 'package:android_tv_remote/android_tv_remote.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'src/app.dart';
import 'src/app_settings.dart';
import 'src/core/app_error.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferences are optional: a storage issue must not prevent the remote
  // protocol from starting with its safe dark-theme defaults.
  await AppSettingsStore.instance.load();

  String? startupError;
  try {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    await AndroidTVRemote.init(basePath: documentsDirectory.path);
  } catch (error, stackTrace) {
    final classified = classifyError(error);
    startupError = '${classified.message} (${classified.code})';
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'Paduka Rezz TV Remote startup',
        context: ErrorDescription(
          'while initializing persistent TV pairing storage',
        ),
      ),
    );
  }

  runApp(PadukaRezzApp(startupError: startupError));
}
