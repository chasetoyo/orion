import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/strings_context.dart';
import '../../../core/result/app_failure.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_strings.dart';
import '../../../services/api/models/api_user.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_user.dart';
import '../../../widgets/rl_list_row.dart';
import '../../../widgets/rl_notice.dart';
import '../application/profile_providers.dart';

/// Driver profile.
///
/// Also the first screen that exercises the whole stack end to end: the auth
/// service supplies a token, the HTTP service attaches it, and `GET
/// /api/v1/users/me` comes back as an [ApiUser] — or as a described failure.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = context.strings;
    final AuthUser? user = ref.watch(currentUserProvider);
    final AsyncValue<ApiUser> backendUser = ref.watch(backendUserProvider);

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gutter,
        vertical: AppSpacing.lg,
      ),
      children: <Widget>[
        _IdentityCard(user: user),
        RlSectionHeader(label: strings.profileTitle),
        RlListRow(
          label: strings.authEmailLabel,
          value: user?.email ?? '—',
        ),
        Divider(color: context.palette.hairline),
        RlListRow(
          label: strings.profileDisplayNameLabel,
          value: backendUser.maybeWhen(
            data: (ApiUser value) => value.id,
            orElse: () => '—',
          ),
        ),
        Divider(color: context.palette.hairline),
        RlListRow(
          label: strings.profileVehicleLabel,
          value: strings.comingSoonLabel,
        ),
        if (backendUser.hasError) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          RlNotice(
            message: switch (backendUser.error) {
              final AppFailure failure => failure.describe(strings),
              _ => strings.errorUnknown,
            },
          ),
        ],
        RlSectionHeader(label: strings.profileSessionHistory),
        Text(strings.sessionsEmptyBody, style: context.typography.bodyMedium),
      ],
    );
  }
}

/// The identity block: initial, label, verification state.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final AuthUser? user;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final String label = user?.label ?? '';
    final String initial = label.isEmpty ? '?' : label.characters.first;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.lg)),
        border: Border.all(color: palette.hairline),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.12),
              borderRadius: const BorderRadius.all(Radius.circular(AppRadii.md)),
            ),
            child: Text(
              initial.toUpperCase(),
              style: context.typography.titleLarge?.copyWith(
                color: palette.accent,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: context.typography.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  context.strings.appTagline,
                  style: context.typography.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
