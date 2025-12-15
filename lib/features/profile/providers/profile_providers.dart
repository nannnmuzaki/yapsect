import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/providers.dart';
import '../../../models/user_profile.dart';

/// Provider for current user's profile
final currentUserProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final authService = ref.watch(authServiceProvider);
  final userId = authService.currentUserId;

  if (userId == null) return null;

  final profileData = await authService.getUserProfile(userId);
  if (profileData == null) return null;

  return UserProfile.fromJson(profileData);
});

/// Provider for updating username
final updateUsernameProvider = Provider((ref) {
  return (String username) async {
    final authService = ref.read(authServiceProvider);
    await authService.updateProfile(username: username);

    // Refresh profile after update
    ref.invalidate(currentUserProfileProvider);
  };
});

/// Provider for deleting account
final deleteAccountProvider = Provider((ref) {
  return () async {
    final supabase = ref.read(supabaseClientProvider);
    final userId = supabase.auth.currentUser?.id;

    if (userId == null) throw Exception('User not authenticated');

    // Delete user from auth.users (cascades to all tables)
    await supabase.rpc('delete_user');

    // Sign out
    final authService = ref.read(authServiceProvider);
    await authService.signOut();
  };
});
