import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../core/supabase_storage_service.dart';
import '../providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;

  /// URL de la foto que el usuario ya tiene guardada en Firebase.
  String? _currentPhotoUrl;

  /// Imagen nueva elegida del dispositivo (todavía no subida).
  XFile? _selectedImage;
  Uint8List? _imageBytes;

  /// true si el usuario quiere quitar su foto actual.
  bool _removePhoto = false;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).currentUser;
    _nameController = TextEditingController(text: user?.name ?? '');
    final url = user?.profilePictureUrl;
    _currentPhotoUrl = (url != null && url.isNotEmpty) ? url : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );

    if (pickedFile != null) {
      final bytes = await pickedFile.readAsBytes();
      setState(() {
        _selectedImage = pickedFile;
        _imageBytes = bytes;
        _removePhoto = false;
      });
    }
  }

  void _clearPhoto() {
    setState(() {
      _selectedImage = null;
      _imageBytes = null;
      _removePhoto = true;
    });
  }

  bool get _hasPhoto =>
      _imageBytes != null || (_currentPhotoUrl != null && !_removePhoto);

  ImageProvider? get _avatarImage {
    if (_imageBytes != null) return MemoryImage(_imageBytes!);
    if (_currentPhotoUrl != null && !_removePhoto) {
      return NetworkImage(_currentPhotoUrl!);
    }
    return null;
  }

  void _showError(ScaffoldMessengerState messenger, String fallback) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(ref.read(authProvider).errorMessage ?? fallback),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSaving = true);

    // 1. Si eligió una imagen nueva, se sube primero a Supabase Storage.
    String? photoUrl = _removePhoto ? null : _currentPhotoUrl;
    if (_selectedImage != null && _imageBytes != null) {
      try {
        photoUrl = await SupabaseStorageService.uploadImage(
          bytes: _imageBytes!,
          fileName: _selectedImage!.name,
          mimeType: _selectedImage!.mimeType,
        );
      } catch (e) {
        if (mounted) setState(() => _isSaving = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text('Error al subir la imagen: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    // 2. Solo si la imagen se subió bien, se guarda la URL en Firebase.
    final success = await ref.read(authProvider.notifier).updateProfile(
          name: _nameController.text.trim(),
          profilePictureUrl: photoUrl,
        );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Perfil actualizado'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    } else {
      _showError(messenger, 'No se pudo actualizar el perfil');
    }
  }

  void _showResetPasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final messenger = ScaffoldMessenger.of(context);
    var isSubmitting = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Cambiar Contraseña'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: currentPasswordController,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña actual',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Ingresa tu contraseña actual';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: newPasswordController,
                  decoration: const InputDecoration(
                    labelText: 'Nueva contraseña',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.trim().length < 6) {
                      return 'Mínimo 6 caracteres';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
              ),
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      final navigator = Navigator.of(dialogContext);
                      setDialogState(() => isSubmitting = true);

                      final success = await ref
                          .read(authProvider.notifier)
                          .updatePassword(
                            currentPassword: currentPasswordController.text,
                            newPassword: newPasswordController.text.trim(),
                          );

                      if (success) {
                        navigator.pop();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Contraseña actualizada'),
                            backgroundColor: Colors.blue,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      } else {
                        if (dialogContext.mounted) {
                          setDialogState(() => isSubmitting = false);
                        }
                        _showError(
                            messenger, 'No se pudo cambiar la contraseña');
                      }
                    },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Editar Perfil'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Avatar (toca para elegir una foto del dispositivo)
              Center(
                child: InkWell(
                  onTap: _isSaving ? null : _pickImage,
                  customBorder: const CircleBorder(),
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.deepPurple.shade100,
                        backgroundImage: _avatarImage,
                        child: _hasPhoto
                            ? null
                            : const Icon(Icons.person,
                                size: 50, color: Colors.deepPurple),
                      ),
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: Colors.deepPurple,
                          child: Icon(Icons.camera_alt,
                              size: 16, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: _isSaving ? null : _pickImage,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      _hasPhoto ? 'Cambiar foto' : 'Seleccionar foto',
                    ),
                  ),
                  if (_hasPhoto)
                    TextButton.icon(
                      onPressed: _isSaving ? null : _clearPhoto,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Quitar'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                    ),
                ],
              ),
              if (_selectedImage != null)
                Text(
                  'Nueva foto: ${_selectedImage!.name} '
                  '(${(_imageBytes!.lengthInBytes / 1024).toStringAsFixed(0)} KB)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'El nombre es obligatorio';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveProfile,
                icon: _isSaving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(
                  _isSaving && _selectedImage != null
                      ? 'Subiendo foto y guardando...'
                      : 'Guardar Cambios',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _showResetPasswordDialog,
                icon: const Icon(Icons.lock_reset),
                label: const Text('Cambiar Contraseña'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  foregroundColor: Colors.deepPurple,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
