import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/core.dart';
import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import '../utils/profile_settings_navigator.dart';
import '../widgets/settings_list_widget.dart';

/// Settings screen housing Support & About and Danger Zone actions.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<ProfileCubit, ProfileState>(
      buildWhen: (prev, curr) =>
          prev.status != curr.status ||
          prev.settingsItems != curr.settingsItems,
      builder: (context, state) {
        if (state.status == ProfileStatus.loading ||
            state.status == ProfileStatus.initial) {
          return const Scaffold(body: ProfileShimmer());
        }

        if (state.status == ProfileStatus.error) {
          return Scaffold(
            body: AppErrorState(
              message: context.localizedError(
                errorKey: state.errorKey,
                fallback: state.errorMessage,
              ),
              onRetry: () => context.read<ProfileCubit>().loadProfile(),
            ),
          );
        }

        final allItems = state.settingsItems;
        final supportInfo = allItems
            .where((item) => const {'help', 'about'}.contains(item.id))
            .toList();
        final dangerZone = allItems
            .where(
              (item) => const {'logout', 'delete_account'}.contains(item.id),
            )
            .toList();

        return Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop =
                  constraints.maxWidth >= AppDimensions.breakpointDesktop;
              final hp = isDesktop
                  ? ((constraints.maxWidth -
                                AppDimensions.breakpointMaxContent) /
                            2)
                        .clamp(AppDimensions.paddingSectionLG, double.infinity)
                  : AppDimensions.paddingXL;

              return CustomScrollView(
                slivers: [
                  SliverGlassAppBar(
                    leading: IconButton(
                      onPressed: () => context.pop(),
                      icon: Icon(
                        LucideIcons.arrowLeft,
                        color: colorScheme.onSurface,
                      ),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                    ),
                    titleWidget: Text(
                      context.l10n.settings,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: hp),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        const SizedBox(height: AppDimensions.paddingXXL),
                        SettingsListWidget(
                          title: context.l10n.supportAndAbout,
                          items: supportInfo,
                          isDarkMode: false,
                          startIndex: 0,
                          onDarkModeToggle: () {},
                          onItemTapped: (id) =>
                              handleProfileSettingsNavigation(context, id),
                        ),
                        const SizedBox(height: AppDimensions.paddingXXL),
                        SettingsListWidget(
                          title: context.l10n.dangerZone,
                          items: dangerZone,
                          isDarkMode: false,
                          startIndex: 3,
                          onDarkModeToggle: () {},
                          onItemTapped: (id) =>
                              handleProfileSettingsNavigation(context, id),
                        ),
                        const SizedBox(height: AppDimensions.bottomNavPadding),
                      ]),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
