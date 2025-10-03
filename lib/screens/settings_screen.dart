// lib/screens/settings_screen.dart

import 'package:flutter/material.dart';
import 'package:attendant/services/database_helper.dart';

class SettingsScreen extends StatelessWidget {
  static const routeName = '/settings';

  const SettingsScreen({super.key});

  // Helper function to show a confirmation dialog
  Future<bool?> _showConfirmationDialog(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Database Reset'),
        content: const Text(
          'WARNING: This will permanently delete ALL sections, students, and attendance records. Are you sure you want to continue?',
        ),
        actions: <Widget>[
          TextButton(
            child: const Text('Cancel'),
            onPressed: () {
              Navigator.of(ctx).pop(false);
            },
          ),
          TextButton(
            child: const Text('Reset', style: TextStyle(color: Colors.red)),
            onPressed: () {
              Navigator.of(ctx).pop(true);
            },
          ),
        ],
      ),
    );
  }

  // Database reset logic
  Future<void> _resetDatabase(BuildContext context) async {
    final confirmed = await _showConfirmationDialog(context);
    if (confirmed == true) {
      try {
        await DatabaseHelper.instance.resetDatabase();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Database reset successfully! Please restart the app.',
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error resetting database: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'Developer/Testing Utilities',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          // 🎯 Feature: Reset Database
          ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: const Text('Reset Database'),
            subtitle: const Text('Deletes all application data.'),
            onTap: () => _resetDatabase(context),
          ),
          const Divider(),
          // (Future feature: Minimum Attendance Percentage setting would go here)
        ],
      ),
    );
  }
}
