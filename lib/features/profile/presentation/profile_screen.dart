import 'package:flutter/material.dart';

import 'package:verixa/core/widgets/liquid_glass.dart';

import '../../../core/widgets/glass_title_bar.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/phone_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../auth/application/auth_providers.dart';
import '../application/profile_providers.dart';
import '../domain/profile_data.dart';
import '../domain/profile_section.dart';
import '../../../core/widgets/glass_nav_bar.dart' show GlassPill;
import 'widgets/completion_card.dart';
import 'widgets/profile_popups.dart';
import 'widgets/section_tile.dart';
import '../../../core/utils/admin.dart';
import '../../workstyle/workstyle.dart';
import '../../auth/application/session.dart';
import '../../../app/tour_keys.dart';
import '../../legal/tour_runner.dart';

/// Profile tab: completion indicator plus the step-by-step sections
/// from CLAUDE.md §5.
bool _published = false;

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext button, WidgetRef ref) async {
    if (!await confirmSignOut(button)) return;
    await signOutAndResetGuides(ref.read);
    if (button.mounted) button.go(AppRoutes.welcome);
  }

  Future<void> _clearProfile(BuildContext button, WidgetRef ref) async {
    if (!await confirmClearProfile(button)) return;
    final ok = await ref.read(profileClearControllerProvider.notifier).clear();
    if (!button.mounted) return;
    ScaffoldMessenger.of(button).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Profile cleared. Import a resume or fill it in step by step.'
              : 'Couldn’t clear your profile. Check your connection.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // If the student is visible to recruiters, republish their card once
    // per app session so profile edits reach recruiters.
    ref.listen(profileDataProvider, (_, next) {
      final data = next.value;
      final ws = ref.read(workStyleProvider).value;
      final uid = ref.read(authServiceProvider).currentUser?.uid;
      if (data != null && uid != null && ws?.visible == true && !_published) {
        _published = true;
        ref.read(candidateSyncProvider).publish(uid, data, ws!.traits).ignore();
      }
    });
    final profile = ref.watch(profileDataProvider);
    final phone = ref.watch(currentUserProvider)?.phoneNumber;
    final navInset =
        AppSizes.navBarHeight + MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: GlassTitleBar(
          title: 'Profile',
          child: profile.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.botanicalGreen),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(AppSpacing.pageGutter),
              child: Text(
                'Couldn’t load your profile. Check your connection.',
                style: AppTypography.bodyLarge.copyWith(
                  color: AppColors.mutedText,
                ),
              ),
            ),
            data: (data) => ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.pageGutter,
                AppSpacing.md,
                AppSpacing.pageGutter,
                navInset + AppSpacing.lg,
              ),
              children: [
                if (data != null) ...[
                  // About on the left, Sign out on the right.
                  Row(
                    children: [
                      Builder(
                        key: TourKeys.profileAbout,
                        builder: (button) => _AboutCapsule(
                          onTap: () => showAboutPanel(
                            button,
                            name: data.contact.fullName,
                            phone: phone,
                            gmail: ref
                                .read(currentUserProvider)
                                ?.providerData
                                .where((p) => p.providerId == 'google.com')
                                .map((p) => p.email)
                                .nonNulls
                                .firstOrNull,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Builder(
                        builder: (button) =>
                            _SignOutButton(onTap: () => _signOut(button, ref)),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _Header(data: data, phone: phone),
                  const SizedBox(height: AppSpacing.lg),
                  PageTour(name: 'profile', steps: () => TourKeys.profile),
                  // Most-used first: resumes and histories.
                  const _Label('RESUMES'),
                  _LinkTile(
                    icon: Icons.description_outlined,
                    title: 'My resumes',
                    subtitle:
                        'Tailored versions, PDF/Word export, cover letters',
                    onTap: () => context.push(AppRoutes.resumes),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _LinkTile(
                    icon: Icons.history,
                    title: 'Scan history',
                    subtitle: 'Past security scans and ATS scores',
                    onTap: () => context.push(AppRoutes.scanHistory),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _LinkTile(
                    icon: Icons.compare_arrows,
                    title: 'Match history',
                    subtitle: 'Job descriptions you’ve matched against',
                    onTap: () => context.push(AppRoutes.matchHistory),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  _ProfileSections(data: data),
                  const SizedBox(height: AppSpacing.md),
                  _RecruiterSection(key: TourKeys.profileRecruiters),
                  const SizedBox(height: AppSpacing.md),
                  _LinkTile(
                    icon: Icons.upload_file_outlined,
                    title: 'Import from a resume',
                    subtitle: 'Fill your profile from an old PDF or DOCX',
                    onTap: () => context.push(AppRoutes.resumeImport),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Builder(
                    builder: (button) => _LinkTile(
                      icon: Icons.delete_sweep_outlined,
                      title: 'Clear profile',
                      subtitle:
                          'Empty every section, e.g. before importing a new resume',
                      onTap: () => _clearProfile(button, ref),
                    ),
                  ),
                ],
                // A way out even if the profile can't load (normally Sign
                // out is in About).
                if (data == null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Builder(
                    builder: (button) => AppButton(
                      label: 'Sign out',
                      style: AppButtonStyle.outlined,
                      onPressed: () => _signOut(button, ref),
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

class _Header extends StatelessWidget {
  const _Header({required this.data, required this.phone});

  final ProfileData data;
  final String? phone;

  @override
  Widget build(BuildContext context) {
    final org = data.statusDetails.organisation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          data.contact.fullName.isEmpty ? 'Profile' : data.contact.fullName,
          style: AppTypography.displayMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          [
            data.status.label,
            if (org.isNotEmpty) org,
            if (phone != null) PhoneUtils.pretty(phone!),
          ].join(' · '),
          style: AppTypography.bodyMedium.copyWith(color: AppColors.mutedText),
        ),
      ],
    );
  }
}

/// A plain navigation row, e.g. "Scan history".
class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: LiquidCard(
        child: Material(
          color: AppColors.glassCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: const BorderSide(color: AppColors.stone),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Icon(icon, color: AppColors.botanicalGreen),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTypography.labelLarge.copyWith(
                            fontSize: 16,
                          ),
                        ),
                        Text(subtitle, style: AppTypography.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.softSage),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small glass capsule at the top right: "About".
class _AboutCapsule extends StatelessWidget {
  const _AboutCapsule({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'About your account and Verixa',
      excludeSemantics: true,
      child: PressScale(
        child: GlassPill(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: AppColors.botanicalGreen,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'About',
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.botanicalGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round glass button with a door-and-arrow icon, top right of Profile.
class _SignOutButton extends StatelessWidget {
  const _SignOutButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Sign out',
      child: Semantics(
        button: true,
        label: 'Sign out',
        excludeSemantics: true,
        child: PressScale(
          child: GlassPill(
            child: InkWell(
              onTap: onTap,
              child: const Padding(
                padding: EdgeInsets.all(AppSpacing.xs + 2),
                child: Icon(
                  Icons.logout_rounded,
                  size: 20,
                  color: AppColors.botanicalGreen,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Work style quiz and "Visible to recruiters".
class _RecruiterSection extends ConsumerWidget {
  const _RecruiterSection({super.key});

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool on) async {
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) return;
    final profile = ref.read(profileDataProvider).value;
    final ws = ref.read(workStyleProvider).value ?? const WorkStyle();
    try {
      await ref
          .read(candidateSyncProvider)
          .setVisible(uid, on, profile, ws.traits)
          .timeout(const Duration(seconds: 15));
      if (on && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Approved recruiters can now find your profile.'),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update. Check your connection.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = ref.watch(workStyleProvider).value ?? const WorkStyle();
    final admin = isAdmin(ref.watch(currentUserProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'FOR RECRUITERS',
          style: AppTypography.labelMedium.copyWith(color: AppColors.mutedText),
        ),
        const SizedBox(height: AppSpacing.sm),
        _LinkTile(
          icon: Icons.psychology_outlined,
          title: ws.taken
              ? 'Work style: ${ws.summary}'
              : 'Take the work-style quiz',
          subtitle: ws.taken
              ? 'Retake any time · used to match you with teams'
              : '2 minutes · helps recruiters see how you like to work',
          onTap: () => context.push(AppRoutes.workStyle),
        ),
        const SizedBox(height: AppSpacing.sm),
        LiquidCard(
          child: Material(
            color: AppColors.glassCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: const BorderSide(color: AppColors.stone),
            ),
            child: SwitchListTile(
              value: ws.visible,
              onChanged: (on) => _toggle(context, ref, on),
              activeThumbColor: AppColors.botanicalGreen,
              secondary: const Icon(
                Icons.visibility_outlined,
                color: AppColors.botanicalGreen,
              ),
              title: Text(
                'Visible to recruiters',
                style: AppTypography.labelLarge.copyWith(fontSize: 16),
              ),
              subtitle: Text(
                ws.visible
                    ? 'Approved recruiters can see your skills, projects, '
                          'education and work style (not your phone number).'
                    : 'Off: recruiters can’t find you.',
                style: AppTypography.bodySmall,
              ),
            ),
          ),
        ),
        if (admin) ...[
          const SizedBox(height: AppSpacing.sm),
          _LinkTile(
            icon: Icons.admin_panel_settings_outlined,
            title: 'Admin',
            subtitle: 'Approve recruiters, hide reviews and job posts',
            onTap: () => context.push(AppRoutes.admin),
          ),
        ],
      ],
    );
  }
}

/// Small grey section label, e.g. "RESUMES".
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(
      text,
      style: AppTypography.labelMedium.copyWith(color: AppColors.mutedText),
    ),
  );
}

/// The profile sections, always behind a closed dropdown that opens on tap.
/// While the profile is incomplete the green progress card sits above it.
class _ProfileSections extends StatefulWidget {
  const _ProfileSections({required this.data});

  final ProfileData data;

  @override
  State<_ProfileSections> createState() => _ProfileSectionsState();
}

class _ProfileSectionsState extends State<_ProfileSections> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final complete = data.nextIncomplete == null;
    final rows = Column(
      children: [
        for (final section in ProfileSection.values) ...[
          SectionTile(
            section: section,
            isComplete: data.isComplete(section),
            summary: data.summaryFor(section),
            onTap: () => context.push(AppRoutes.profileEdit(section.id)),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );

    final total = ProfileSection.core.length;
    // Complete: the green card itself is the dropdown. Incomplete: the
    // progress card stays on top and a lighter row opens the sections.
    final fg = complete ? AppColors.ivory : AppColors.charcoal;
    final toggle = PressScale(
      child: Material(
        key: complete ? TourKeys.profileProgress : null,
        color: complete ? AppColors.botanicalGreen : AppColors.glassCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            complete ? AppRadius.lg : AppRadius.md,
          ),
          side: complete
              ? BorderSide.none
              : const BorderSide(color: AppColors.stone),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(
            complete ? AppRadius.lg : AppRadius.md,
          ),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Icon(
                  complete ? Icons.verified_outlined : Icons.list_alt_outlined,
                  color: complete ? AppColors.ivory : AppColors.botanicalGreen,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        complete ? 'Profile complete' : 'Profile sections',
                        style: AppTypography.labelLarge.copyWith(
                          color: fg,
                          fontSize: complete ? null : 16,
                        ),
                      ),
                      Text(
                        _open
                            ? 'Tap a section to edit it'
                            : complete
                            ? 'All $total core sections done · tap to view '
                                  'or edit'
                            : '${data.completedCoreCount} of $total core '
                                  'sections done · tap to view or edit',
                        style: AppTypography.bodySmall.copyWith(
                          color: complete
                              ? AppColors.ivory.withValues(alpha: 0.8)
                              : AppColors.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: AppMotion.medium,
                  child: Icon(
                    Icons.expand_more_rounded,
                    color: complete ? AppColors.ivory : AppColors.botanicalGreen,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!complete) ...[
          CompletionCard(
            key: TourKeys.profileProgress,
            completion: data.completion,
            completedCount: data.completedCoreCount,
            next: data.nextIncomplete,
            onContinue: () => context.push(
              AppRoutes.profileEdit(data.nextIncomplete!.id, guided: true),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        const _Label('YOUR PROFILE'),
        toggle,
        AnimatedSize(
          duration: AppMotion.page,
          curve: AppMotion.enter,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: rows,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
