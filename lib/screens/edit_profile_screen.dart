import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/demo.dart';
import '../core/error_messages.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../services/avatar_service.dart';
import '../services/contact_service.dart';

/// Edit profile: the display name and photo; the optional private phone
/// number (`user_contacts`, shown only after an accepted booking, 0006);
/// a short bio and the car's model and colour (public, 0007); the car's
/// plate (private, shown to accepted passengers, 0007).
class EditProfileScreen extends StatefulWidget {
  final String currentName;
  const EditProfileScreen({super.key, required this.currentName});

  /// Picks the photo from the gallery, already shrunk to 512 px (tests
  /// replace it).
  @visibleForTesting
  static Future<XFile?> Function() pickPhoto = () => ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 512,
    maxHeight: 512,
    imageQuality: 85,
  );

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  final _contactService = ContactService();
  late TextEditingController _nameCtrl;
  final _phoneCtrl = TextEditingController();
  bool _isLoading = false;

  /// The number saved on the server, once loaded; the field is disabled
  /// until then so a save can't erase a number it didn't see.
  String? _savedPhone;
  bool _phoneLoaded = false;

  // Same rule for the profile details and the plate.
  final _bioCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _colourCtrl = TextEditingController();
  final _plateCtrl = TextEditingController();
  bool _detailsLoaded = false;
  String? _savedPlate;
  bool _plateLoaded = false;
  String? _avatarUrl;
  bool _photoBusy = false;

  /// The shared demo account: no photo, no phone (the server refuses the
  /// upload too, docs/setup/avatars-storage.md point 4).
  late final bool _isDemo = Demo.isDemoEmail(_authService.currentUser?.email);

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.currentName);
    if (!_isDemo) _loadPhone();
    _loadDetails();
    _loadPlate();
  }

  Future<void> _loadPhone() async {
    try {
      final phone = await _contactService.getMyPhone();
      if (!mounted) return;
      setState(() {
        _savedPhone = phone;
        _phoneCtrl.text = phone == null ? '' : formatPhone(phone);
        _phoneLoaded = true;
      });
    } catch (_) {
      // The name can still be saved; the phone field stays disabled.
    }
  }

  Future<void> _loadDetails() async {
    final uid = _authService.currentUser?.id;
    if (uid == null) return;
    try {
      final profile = await _authService.getUserProfile(uid);
      if (!mounted) return;
      setState(() {
        _bioCtrl.text = profile.bio ?? '';
        _modelCtrl.text = profile.vehicleModel ?? '';
        _colourCtrl.text = profile.vehicleColour ?? '';
        _avatarUrl = profile.avatarUrl;
        _detailsLoaded = true;
      });
    } catch (_) {
      // The name can still be saved; these fields stay disabled.
    }
  }

  Future<void> _loadPlate() async {
    try {
      final plate = await _contactService.getMyPlate();
      if (!mounted) return;
      setState(() {
        _savedPlate = plate;
        _plateCtrl.text = plate ?? '';
        _plateLoaded = true;
      });
    } catch (_) {
      // The plate field stays disabled.
    }
  }

  /// Tap on the photo: choose one, or change or remove the current one.
  Future<void> _photoActions() async {
    if (_avatarUrl == null) return _pickPhoto();
    final loc = AppLocalizations.of(context);
    final choice = await showAppBottomSheet<String>(
      context: context,
      title: loc.photoTitle,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppListRow(
            key: const Key('photo_change'),
            icon: Icons.photo_library_outlined,
            title: loc.photoChange,
            onTap: () => Navigator.of(sheetContext).pop('change'),
          ),
          AppListRow(
            key: const Key('photo_remove'),
            icon: Icons.delete_outline,
            title: loc.photoRemove,
            destructive: true,
            onTap: () => Navigator.of(sheetContext).pop('remove'),
          ),
        ],
      ),
    );
    if (choice == 'change') await _pickPhoto();
    if (choice == 'remove') await _removePhoto();
  }

  Future<void> _pickPhoto() async {
    final loc = AppLocalizations.of(context);
    XFile? file;
    try {
      file = await EditProfileScreen.pickPhoto();
    } catch (_) {
      if (mounted) AppSnackbar.error(context, loc.photoPickFailed);
      return;
    }
    if (file == null || !mounted) return;
    final type = AvatarService.typeOf(file.name, reported: file.mimeType);
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (type == null) return AppSnackbar.error(context, loc.photoWrongType);
    if (bytes.length > AvatarService.maxBytes) {
      return AppSnackbar.error(context, loc.photoTooBig);
    }
    setState(() => _photoBusy = true);
    try {
      final url = await AvatarService().upload(bytes, type);
      if (!mounted) return;
      setState(() => _avatarUrl = url);
      AppSnackbar.success(context, loc.photoSaved);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, errorMessage(loc, e));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _removePhoto() async {
    final loc = AppLocalizations.of(context);
    setState(() => _photoBusy = true);
    try {
      await AvatarService().remove();
      if (!mounted) return;
      setState(() => _avatarUrl = null);
      AppSnackbar.success(context, loc.photoRemoved);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, errorMessage(loc, e));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _bioCtrl.dispose();
    _modelCtrl.dispose();
    _colourCtrl.dispose();
    _plateCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final user = _authService.currentUser;
    if (user != null) {
      Object? failure;
      try {
        await _authService.updateUserProfile(user.id, _nameCtrl.text.trim());
        if (_phoneLoaded && !_isDemo) {
          final typed = _phoneCtrl.text.trim();
          final phone = typed.isEmpty ? null : normalizePhone(typed);
          if (phone != _savedPhone) {
            await _contactService.saveMyPhone(phone);
            _savedPhone = phone;
          }
        }
        if (_detailsLoaded) {
          await _authService.updateProfileDetails(
            user.id,
            bio: _bioCtrl.text,
            vehicleModel: _modelCtrl.text,
            vehicleColour: _colourCtrl.text,
          );
        }
        if (_plateLoaded) {
          final plate = _plateCtrl.text.trim();
          if (plate != (_savedPlate ?? '')) {
            await _contactService.saveMyPlate(plate);
            _savedPlate = plate.isEmpty ? null : plate;
          }
        }
      } catch (e) {
        failure = e;
      }
      if (mounted) {
        setState(() => _isLoading = false);
        final loc = AppLocalizations.of(context);
        if (failure == null) {
          AppSnackbar.success(context, loc.profileUpdated);
          Navigator.pop(context, true);
        } else {
          AppSnackbar.error(context, errorMessage(loc, failure));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    const gap = SizedBox(height: AppSpace.s16);
    return Scaffold(
      appBar: AppTopBar(title: loc.personalInfo),
      // Not a lazy ListView: every field must be built for the form to
      // validate it, even when it is scrolled out of sight.
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.screen,
            AppSpace.s16,
            AppSpace.screen,
            AppSpace.s24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PhotoHeader(
                name: _nameCtrl.text.trim(),
                imageUrl: _avatarUrl,
                busy: _photoBusy,
                editable: !_isDemo && _detailsLoaded,
                onTap: _photoActions,
              ),
              if (_isDemo) ...[
                const SizedBox(height: AppSpace.s16),
                AppNotice(
                  key: const Key('edit_profile_demo_note'),
                  message: loc.demoProfileNote,
                  tone: AppNoticeTone.warning,
                ),
              ],

              // Public: name and bio (0007), seen by signed-in users.
              AppSectionLabel(loc.editSectionPublic),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      key: const Key('edit_profile_name'),
                      label: loc.fullNameLabel,
                      hint: loc.fullNameHint,
                      icon: Icons.person_outline_rounded,
                      // The database allows 80 characters (migration 0006).
                      inputFormatters: [LengthLimitingTextInputFormatter(60)],
                      controller: _nameCtrl,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return loc.nameRequired;
                        }
                        if (v.trim().length < 3) return loc.minChars(3);
                        return null;
                      },
                    ),
                    gap,
                    AppTextField(
                      key: const Key('edit_profile_bio'),
                      label: loc.bioLabel,
                      hint: loc.bioHint,
                      controller: _bioCtrl,
                      enabled: _detailsLoaded,
                      maxLines: 3,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      inputFormatters: [LengthLimitingTextInputFormatter(300)],
                    ),
                    const SizedBox(height: AppSpace.s8),
                    Text(
                      loc.editSectionPublicHint,
                      style: AppType.caption.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),

              // The car: model and colour are public, the plate private.
              AppSectionLabel(loc.editSectionCar),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      key: const Key('edit_profile_car_model'),
                      label: loc.carModelLabel,
                      hint: loc.carModelHint,
                      icon: Icons.directions_car_outlined,
                      controller: _modelCtrl,
                      enabled: _detailsLoaded,
                      inputFormatters: [LengthLimitingTextInputFormatter(60)],
                    ),
                    gap,
                    AppTextField(
                      key: const Key('edit_profile_car_colour'),
                      label: loc.carColourLabel,
                      hint: loc.carColourHint,
                      icon: Icons.palette_outlined,
                      controller: _colourCtrl,
                      enabled: _detailsLoaded,
                      inputFormatters: [LengthLimitingTextInputFormatter(30)],
                    ),
                    gap,
                    AppTextField(
                      key: const Key('edit_profile_plate'),
                      label: loc.plateLabel,
                      hint: loc.plateHint,
                      helper: loc.plateHelper,
                      icon: Icons.pin_outlined,
                      controller: _plateCtrl,
                      enabled: _plateLoaded,
                      textInputAction: _isDemo
                          ? TextInputAction.done
                          : TextInputAction.next,
                      inputFormatters: [LengthLimitingTextInputFormatter(20)],
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        return t.isNotEmpty && t.length < 2
                            ? loc.minChars(2)
                            : null;
                      },
                    ),
                  ],
                ),
              ),

              // Private: the phone (0006), shown only after an accepted
              // booking. Not in a demo session.
              if (!_isDemo) ...[
                AppSectionLabel(loc.editSectionPrivate),
                AppCard(
                  child: AppTextField(
                    key: const Key('edit_profile_phone'),
                    label: loc.phoneLabel,
                    hint: loc.phoneHint,
                    helper: loc.phoneHelper,
                    icon: Icons.phone_outlined,
                    controller: _phoneCtrl,
                    enabled: _phoneLoaded,
                    keyboardType: TextInputType.phone,
                    // Digits read left to right in Arabic too.
                    textDirection: TextDirection.ltr,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    inputFormatters: [LengthLimitingTextInputFormatter(20)],
                    validator: (v) {
                      final t = v?.trim() ?? '';
                      if (t.isEmpty) return null;
                      return normalizePhone(t) == null
                          ? loc.phoneInvalid
                          : null;
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      // The one teal action, always reachable above the keyboard.
      bottomNavigationBar: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpace.screen,
              AppSpace.s12,
              AppSpace.screen,
              AppSpace.s12,
            ),
            child: AppButton.primary(
              key: const Key('edit_profile_save'),
              label: loc.saveChanges,
              onPressed: _isLoading ? null : _save,
              loading: _isLoading,
            ),
          ),
        ),
      ),
    );
  }
}

