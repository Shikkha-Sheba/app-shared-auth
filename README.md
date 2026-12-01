# shared_auth

Share authentication sessions (access & refresh tokens) and enable cross-app navigation seamlessly between two Flutter applications on the same device.

- **App A (Auth Owner / Provider)**: e.g. `com.ekkademy.edroom` — Handles user authentication, saves tokens, and exposes them via a secure signature-level `ContentProvider`.
- **App B (Auth Consumer / Reader)**: e.g. `com.ekkademy.student` — Reads tokens shared by App A via `ContentResolver` (Android) or Keychain Sharing (iOS).

---

## 🛠 Features & Security Architecture

| Platform | Mechanism | Security |
|---|---|---|
| **Android** | App A stores tokens in `EncryptedSharedPreferences`. A custom `ContentProvider`, protected by a **signature-level custom permission**, exposes them cross-process. App B queries it through `ContentResolver`. | **OS-Enforced Signature Verification**: Only apps signed with the **exact same signing certificate** can be granted the custom permission and query the provider. |
| **iOS** | Both apps share access via **Keychain Sharing** (`Keychain Access Group`). | **Apple Developer Team Security**: Only apps belonging to the same Apple Developer Team and configured with the same Keychain entitlement can read/write shared items. |

---

## 🚀 Setup Guide

### 1. Add Dependency (`pubspec.yaml`)
In both App A (`edroom`) and App B (`student`), add:

```yaml
dependencies:
  shared_auth:
    path: ../shared_auth  # or git: url
```

---

### 2. Android Configuration

#### 2.1 Signing Key
Both APKs **must** be signed with the same key for the target environment (same debug keystore locally; same release keystore per environment in production). If keys differ, Android OS silently blocks permission access.

#### 2.2 Configure `build.gradle.kts` (Kotlin DSL) / `build.gradle`
To support running **Prod**, **Staging**, and **Dev** builds simultaneously on the same device without permission collisions (`INSTALL_FAILED_DUPLICATE_PERMISSION`), define `sharedAuthPermission` and `peerApplicationId` in your app's build script.

##### 🔹 Kotlin DSL (`android/app/build.gradle.kts`):

**In App B (`com.ekkademy.student`)'s `build.gradle.kts`:**
```kotlin
android {
    ...
    flavorDimensions += "app"

    productFlavors {
        create("dev") {
            dimension = "app"
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appName"] = "dEkkademy Student"
            manifestPlaceholders["peerApplicationId"] = "com.ekkademy.edroom.dev"
            manifestPlaceholders["sharedAuthPermission"] = "com.ekkademy.shared_auth.dev.permission.ACCESS_TOKEN"
        }

        create("staging") {
            dimension = "app"
            applicationIdSuffix = ".staging"
            manifestPlaceholders["appName"] = "sEkkademy Student"
            manifestPlaceholders["peerApplicationId"] = "com.ekkademy.edroom.staging"
            manifestPlaceholders["sharedAuthPermission"] = "com.ekkademy.shared_auth.staging.permission.ACCESS_TOKEN"
        }

        create("prod") {
            dimension = "app"
            manifestPlaceholders["appName"] = "Ekkademy Student"
            manifestPlaceholders["peerApplicationId"] = "com.ekkademy.edroom"
            manifestPlaceholders["sharedAuthPermission"] = "com.ekkademy.shared_auth.permission.ACCESS_TOKEN"
        }
    }
}
```

**In App A (`com.ekkademy.edroom`)'s `build.gradle.kts`:**
```kotlin
android {
    ...
    flavorDimensions += "app"

    productFlavors {
        create("dev") {
            dimension = "app"
            applicationIdSuffix = ".dev"
            manifestPlaceholders["appName"] = "dEkkademy Edroom"
            manifestPlaceholders["peerApplicationId"] = "com.ekkademy.student.dev"
            manifestPlaceholders["sharedAuthPermission"] = "com.ekkademy.shared_auth.dev.permission.ACCESS_TOKEN"
        }

        create("staging") {
            dimension = "app"
            applicationIdSuffix = ".staging"
            manifestPlaceholders["appName"] = "sEkkademy Edroom"
            manifestPlaceholders["peerApplicationId"] = "com.ekkademy.student.staging"
            manifestPlaceholders["sharedAuthPermission"] = "com.ekkademy.shared_auth.staging.permission.ACCESS_TOKEN"
        }

        create("prod") {
            dimension = "app"
            manifestPlaceholders["appName"] = "Ekkademy Edroom"
            manifestPlaceholders["peerApplicationId"] = "com.ekkademy.student"
            manifestPlaceholders["sharedAuthPermission"] = "com.ekkademy.shared_auth.permission.ACCESS_TOKEN"
        }
    }
}
```

