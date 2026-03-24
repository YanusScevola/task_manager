enum BackupTarget {
  googleDrive('Google Drive'),
  iCloud('iCloud');

  const BackupTarget(this.label);

  final String label;
}

abstract class BackupProvider {
  BackupTarget get target;
  Future<bool> get isConfigured;
  Future<void> uploadBackup(String serializedData);
  Future<String?> downloadBackup();
}
