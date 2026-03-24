import 'package:task_manager_app/features/backup/domain/backup_provider.dart';

class ICloudBackupProvider implements BackupProvider {
  @override
  BackupTarget get target => BackupTarget.iCloud;

  @override
  Future<bool> get isConfigured async {
    return false;
  }

  @override
  Future<String?> downloadBackup() async {
    return null;
  }

  @override
  Future<void> uploadBackup(String serializedData) async {
    // TODO(vNext): Wire iCloud backup/export via a native bridge where available.
  }
}
