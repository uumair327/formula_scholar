import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/core.dart';
import '../../../auth/auth.dart';
import '../cubit/profile_cubit.dart';
import '../widgets/account/delete_account_dialog.dart';

/// Shared navigation and action handler for profile and settings list items.
void handleProfileSettingsNavigation(BuildContext context, String id) {
  switch (id) {
    case 'account':
      context.push(AppRoutes.accountInfoPath);
      return;
    case 'bookmarks':
      StatefulNavigationShell.of(context).goBranch(3);
      return;
    case 'study_planner':
      context.pushNamed(AppRoutes.studyPlannerName);
      return;
    case 'achievements':
      context.pushNamed(AppRoutes.achievementsName);
      return;
    case 'notifications':
      context.push(AppRoutes.notificationsPath);
      return;
    case 'language':
      context.push(AppRoutes.languageLocalizationPath);
      return;
    case 'help':
      context.push(AppRoutes.helpSupportPath);
      return;
    case 'about':
      context.push(AppRoutes.aboutAppPath);
      return;
    case 'change_password':
      final state = context.read<ProfileCubit>().state;
      showForgotPasswordDialog(context, state.profile?.email ?? '');
      return;
    case 'logout':
      _handleLogout(context);
      return;
    case 'delete_account':
      DeleteAccountDialog.show(context);
      return;
    default:
      return;
  }
}

Future<void> _handleLogout(BuildContext context) async {
  await context.read<AuthCubit>().signOut();
  if (context.mounted) {
    context.read<CurriculumCubit>().clear();
    context.go(AppRoutes.loginPath);
  }
}