/// The photo at the top of Edit profile: the avatar (96 dp) with a teal
/// camera badge and "Edit photo" under it; one tap target for both. Not
/// tappable in a demo session or before the profile has loaded.
class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({
    required this.name,
    required this.imageUrl,
    required this.busy,
    required this.editable,
    required this.onTap,
  });

  final String name;
  final String? imageUrl;
  final bool busy;
  final bool editable;
  final VoidCallback onTap;

  static const double _size = 96;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Center(
      child: Semantics(
        button: editable,
        label: loc.photoTitle,
        child: InkWell(
          key: const Key('edit_profile_photo'),
          onTap: editable && !busy ? onTap : null,
          borderRadius: AppRadius.mdAll,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.s8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: _size,
                  child: Stack(
                    children: [
                      AppAvatar(
                        name: name.isEmpty ? '?' : name,
                        size: _size,
                        imageUrl: imageUrl,
                      ),
                      if (busy)
                        const Positioned.fill(
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (editable)
                        PositionedDirectional(
                          bottom: 0,
                          end: 0,
                          child: Container(
                            width: AppSpace.s32,
                            height: AppSpace.s32,
                            decoration: BoxDecoration(
                              color: c.action,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.surface, width: 2),
                            ),
                            child: Icon(
                              Icons.photo_camera_outlined,
                              size: 16,
                              color: c.onAction,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (editable) ...[
                  const SizedBox(height: AppSpace.s8),
                  ExcludeSemantics(
                    child: Text(
                      loc.photoEditLabel,
                      style: AppType.label.copyWith(color: c.action),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
