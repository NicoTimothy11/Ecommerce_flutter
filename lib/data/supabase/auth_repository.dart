import 'package:supabase_flutter/supabase_flutter.dart';

import '../exceptions.dart';
import '../local/db.dart';
import '../models.dart';
import '../repositories.dart';

const kAuthRedirect = 'com.team.marketplace://login-callback';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseClient get _db => Supabase.instance.client;

  @override
  Stream<Profile?> watchProfile() =>
      _db.auth.onAuthStateChange.asyncMap<Profile?>((state) async {
        final user = state.session?.user;
        if (user == null) return null;
        final row = await _db
            .from('profiles')
            .select()
            .eq('id', user.id)
            .single();
        return Profile.fromJson(row);
      });

  @override
  Future<void> signInWithGoogle() async {
    await _db.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kAuthRedirect,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  @override
  Future<void> signInWithEmail(String email, String password) => _guard(
    () => _db.auth.signInWithPassword(email: email.trim(), password: password),
  );

  @override
  Future<void> signUpWithEmail(
    String email,
    String password,
  ) => _guard(() async {
    final res = await _db.auth.signUp(email: email.trim(), password: password);
    if (res.session == null) {
      throw AuthFailedException(
        'Account created, but Supabase still requires email confirmation. '
        'Turn off "Confirm email" under Authentication > Providers > Email.',
      );
    }
  });

  Future<void> _guard(Future<void> Function() body) async {
    try {
      await body();
    } on AuthException catch (e) {
      throw AuthFailedException(e.message);
    }
  }

  @override
  Future<void> signOut() async {
    await LocalDb.clearUserData();
    await _db.auth.signOut();
  }

  @override
  Future<void> updateDisplayName(String name) async {
    await _db
        .from('profiles')
        .update({'display_name': name.trim()})
        .eq('id', _db.auth.currentUser!.id);
  }
}
