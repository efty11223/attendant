import 'dart:typed_data';

import 'package:attendant/services/backup_crypto.dart';
import 'package:attendant/services/database_backup_service.dart';
import 'package:attendant/services/database_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:attendant/theme/app_themes.dart';

class SettingsScreen extends StatefulWidget {
  static const routeName = '/settings';

  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _backupService = DatabaseBackupService();
  bool _isWorking = false;

  Future<String?> _showPasswordDialog({required bool confirmPassword}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _BackupPasswordDialog(confirmPassword: confirmPassword),
    );
  }

  Future<bool?> _showResetConfirmation() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Database Reset'),
        content: const Text(
          'WARNING: This will permanently delete ALL sections, students, and attendance records. Are you sure you want to continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showRestoreConfirmation(String backupName) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Replace current data?'),
        content: Text(
          'Restoring "$backupName" replaces the current sections, students, enrollments, and attendance. Before continuing, you must save an encrypted safety backup using the password you just entered.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<String?> _saveBackupFile({
    required Uint8List bytes,
    required String fileName,
    required String dialogTitle,
  }) {
    return FilePicker.platform.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: const ['attbackup'],
      bytes: bytes,
    );
  }

  Future<void> _createBackup() async {
    final password = await _showPasswordDialog(confirmPassword: true);
    if (password == null || !mounted) return;

    setState(() => _isWorking = true);
    try {
      final encryptedBackup = await _backupService.createEncryptedBackup(
        password,
      );
      if (!mounted) return;

      final savedPath = await _saveBackupFile(
        bytes: encryptedBackup,
        fileName:
            'attendant_backup_${DateTime.now().millisecondsSinceEpoch}.attbackup',
        dialogTitle: 'Save encrypted attendance backup',
      );
      if (savedPath == null) {
        _showMessage('Backup cancelled; no file was saved.');
        return;
      }

      _showMessage('Encrypted backup saved successfully.');
    } catch (error) {
      _showMessage('Backup failed: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _restoreBackup() async {
    setState(() => _isWorking = true);
    try {
      final selection = await FilePicker.platform.pickFiles(
        dialogTitle: 'Select an encrypted attendance backup',
        type: FileType.custom,
        allowedExtensions: const ['attbackup'],
        withData: true,
        allowMultiple: false,
      );
      if (selection == null) return;

      final file = selection.files.single;
      final encryptedBackup = file.bytes;
      if (encryptedBackup == null || encryptedBackup.isEmpty) {
        throw const FormatException('Could not read the selected backup file.');
      }

      if (!mounted) return;
      final password = await _showPasswordDialog(confirmPassword: false);
      if (password == null || !mounted) return;

      final databaseBytes = await _backupService.decryptAndValidateBackup(
        encryptedBackup,
        password,
      );
      if (!mounted) return;

      final confirmed = await _showRestoreConfirmation(file.name);
      if (confirmed != true || !mounted) return;

      final safetyBackup = await _backupService.createEncryptedBackup(password);
      if (!mounted) return;

      final safetyPath = await _saveBackupFile(
        bytes: safetyBackup,
        fileName:
            'attendant_before_restore_${DateTime.now().millisecondsSinceEpoch}.attbackup',
        dialogTitle: 'Save encrypted safety backup',
      );
      if (safetyPath == null) {
        _showMessage('Restore cancelled; current data was not changed.');
        return;
      }

      await _backupService.restoreDatabase(databaseBytes);
      _showMessage(
        'Restore complete. Restart the app to reload the restored data. Your previous data is in the encrypted safety backup.',
      );
    } catch (error) {
      _showMessage('Restore failed: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _resetDatabase() async {
    final confirmed = await _showResetConfirmation();
    if (confirmed != true || !mounted) return;

    setState(() => _isWorking = true);
    try {
      await DatabaseHelper.instance.resetDatabase();
      _showMessage('Database reset successfully. Please restart the app.');
    } catch (error) {
      _showMessage('Error resetting database: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          if (_isWorking) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Data protection',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ListTile(
            enabled: !_isWorking,
            leading: const Icon(Icons.backup),
            title: const Text('Create encrypted backup'),
            subtitle: const Text(
              'Save sections, students, enrollments, and attendance to a password-protected file.',
            ),
            onTap: _isWorking ? null : _createBackup,
          ),
          ListTile(
            enabled: !_isWorking,
            leading: const Icon(Icons.restore),
            title: const Text('Restore backup'),
            subtitle: const Text(
              'Replace current data from a backup after saving a safety copy.',
            ),
            onTap: _isWorking ? null : _restoreBackup,
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Developer/Testing Utilities',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ListTile(
            enabled: !_isWorking,
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: const Text('Reset Database'),
            subtitle: const Text('Deletes all application data.'),
            onTap: _isWorking ? null : _resetDatabase,
          ),
        ],
      ),
    );
    return AppThemes.teacher(context, scaffold);
  }
}

class _BackupPasswordDialog extends StatefulWidget {
  final bool confirmPassword;

  const _BackupPasswordDialog({required this.confirmPassword});

  @override
  State<_BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<_BackupPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    Navigator.of(context).pop(_passwordController.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.confirmPassword ? 'Set backup password' : 'Backup password',
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Use at least 8 characters. Keep this password safe; it cannot be recovered.',
            ),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              autofocus: true,
              textInputAction: widget.confirmPassword
                  ? TextInputAction.next
                  : TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Password'),
              validator: (value) {
                if (value == null ||
                    value.length < BackupCrypto.minimumPasswordLength) {
                  return 'Use at least ${BackupCrypto.minimumPasswordLength} characters.';
                }
                return null;
              },
              onFieldSubmitted: widget.confirmPassword
                  ? null
                  : (_) => _submit(),
            ),
            if (widget.confirmPassword)
              TextFormField(
                controller: _confirmationController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                ),
                validator: (value) => value != _passwordController.text
                    ? 'Passwords do not match.'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Continue')),
      ],
    );
  }
}
