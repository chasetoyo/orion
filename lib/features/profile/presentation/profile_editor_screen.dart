import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_profile.dart';
import '../../../services/media/photo_picker.dart';
import '../../../widgets/rl_app_bar.dart';
import '../../../widgets/rl_avatar.dart';
import '../../../widgets/rl_button.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../../../widgets/rl_scaffold.dart';
import '../../../widgets/rl_sheet.dart';
import '../../../widgets/rl_text_field.dart';
import '../application/profile_editor_controller.dart';
import '../application/profile_providers.dart';

/// Create or edit — the same screen either way.
///
/// Which it is depends on whether a profile already exists, and the only
/// visible difference is the title.
class ProfileEditorScreen extends ConsumerStatefulWidget {
  const ProfileEditorScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'profile_editor'),
    builder: (_) => const ProfileEditorScreen(),
  );

  @override
  ConsumerState<ProfileEditorScreen> createState() =>
      _ProfileEditorScreenState();
}

class _ProfileEditorScreenState extends ConsumerState<ProfileEditorScreen> {
  late final ApiProfile? _existing = ref.read(profileProvider).valueOrNull;

  late final TextEditingController _username = TextEditingController(
    text: _existing?.username,
  );
  late final TextEditingController _firstName = TextEditingController(
    text: _existing?.firstName,
  );
  late final TextEditingController _lastName = TextEditingController(
    text: _existing?.lastName,
  );

  String? _usernameError;
  String? _firstNameError;
  String? _lastNameError;

  @override
  void dispose() {
    _username.dispose();
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  ProfileEditorController get _controller =>
      ref.read(profileEditorControllerProvider.notifier);

  void _clearErrors() {
    _controller.clearFailure();
    if (_usernameError == null &&
        _firstNameError == null &&
        _lastNameError == null) {
      return;
    }
    setState(() {
      _usernameError = null;
      _firstNameError = null;
      _lastNameError = null;
    });
  }

  Future<void> _save() async {
    final AppStrings strings = context.strings;
    final String username = _username.text.trim();

    setState(() {
      _usernameError = switch (username.length) {
        0 => strings.validationUsernameRequired,
        < 3 => strings.validationUsernameTooShort,
        > 30 => strings.validationUsernameTooLong,
        _ => null,
      };
      _firstNameError = _firstName.text.trim().isEmpty
          ? strings.validationFirstNameRequired
          : null;
      _lastNameError = _lastName.text.trim().isEmpty
          ? strings.validationLastNameRequired
          : null;
    });
    if (_usernameError != null ||
        _firstNameError != null ||
        _lastNameError != null) {
      return;
    }

    FocusScope.of(context).unfocus();
    await _controller.save(
      username: username,
      firstName: _firstName.text,
      lastName: _lastName.text,
    );
  }

  Future<void> _pickPhoto({required bool hasPhoto}) async {
    final AppStrings strings = context.strings;

    final PhotoSource? source = await showRlSheet<PhotoSource>(
      context: context,
      builder: (BuildContext sheetContext) => RlSheet(
        title: strings.profilePhotoSheetTitle,
        children: <Widget>[
          RlListRow(
            label: strings.profilePhotoTakePhoto,
            icon: Icons.photo_camera_outlined,
            onTap: () => Navigator.of(sheetContext).pop(PhotoSource.camera),
          ),
          RlListRow(
            label: strings.profilePhotoChooseFromLibrary,
            icon: Icons.photo_library_outlined,
            onTap: () => Navigator.of(sheetContext).pop(PhotoSource.library),
          ),
          if (hasPhoto)
            RlListRow(
              label: strings.profilePhotoRemove,
              icon: Icons.delete_outline_rounded,
              tone: context.palette.danger,
              onTap: () {
                Navigator.of(sheetContext).pop();
                _controller.removePhoto();
              },
            ),
        ],
      ),
    );
    if (source != null) await _controller.pickPhoto(source);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = context.strings;
    final ProfileFormState state = ref.watch(profileEditorControllerProvider);

    final String typedName = '${_firstName.text} ${_lastName.text}'.trim();

    // Shown under the field it is about rather than at the foot of the form.
    final AppFailure? failure = state.failure;
    final bool usernameTaken = failure is UsernameTakenFailure;

    final String? savedPhoto = ref.watch(localProfilePhotoProvider).valueOrNull;
    // The profile rather than the file, which may not have downloaded: a photo
    // that can't be shown can still be removed.
    final bool hasSavedPhoto = ref.watch(
      profileProvider.select(
        (AsyncValue<ApiProfile?> it) => it.valueOrNull?.profilePhotoUrl != null,
      ),
    );

    // The save round-tripped; leave, and let the profile screen show the result.
    ref.listen<ProfileFormState>(profileEditorControllerProvider, (
      ProfileFormState? previous,
      ProfileFormState next,
    ) {
      if (next.saved && previous?.saved != true) Navigator.of(context).pop();
    });

    return RlScaffold(
      appBar: RlAppBar(
        title: _existing == null
            ? strings.profileCreateTitle
            : strings.profileEditTitle,
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.lg,
        ),
        children: <Widget>[
          Center(
            child: RlAvatar(
              diameter: 108,
              path:
                  state.newPhoto?.path ??
                  (state.photoRemoved ? null : savedPhoto),
              fallbackLabel: typedName.isEmpty
                  ? ref.watch(avatarLabelProvider)
                  : typedName,
              isBusy: state.isPickingPhoto,
              onTap: () => _pickPhoto(
                hasPhoto:
                    state.newPhoto != null ||
                    (hasSavedPhoto && !state.photoRemoved),
              ),
            ),
          ),
          if (state.photoFailed) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            RlNotice(message: strings.profilePhotoFailed),
          ],

          const SizedBox(height: AppSpacing.section),
          RlTextField(
            label: strings.profileUsernameLabel,
            controller: _username,
            errorText:
                _usernameError ??
                (usernameTaken ? failure.describe(strings) : null),
            textInputAction: TextInputAction.next,
            enabled: !state.isSaving,
            onChanged: (_) => _clearErrors(),
          ),
          const SizedBox(height: AppSpacing.lg),
          RlTextField(
            label: strings.profileFirstNameLabel,
            controller: _firstName,
            errorText: _firstNameError,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.givenName],
            enabled: !state.isSaving,
            // The avatar's initials follow both name fields.
            onChanged: (_) => setState(_clearErrors),
          ),
          const SizedBox(height: AppSpacing.lg),
          RlTextField(
            label: strings.profileLastNameLabel,
            controller: _lastName,
            errorText: _lastNameError,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.familyName],
            enabled: !state.isSaving,
            onChanged: (_) => setState(_clearErrors),
          ),

          if (failure != null && !usernameTaken) ...<Widget>[
            const SizedBox(height: AppSpacing.xl),
            RlNotice(message: failure.describe(strings)),
          ],
          if (state.photoNotSaved) ...<Widget>[
            const SizedBox(height: AppSpacing.xl),
            RlNotice(message: strings.profilePhotoNotSaved),
          ],
          const SizedBox(height: AppSpacing.xl),
          RlButton(
            label: strings.actionSave,
            isBusy: state.isSaving,
            onPressed: _save,
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
