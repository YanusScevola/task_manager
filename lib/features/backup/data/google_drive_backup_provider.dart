import 'package:task_manager_app/features/backup/domain/backup_provider.dart';

class GoogleDriveBackupProvider implements BackupProvider {
  @override
  BackupTarget get target => BackupTarget.googleDrive;

  @override
  Future<bool> get isConfigured async {
    return const String.fromEnvironment('GOOGLE_DRIVE_CLIENT_ID').isNotEmpty;
  }

  @override
  Future<String?> downloadBackup() async {
    return null;
  }

  @override
  Future<void> uploadBackup(String serializedData) async {}
}
