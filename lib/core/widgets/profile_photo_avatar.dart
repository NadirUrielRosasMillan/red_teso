import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:red_teso/core/services/profile_photo_service.dart';
import 'package:red_teso/core/theme/app_theme.dart';

/// Avatar editable y común para alumnos, profesores, empresas y administración.
class ProfilePhotoAvatar extends StatefulWidget {
  const ProfilePhotoAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.size = 88,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.editable = true,
    this.onPhotoChanged,
  });

  final String name;
  final String? photoUrl;
  final double size;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final bool editable;
  final ValueChanged<String>? onPhotoChanged;

  @override
  State<ProfilePhotoAvatar> createState() => _ProfilePhotoAvatarState();
}

class _ProfilePhotoAvatarState extends State<ProfilePhotoAvatar> {
  String? _photoUrl;
  Uint8List? _photoBytes;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _photoUrl = widget.photoUrl ?? FirebaseAuth.instance.currentUser?.photoURL;
  }

  @override
  void didUpdateWidget(covariant ProfilePhotoAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl &&
        widget.photoUrl != null &&
        widget.photoUrl != _photoUrl) {
      _photoUrl = widget.photoUrl;
      _photoBytes = null;
    }
  }

  Future<void> _changePhoto() async {
    if (_uploading) return;
    setState(() => _uploading = true);
    try {
      final uploaded = await ProfilePhotoService.pickAndUpload(
        onImageSelected: (bytes) {
          if (mounted) setState(() => _photoBytes = bytes);
        },
      );
      if (uploaded == null || !mounted) return;
      setState(() {
        _photoUrl = uploaded.url;
        _photoBytes = uploaded.bytes;
      });
      widget.onPhotoChanged?.call(uploaded.url);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto de perfil actualizada.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is String
          ? error
          : 'No se pudo actualizar la foto. Revisa los permisos de Firebase Storage.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppTheme.guinda),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.size / 2;
    final initial = widget.name.trim().isEmpty
        ? '?'
        : String.fromCharCode(widget.name.trim().runes.first).toUpperCase();
    final photo = (_photoUrl ?? '').trim();
    final background = widget.backgroundColor ?? AppTheme.guinda;
    final foreground = widget.foregroundColor ?? Colors.white;
    final border = widget.borderColor ?? AppTheme.dorado;

    return Semantics(
      button: widget.editable,
      label: widget.editable ? 'Cambiar foto de perfil' : 'Foto de perfil',
      child: GestureDetector(
        onTap: widget.editable ? _changePhoto : null,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: widget.size,
                height: widget.size,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: border, width: 2),
                ),
                child: CircleAvatar(
                  radius: radius,
                  backgroundColor: background,
                  child: ClipOval(
                    child: _photoBytes != null
                        ? Image.memory(
                            _photoBytes!,
                            width: widget.size,
                            height: widget.size,
                            fit: BoxFit.cover,
                          )
                        : photo.isEmpty
                            ? _fallback(initial, foreground)
                            : Image.network(
                                photo,
                                width: widget.size,
                                height: widget.size,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _fallback(initial, foreground),
                              ),
                  ),
                ),
              ),
              if (_uploading)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.editable && !_uploading)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.guinda,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallback(String initial, Color foreground) => Center(
        child: Text(
          initial,
          style: TextStyle(
            color: foreground,
            fontSize: widget.size * 0.42,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
}

class EditProfilePhotoDialog extends StatelessWidget {
  const EditProfilePhotoDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final name = (user?.displayName?.trim().isNotEmpty ?? false)
        ? user!.displayName!.trim()
        : (user?.email?.split('@').first ?? 'Usuario');

    return AlertDialog(
      title: const Text('Foto de perfil'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ProfilePhotoAvatar(
            name: name,
            photoUrl: user?.photoURL,
            size: 112,
          ),
          const SizedBox(height: 12),
          const Text('Toca la cámara para elegir una imagen (máximo 5 MB).'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}
