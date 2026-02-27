/// Backend API base URL for INN (no trailing slash).
///
/// - Same machine / desktop: http://localhost:3000
/// - Real device (phone): use your PC's IP so the phone can reach the backend, e.g. http://192.168.1.5:3000
///   Find IP: Windows → ipconfig  |  Mac/Linux → ifconfig or "ip addr"
///   PC and phone must be on the same Wi‑Fi.
///
/// Override without editing: flutter run --dart-define=INN_API_URL=http://192.168.1.5:3000
const String kInnApiBaseUrl = String.fromEnvironment(
  'INN_API_URL',
  defaultValue: 'http://localhost:3000',
);
