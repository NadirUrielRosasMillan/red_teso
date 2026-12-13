import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Selecciona y guarda la foto del perfil en Storage y en el perfil de usuario.
class ProfilePhotoService {
  ProfilePhotoService._();

  static const int maxBytes = 5 * 1024 * 1024;

  static Future<UploadedProfilePhoto?> pickAndUpload({
    ValueChanged<Uint8List>? onImageSelected,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw 'Inicia sesión para cambiar tu foto.';

    final file = await FilePicker.pickFile(
      type: FileType.image,
    );
    if (file == null) return null;
    final length = await file.length();
    if (length != null && length > maxBytes) {
      throw 'La foto debe pesar menos de 5 MB.';
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) throw 'No se pudo leer la imagen seleccionada.';
    if (bytes.length > maxBytes) {
      throw 'La foto debe pesar menos de 5 MB.';
    }
    onImageSelected?.call(bytes);

    final extension = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : 'jpg';
    const contentTypes = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'heic': 'image/heic',
    };
    final contentType = contentTypes[extension];
    if (contentType == null) {
      throw 'Elige una imagen JPG, PNG, WEBP o HEIC.';
    }

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final ref = FirebaseStorage.instance
        .ref()
        .child('profile_photos/${user.uid}/$stamp.$extension');
    await ref.putData(
      bytes,
      SettableMetadata(
        contentType: contentType,
        cacheControl: 'public, max-age=3600',
      ),
    );
    final photoUrl = await ref.getDownloadURL();

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
      {
        'photoUrl': photoUrl,
        'photoUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    try {
      await user.updatePhotoURL(photoUrl);
    } catch (error) {
      // El registro de perfil en Firestore es la fuente compartida entre roles.
      // No ocultamos una foto guardada si Auth no acepta actualizar su metadata.
      debugPrint('No se pudo actualizar la foto de Firebase Auth: $error');
    }

    return UploadedProfilePhoto(url: photoUrl, bytes: bytes);
  }
}

class UploadedProfilePhoto {
  const UploadedProfilePhoto({required this.url, required this.bytes});

  final String url;
  final Uint8List bytes;
}
