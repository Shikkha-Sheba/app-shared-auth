library shared_auth;

import 'models/auth_tokens.dart';
import 'shared_auth_method_channel.dart';

export 'models/auth_tokens.dart';

class SharedAuth {
  static final _impl = SharedAuthMethodChannel.instance;

  /// App B calls this once at startup, e.g.:
  /// `SharedAuth.configurePeer('com.ekkademy.auth')`
  /// (App A's Android applicationId). Not needed on App A itself.
  static Future<void> configurePeer(String authAppApplicationId) =>
      _impl.configurePeer(authAppApplicationId);

  /// App A calls this right after login succeeds.
  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    DateTime? expiresAt,
  }) {
    return _impl.saveTokens(AuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAtEpochMs: expiresAt?.millisecondsSinceEpoch,
    ));
  }

  /// Either app calls this to read the currently stored tokens.
  static Future<AuthTokens?> getTokens() => _impl.getTokens();

  /// App A calls this on logout. App B will then see no tokens.
  static Future<void> clearTokens() => _impl.clearTokens();

  /// Convenience check, treats an expired token as "logged out".
  static Future<bool> isLoggedIn() => _impl.isLoggedIn();

  /// Launches ekkademy_student from within edroom. Returns false if
  /// the student app isn't installed on this device.
  ///
  /// [reason] is an arbitrary tag the student app can read back via
  /// [consumeLaunchReason] to know WHY it was opened (e.g. `'live_class'`
  /// when launched from an active classroom, so it can offer a way back
  /// into the class). [authHandoff] is kept as a backward-compatible
  /// shorthand for the pre-existing `'auth_handoff'` tag — pass at most
  /// one of the two; an explicit [reason] wins if both are given.
  static Future<bool> launchStudentApp({
    String? flavor,
    bool authHandoff = false,
    String? reason,
  }) =>
      _impl.launchApp(
        androidPackage:
        'com.ekkademy.student${(flavor?.isNotEmpty == true && flavor != 'prod') ? ".${flavor}" : ''}',
        iosUrlScheme: 'ekkademystudent',
        reason: reason ?? (authHandoff ? 'auth_handoff' : null),
      );

  /// Launches edroom from within ekkademy_student. Returns false if
  /// edroom isn't installed on this device.
  ///
  /// See [launchStudentApp] for what [reason]/[authHandoff] do — edroom
  /// doesn't currently read [consumeLaunchReason] itself, but the tag is
  /// accepted symmetrically in case that changes.
  static Future<bool> launchEdroomApp({
    String? flavor,
    bool authHandoff = false,
    String? reason,
  }) =>
      _impl.launchApp(
        androidPackage:
        'com.ekkademy.edroom${(flavor?.isNotEmpty == true && flavor != 'prod') ? ".${flavor}" : ''}',
        iosUrlScheme: 'ekkademyedroom',
        reason: reason ?? (authHandoff ? 'auth_handoff' : null),
      );

  /// Call this once early in your app (e.g. splash / first frame) to find
  /// out whether this launch was a deep-link handoff from the peer app,
  /// and why. Returns null on a normal icon-tap launch.
  static Future<String?> consumeLaunchReason() => _impl.consumeLaunchReason();
}