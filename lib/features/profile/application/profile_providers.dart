import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_providers.dart';
import '../../workstyle/workstyle.dart' show candidateSyncProvider, workStyleProvider;
import '../data/profile_repository.dart';
import '../domain/profile_data.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(firestoreProvider)),
);

/// Live profile of the signed-in user (null when signed out).
final profileDataProvider = StreamProvider<ProfileData?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watch(user.uid);
});

/// The current profile, waiting for it to load if needed.
///
/// Use this from controllers instead of `ref.read(profileDataProvider).value`,
/// which is null until something has started listening to the provider
/// (e.g. when the Profile tab hasn't been opened yet).
Future<ProfileData?> loadCurrentProfile(Ref ref) async {
  final uid = ref.read(authServiceProvider).currentUser?.uid;
  if (uid == null) return null;
  try {
    // First snapshot: from the local cache instantly when available,
    // otherwise from the server.
    return await ref
        .read(profileRepositoryProvider)
        .watch(uid)
        .first
        .timeout(const Duration(seconds: 15));
  } catch (_) {
    return null; // offline with nothing cached, or the stream errored
  }
}

final profileSaveControllerProvider =
    NotifierProvider<ProfileSaveController, AsyncValue<void>>(
        ProfileSaveController.new);

/// Runs a section save and exposes loading / error state to the editor.
class ProfileSaveController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// [write] receives the signed-in uid and the repository.
  /// Returns true when the save succeeded.
  Future<bool> save(
    Future<void> Function(String uid, ProfileRepository repo) write,
  ) async {
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) {
      state = AsyncError('signed-out', StackTrace.current);
      return false;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => write(uid, ref.read(profileRepositoryProvider))
          .timeout(const Duration(seconds: 15)),
    );
    return !state.hasError;
  }

  void reset() => state = const AsyncData(null);
}

final profileClearControllerProvider =
    NotifierProvider<ProfileClearController, AsyncValue<void>>(
        ProfileClearController.new);

/// "Clear profile": empties every section so a new resume can be imported
/// from scratch.
class ProfileClearController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Returns true when the profile was cleared.
  Future<bool> clear() async {
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) return false;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref
          .read(profileRepositoryProvider)
          .clearSections(uid)
          .timeout(const Duration(seconds: 15));
      // Recruiters must not keep seeing the old details.
      final ws = await ref.read(workStyleProvider.future);
      if (ws.visible) {
        final profile = await loadCurrentProfile(ref);
        if (profile != null) {
          await ref.read(candidateSyncProvider).publish(uid, profile, ws.traits);
        }
      }
    });
    return !state.hasError;
  }
}
