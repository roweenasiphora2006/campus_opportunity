import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme/theme_provider.dart';
import '../../authentication/services/auth_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'System default';
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
    }
  }

  IconData _themeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return Icons.settings_suggest_outlined;
      case ThemeMode.light:
        return Icons.light_mode_outlined;
      case ThemeMode.dark:
        return Icons.dark_mode_outlined;
    }
  }

  void _showMessage(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // CHANGE EMAIL

  Future<void> _showChangeEmailDialog(BuildContext context) async {
    final authService = AuthService();
    final messenger = ScaffoldMessenger.of(context);

    final emailController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    var isLoading = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change email address'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Current email: '
                      '${authService.currentUser?.email ?? 'Unavailable'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'New email address',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';

                        if (email.isEmpty) {
                          return 'Enter your new email.';
                        }

                        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(email)) {
                          return 'Enter a valid email address.';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'A confirmation email will be sent. Your login email '
                      'will change only after the required verification '
                      'steps are completed.',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isLoading
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          setDialogState(() => isLoading = true);

                          try {
                            await authService.requestEmailChange(
                              emailController.text,
                            );

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } on AuthException catch (e) {
                            if (!dialogContext.mounted) return;

                            setDialogState(() => isLoading = false);
                            _showMessage(messenger, e.message);
                          } catch (e) {
                            if (!dialogContext.mounted) return;

                            setDialogState(() => isLoading = false);
                            _showMessage(
                              messenger,
                              e.toString().replaceFirst('Exception: ', ''),
                            );
                          }
                        },
                  child: isLoading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Send confirmation'),
                ),
              ],
            );
          },
        );
      },
    );

    emailController.dispose();

    if (result == true) {
      _showMessage(
        messenger,
        'Confirmation email sent. Complete the verification before '
        'using the new email to log in.',
      );
    }
  }

  // CHANGE PASSWORD

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final authService = AuthService();
    final messenger = ScaffoldMessenger.of(context);

    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    final formKey = GlobalKey<FormState>();

    var isLoading = false;
    var obscureCurrent = true;
    var obscureNew = true;
    var obscureConfirm = true;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change password'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // CURRENT PASSWORD

                      TextFormField(
                        controller: currentController,
                        obscureText: obscureCurrent,
                        decoration: InputDecoration(
                          labelText: 'Current password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setDialogState(() {
                                obscureCurrent = !obscureCurrent;
                              });
                            },
                            icon: Icon(
                              obscureCurrent
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Enter your current password.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 14),

                      // NEW PASSWORD
                      TextFormField(
                        controller: newController,
                        obscureText: obscureNew,
                        decoration: InputDecoration(
                          labelText: 'New password',
                          helperText: 'At least 8 characters',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setDialogState(() {
                                obscureNew = !obscureNew;
                              });
                            },
                            icon: Icon(
                              obscureNew
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Enter a new password.';
                          }

                          if (value.length < 8) {
                            return 'Use at least 8 characters.';
                          }

                          if (value == currentController.text) {
                            return 'Choose a different password.';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 14),

                      // CONFIRM NEW PASSWORD
                      TextFormField(
                        controller: confirmController,
                        obscureText: obscureConfirm,
                        decoration: InputDecoration(
                          labelText: 'Confirm new password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setDialogState(() {
                                obscureConfirm = !obscureConfirm;
                              });
                            },
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value != newController.text) {
                            return 'The passwords do not match.';
                          }

                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isLoading
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isLoading
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          setDialogState(() => isLoading = true);

                          try {
                            await authService.changePassword(
                              currentPassword: currentController.text,
                              newPassword: newController.text,
                            );

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } on AuthException catch (e) {
                            if (!dialogContext.mounted) return;

                            setDialogState(() => isLoading = false);
                            _showMessage(messenger, e.message);
                          } catch (e) {
                            if (!dialogContext.mounted) return;

                            setDialogState(() => isLoading = false);
                            _showMessage(
                              messenger,
                              e.toString().replaceFirst('Exception: ', ''),
                            );
                          }
                        },
                  child: isLoading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Update password'),
                ),
              ],
            );
          },
        );
      },
    );

    currentController.dispose();
    newController.dispose();
    confirmController.dispose();

    if (result == true) {
      _showMessage(messenger, 'Your password has been changed successfully.');
    }
  }

  // SETTINGS SCREEN UI

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // APPEARANCE

          Text(
            'Appearance',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Card(
            elevation: 0,
            child: RadioGroup<ThemeMode>(
              groupValue: themeProvider.themeMode,
              onChanged: (value) {
                if (value != null) {
                  themeProvider.setTheme(value);
                }
              },
              child: Column(
                children: ThemeMode.values.map((mode) {
                  return RadioListTile<ThemeMode>(
                    value: mode,
                    secondary: Icon(_themeIcon(mode)),
                    title: Text(_themeLabel(mode)),
                    subtitle: mode == ThemeMode.system
                        ? const Text('Follow your device appearance setting')
                        : null,
                  );
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ACCOUNT SECURITY
          Text(
            'Account security',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Card(
            elevation: 0,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.alternate_email_outlined),
                  title: const Text('Change email address'),
                  subtitle: const Text('Update the email used to log in'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showChangeEmailDialog(context),
                ),

                const Divider(height: 1, indent: 16, endIndent: 16),

                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Change password'),
                  subtitle: const Text('Update your account password'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showChangePasswordDialog(context),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ABOUT
          Text(
            'About',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          const Card(
            elevation: 0,
            child: ListTile(
              leading: Icon(Icons.school_outlined),
              title: Text('Campus Opportunities'),
              subtitle: Text('Find hackathons and internship opportunities.'),
            ),
          ),
        ],
      ),
    );
  }
}
