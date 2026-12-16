import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'dart:io';

import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/profile_notifier.dart';
import '../services/app_i18n.dart';
import '../services/app_locale_service.dart';

class ProfileSettingsPage extends StatefulWidget {
  final User user;
  final Function(User) onUserUpdated;

  const ProfileSettingsPage({
    super.key,
    required this.user,
    required this.onUserUpdated,
  });

  @override
  State<ProfileSettingsPage> createState() => _ProfileSettingsPageState();
}

class _ProfileSettingsPageState extends State<ProfileSettingsPage> {
  static const _minPasswordLength = 6;
  final ApiService _apiService = ApiService();
  final ProfileNotifier _profileNotifier = ProfileNotifier();
  final _nameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isUpdatingAvatar = false;
  bool _isUpdatingName = false;
  bool _isChangingPassword = false;
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _nameController.text = widget.user.name;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _updateAvatar() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 80,
    );

    if (image != null) {
      setState(() {
        _isUpdatingAvatar = true;
      });

      try {
        final bytes = await File(image.path).readAsBytes();
        final base64Image = base64Encode(bytes);
        final avatarData = 'data:image/jpeg;base64,$base64Image';

        final result =
            await _apiService.updateAvatar(_currentUser!.id, avatarData);

        if (result['success']) {
          final updatedUser = User.fromJson(result['data']);
          await _updateLocalUserData(updatedUser);

          setState(() {
            _currentUser = updatedUser;
          });

          widget.onUserUpdated(updatedUser);
          _profileNotifier.updateUser(updatedUser);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.tr('ps_avatar_updated'))),
            );
          }
        } else {
          _showError(result['message']);
        }
      } catch (e) {
        _showError(context.tr('ps_err_load', params: {'error': '$e'}));
      } finally {
        setState(() {
          _isUpdatingAvatar = false;
        });
      }
    }
  }

  Future<void> _updateName() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      _showError(context.tr('ps_name_empty'));
      return;
    }

    if (newName == _currentUser!.name) {
      _showError(context.tr('ps_name_same'));
      return;
    }

    setState(() {
      _isUpdatingName = true;
    });

    try {
      final result =
          await _apiService.updateUserName(_currentUser!.id, newName);

      if (result['success']) {
        final updatedUser = User.fromJson(result['data']);
        await _updateLocalUserData(updatedUser);

        setState(() {
          _currentUser = updatedUser;
        });

        widget.onUserUpdated(updatedUser);
        _profileNotifier.updateUser(updatedUser);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('ps_name_updated'))),
          );
        }
      } else {
        _showError(result['message']);
      }
    } catch (e) {
      _showError(context.tr('ps_err_update', params: {'error': '$e'}));
    } finally {
      setState(() {
        _isUpdatingName = false;
      });
    }
  }

  Future<void> _changePassword() async {
    final currentPassword = _currentPasswordController.text;
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (currentPassword.isEmpty ||
        newPassword.isEmpty ||
        confirmPassword.isEmpty) {
      _showError(context.tr('ps_fill_all'));
      return;
    }

    if (newPassword != confirmPassword) {
      _showError(context.tr('ps_new_pass_mismatch'));
      return;
    }

    if (newPassword.length < _minPasswordLength) {
      _showError(context
          .tr('ps_new_pass_len', params: {'count': '$_minPasswordLength'}));
      return;
    }

    if (currentPassword.length < _minPasswordLength) {
      _showError(context
          .tr('ps_cur_pass_len', params: {'count': '$_minPasswordLength'}));
      return;
    }

    setState(() {
      _isChangingPassword = true;
    });

    try {
      final result = await _apiService.changePassword(
        _currentUser!.id,
        currentPassword,
        newPassword,
      );

      if (result['success']) {
        _currentPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('ps_pass_changed'))),
          );
        }
      } else {
        _showError(result['message']);
      }
    } catch (e) {
      _showError(context.tr('ps_pass_err', params: {'error': '$e'}));
    } finally {
      setState(() {
        _isChangingPassword = false;
      });
    }
  }

  Future<void> _updateLocalUserData(User user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('userData', jsonEncode(user.toJson()));
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : const Color(0xFF1f2937);
    final cardColor = isDarkMode ? const Color(0xFF1f2937) : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('ps_title')),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildAvatarSection(cardColor, textColor),
            const SizedBox(height: 32),
            _buildNameSection(cardColor, textColor),
            const SizedBox(height: 32),
            _buildLanguageSection(cardColor, textColor),
            const SizedBox(height: 32),
            _buildPasswordSection(cardColor, textColor),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarSection(Color cardColor, Color textColor) {
    final avatarText = _currentUser!.name.isNotEmpty
        ? _currentUser!.name[0].toUpperCase()
        : '';
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDarkMode ? 0.0 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(context.tr('ps_avatar'),
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w600, color: textColor)),
          const SizedBox(height: 16),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _currentUser?.avatarUrl != null &&
                      _currentUser!.avatarUrl!.isNotEmpty
                  ? CircleAvatar(
                      radius: 48,
                      backgroundImage: MemoryImage(
                        base64Decode(_currentUser!.avatarUrl!.split(',')[1]),
                      ),
                    )
                  : CircleAvatar(
                      radius: 48,
                      backgroundColor: Colors.indigo.shade100,
                      child: Text(avatarText,
                          style: TextStyle(
                              fontSize: 48, color: Colors.indigo.shade800)),
                    ),
              Positioned(
                bottom: 0,
                right: -4,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.indigo,
                  child: _isUpdatingAvatar
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : IconButton(
                          icon: const Icon(LucideIcons.edit3,
                              size: 16, color: Colors.white),
                          onPressed: _updateAvatar,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _isUpdatingAvatar ? null : _updateAvatar,
            icon: const Icon(LucideIcons.upload),
            label: Text(context.tr('ps_change_avatar')),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNameSection(Color cardColor, Color textColor) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDarkMode ? 0.0 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('ps_name'),
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w600, color: textColor)),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              hintText: context.tr('ps_name_hint'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isUpdatingName ? null : _updateName,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              child: _isUpdatingName
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(context.tr('ps_save_name')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageSection(Color cardColor, Color textColor) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final localeService = context.watch<AppLocaleService>();
    final currentCode = localeService.languageCode;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDarkMode ? 0.0 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('ps_lang_title'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('ps_lang_sub'),
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == currentCode) return;
                await localeService.setLanguage(value);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(localeService.tr('ps_lang_saved'))),
                );
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'ru',
                  child: Row(
                    children: [
                      Expanded(child: Text(context.tr('lang_ru'))),
                      if (currentCode == 'ru')
                        const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'en',
                  child: Row(
                    children: [
                      Expanded(child: Text(context.tr('lang_en'))),
                      if (currentCode == 'en')
                        const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'kz',
                  child: Row(
                    children: [
                      Expanded(child: Text(context.tr('lang_kz'))),
                      if (currentCode == 'kz')
                        const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
              ],
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? const Color(0xFF111827)
                      : const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).dividerColor.withOpacity(0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.language, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _languageLabel(currentCode),
                        style: TextStyle(
                          fontSize: 15,
                          color: textColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withOpacity(0.7),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _languageLabel(String code) {
    switch (code) {
      case 'en':
        return context.tr('lang_en');
      case 'kz':
        return context.tr('lang_kz');
      default:
        return context.tr('lang_ru');
    }
  }

  Widget _buildPasswordSection(Color cardColor, Color textColor) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDarkMode ? 0.0 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('ps_change_pass'),
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w600, color: textColor)),
          const SizedBox(height: 16),
          TextField(
            controller: _currentPasswordController,
            obscureText: true,
            decoration: InputDecoration(
              hintText: context.tr('ps_cur_pass_hint'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _newPasswordController,
            obscureText: true,
            decoration: InputDecoration(
              hintText: context.tr('ps_new_pass_hint'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmPasswordController,
            obscureText: true,
            decoration: InputDecoration(
              hintText: context.tr('ps_confirm_new_pass_hint'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isChangingPassword ? null : _changePassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: _isChangingPassword
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(context.tr('ps_change_pass_btn')),
            ),
          ),
        ],
      ),
    );
  }
}
