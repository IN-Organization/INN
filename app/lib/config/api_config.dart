import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Backend API base URL for INN (no trailing slash).
/// Loaded from .env (INN_API_URL) when you run the app; edit .env for device/emulator (use your PC IP).
///
/// - Same machine / desktop: http://localhost:3000
/// - Device or emulator: use your host machine's IP, e.g. http://192.168.1.9:3000
///   (Find IP: Windows → ipconfig  |  Mac/Linux → ifconfig)
String get kInnApiBaseUrl =>
    dotenv.env['INN_API_URL'] ??
    const String.fromEnvironment(
      'INN_API_URL',
      defaultValue: 'http://localhost:3000',
    );
