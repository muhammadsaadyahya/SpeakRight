import 'package:permission_handler/permission_handler.dart';

enum MicPermissionResult { granted, denied, permanentlyDenied }

/// Ask for the microphone permission (PRD US-2.1 AC5).
///
/// - denied: the user said no this time; we can ask again later.
/// - permanentlyDenied: Android won't show the prompt again; the only way
///   is the system settings page ([openMicSettings]).
Future<MicPermissionResult> ensureMicPermission() async {
  var status = await Permission.microphone.status;
  if (status.isGranted) return MicPermissionResult.granted;
  status = await Permission.microphone.request();
  if (status.isGranted) return MicPermissionResult.granted;
  if (status.isPermanentlyDenied || status.isRestricted) {
    return MicPermissionResult.permanentlyDenied;
  }
  return MicPermissionResult.denied;
}

Future<bool> openMicSettings() => openAppSettings();
