import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/storage_service.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';

class EditProfileScreen extends StatefulWidget {
  final AppUser user;

  const EditProfileScreen({super.key, required this.user});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const int _maxBioLength = 280;

  late TextEditingController _nameController;
  late TextEditingController _usernameController;
  late TextEditingController _bioController;
  late TextEditingController _instagramController;
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  final _storageService = StorageService();
  bool _saving = false;
  bool _photoUploading = false;
  bool _photoPickBusy = false;
  String? _profilePhotoOverride;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _usernameController = TextEditingController(text: widget.user.username);
    _bioController = TextEditingController(text: widget.user.bio ?? '');
    _instagramController = TextEditingController(
      text: widget.user.instagramDisplayLabel ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    _instagramController.dispose();
    super.dispose();
  }

  String? get _profilePhotoToShow {
    final o = _profilePhotoOverride?.trim();
    if (o != null && o.isNotEmpty) return o;
    final u = widget.user.profilePhotoUrl?.trim();
    if (u != null && u.isNotEmpty) return u;
    return null;
  }

  String _normalizeUsername(String raw) {
    var s = raw.trim();
    if (s.startsWith('@')) s = s.substring(1);
    return s.trim();
  }

  String? _validateInstagram(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return null;
    var s = raw;
    if (s.startsWith('@')) s = s.substring(1).trim();
    if (s.isEmpty) return 'Enter a valid Instagram username';
    if (RegExp(r'instagram\.com', caseSensitive: false).hasMatch(raw)) {
      return null;
    }
    if (!RegExp(r'^[a-zA-Z0-9._]{1,30}$').hasMatch(s)) {
      return 'Use letters, numbers, dots, or underscores only';
    }
    return null;
  }

  Future<void> _pickProfilePhoto() async {
    if (_photoPickBusy || _photoUploading) return;
    _photoPickBusy = true;
    setState(() => _photoUploading = true);
    try {
      final url =
          await _storageService.pickAndUploadUserProfile(widget.user.uid);
      if (!mounted) return;
      if (url == null) {
        setState(() => _photoUploading = false);
        return;
      }
      await _authService.updateUserProfile(
        uid: widget.user.uid,
        profilePhotoUrl: url,
      );
      if (!mounted) return;
      FriendService.invalidateUserProfileCache(widget.user.uid);
      setState(() {
        _profilePhotoOverride = url;
        _photoUploading = false;
      });
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile photo updated'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update photo: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      _photoPickBusy = false;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final username = _normalizeUsername(_usernameController.text);
      await _authService.updateUserProfile(
        uid: widget.user.uid,
        name: _nameController.text.trim(),
        username: username,
        bio: _bioController.text,
        instagramUrl: _instagramController.text,
      );
      final fresh = await _authService.getCurrentUser();
      if (!mounted) return;
      FriendService.invalidateUserProfileCache(widget.user.uid);
      if (fresh == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not reload profile. Try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        setState(() => _saving = false);
        return;
      }
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: innGreen,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(16),
          content: const Text('Profile updated successfully'),
        ),
      );
      Navigator.of(context).pop(fresh);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      final msg = e.code == 'CONFLICT'
          ? 'That username is already taken.'
          : e.toUserMessage();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final cardBg = Theme.of(context).cardColor;
    final hintColor = isDark ? Colors.grey.shade500 : Colors.grey.shade600;

    return ProfileScaffold(
      title: 'Edit Profile',
      disableScroll: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 104,
                                height: 104,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      isDark ? Colors.transparent : innGreen,
                                ),
                                child: ClipOval(
                                  child: _profilePhotoToShow != null
                                      ? Image.network(
                                          _profilePhotoToShow!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Image.asset(
                                            'assets/no profile.jpg',
                                            fit: BoxFit.cover,
                                          ),
                                        )
                                      : Image.asset(
                                          'assets/no profile.jpg',
                                          fit: BoxFit.cover,
                                        ),
                                ),
                              ),
                              if (_photoUploading)
                                Positioned.fill(
                                  child: ClipOval(
                                    child: Container(
                                      color: Colors.black26,
                                      alignment: Alignment.center,
                                      child: const SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: _photoUploading ? null : _pickProfilePhoto,
                            child: Text(
                              'Edit profile image',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: _photoUploading
                                    ? hintColor
                                    : innGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          _EditField(
                            label: 'Full name',
                            controller: _nameController,
                            hint: 'Your display name',
                            hintColor: hintColor,
                            textColor: textColor,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Name is required'
                                : null,
                          ),
                          const SizedBox(height: 20),
                          _EditField(
                            label: 'Username',
                            controller: _usernameController,
                            hint: 'username',
                            hintColor: hintColor,
                            textColor: textColor,
                            validator: (v) {
                              if (v == null || _normalizeUsername(v).isEmpty) {
                                return 'Username is required';
                              }
                              if (v.contains(' ')) {
                                return 'No spaces allowed';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          _BioField(
                            controller: _bioController,
                            hintColor: hintColor,
                            textColor: textColor,
                            maxLength: _maxBioLength,
                          ),
                          const SizedBox(height: 20),
                          _EditField(
                            label: 'Instagram (optional)',
                            controller: _instagramController,
                            hint: '@username or instagram.com/username',
                            hintColor: hintColor,
                            textColor: textColor,
                            validator: _validateInstagram,
                          ),
                          const SizedBox(height: 20),
                          _ReadOnlyEmailField(
                            email: widget.user.email,
                            hintColor: hintColor,
                            textColor: textColor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: innGreen,
                disabledBackgroundColor: innGreen.withOpacity(0.45),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BioField extends StatelessWidget {
  final TextEditingController controller;
  final Color hintColor;
  final Color textColor;
  final int maxLength;

  const _BioField({
    required this.controller,
    required this.hintColor,
    required this.textColor,
    required this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bio (optional)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: hintColor,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLength: maxLength,
          maxLines: 4,
          minLines: 3,
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
          decoration: InputDecoration(
            hintText: 'Tell people a little about yourself',
            hintStyle: TextStyle(
              color: hintColor,
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.white.withOpacity(0.05)
                : Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            counterStyle: TextStyle(fontSize: 11, color: hintColor),
          ),
        ),
      ],
    );
  }
}

class _ReadOnlyEmailField extends StatelessWidget {
  final String email;
  final Color hintColor;
  final Color textColor;

  const _ReadOnlyEmailField({
    required this.email,
    required this.hintColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final display = email.isEmpty ? '—' : email;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Email',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: hintColor,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            display,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Email cannot be changed here',
            style: TextStyle(fontSize: 12, color: hintColor),
          ),
        ),
      ],
    );
  }
}

class _EditField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final Color hintColor;
  final Color textColor;
  final String? Function(String?)? validator;

  const _EditField({
    required this.label,
    required this.controller,
    required this.hint,
    required this.hintColor,
    required this.textColor,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: hintColor,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: validator,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: hintColor,
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.white.withOpacity(0.05)
                : Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
          ),
        ),
      ],
    );
  }
}