---

#### 2.3 Android Manifests (`AndroidManifest.xml`)

##### 🔹 In App B (`com.ekkademy.student`)'s `android/app/src/main/AndroidManifest.xml`:
```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <!-- Shared Auth Permission -->
    <uses-permission android:name="${sharedAuthPermission}" />

    <application ...>
        ...
    </application>

    <!-- Package Visibility for Android 11+ -->
    <queries>
        <!-- Allows launching peer app (Edroom) -->
        <package android:name="${peerApplicationId}" />
    </queries>
</manifest>
```

##### 🔹 In App A (`com.ekkademy.edroom`)'s `android/app/src/main/AndroidManifest.xml`:
```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- Shared Auth Permission -->
    <uses-permission android:name="${sharedAuthPermission}" />

    <application ...>
        ...
    </application>

    <!-- Package Visibility for Android 11+ -->
    <queries>
        <!-- Allows launching peer app (Student) -->
        <package android:name="${peerApplicationId}" />
    </queries>
</manifest>
```

---

### 3. iOS Configuration (Keychain Sharing)

In Xcode, for **both** apps' Runner targets:
1. Open **Signing & Capabilities** -> **+ Capability** -> **Keychain Sharing**.
2. Add Keychain Group: `com.ekkademy.shared`.
3. Ensure both apps belong to the same Apple Developer Team. (See `ios/Runner.entitlements.example`).

---

## 💻 Usage Example

### App B (`com.ekkademy.student`) — Startup & Reading Tokens

```dart
import 'package:flutter/material.dart';
import 'package:shared_auth/shared_auth.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Configure peer (Edroom) applicationId based on environment
  const String env = String.fromEnvironment('FLAVOR', defaultValue: 'prod');
  final String peerAppId = env == 'prod' 
      ? 'com.ekkademy.edroom' 
      : 'com.ekkademy.edroom.$env';

  await SharedAuth.configurePeer(peerAppId);

  runApp(const MyApp());
}

// Check auth status & read shared tokens in App B:
Future<void> checkAuthStatus() async {
  final bool isLoggedIn = await SharedAuth.isLoggedIn();
  if (isLoggedIn) {
    final AuthTokens? tokens = await SharedAuth.getTokens();
    print("Access Token: ${tokens?.accessToken}");
    print("Refresh Token: ${tokens?.refreshToken}");
  } else {
    print("User is logged out or token expired");
  }
}
```

### App A (`com.ekkademy.edroom`) — Saving & Clearing Tokens

```dart
import 'package:shared_auth/shared_auth.dart';

// Call after successful login in App A:
Future<void> onLoginSuccess(String access, String refresh) async {
  await SharedAuth.saveTokens(
    accessToken: access,
    refreshToken: refresh,
    expiresAt: DateTime.now().add(const Duration(days: 30)),
  );
}

// Call on user logout in App A:
Future<void> onLogout() async {
  await SharedAuth.clearTokens();
}
```

---

## 🔄 Cross-App Launching & Navigation

Either app can launch the other app (e.g. for login handoff or deep-linking):

```dart
// Launch App B (Student) from App A (Edroom):
await SharedAuth.launchStudentApp(
  flavor: 'staging', // 'dev', 'staging', or null for prod
  reason: 'auth_handoff',
);

// Launch App A (Edroom) from App B (Student):
await SharedAuth.launchEdroomApp(
  flavor: 'staging', // 'dev', 'staging', or null for prod
  reason: 'login_required',
);

// Consume launch reason in receiving app's startup:
final String? reason = await SharedAuth.consumeLaunchReason();
if (reason == 'auth_handoff') {
  // Handle launch reason
}
```

---

## 📌 Technical Notes & Best Practices

- **Debug Builds**: Flutter uses default debug keystores per computer. Ensure both apps share the same `debug.keystore` during local development, or use release/staging builds.
- **Token Refresh**: When App A refreshes the access token in the background/foreground, it should call `SharedAuth.saveTokens()` to update the shared storage.
- **Logout Sync**: `SharedAuth.clearTokens()` called from App A immediately clears the shared token store. App B should re-check `SharedAuth.getTokens()` on app resume/active state.
