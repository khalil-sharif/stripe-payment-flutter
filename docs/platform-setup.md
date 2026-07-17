# Platform setup

This repository contains the Dart application layer. The `android/` and `ios/`
folders are generated, not committed — run this once in the project root:

```bash
flutter create . --platforms=android,ios --org com.example
```

Then apply the changes below. Skipping them does not break compilation; it
breaks payments at runtime, usually with an error that does not name the cause.

---

## Android

### 1. `MainActivity` must extend `FlutterFragmentActivity`

This is the single most common Android setup failure. Stripe's 3D Secure and
Google Pay flows present **fragments**, which a plain `FlutterActivity` cannot
host. The symptom is a crash or a silently dismissed sheet the first time a
card requires authentication — long after checkout "worked" in testing with
non-3DS test cards.

`android/app/src/main/kotlin/<your/org>/MainActivity.kt`:

```kotlin
package com.example.stripe_payment_flutter

import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity()
```

### 2. Theme must inherit from an AppCompat / MaterialComponents theme

`android/app/src/main/res/values/styles.xml` (and `values-night/styles.xml`):

```xml
<style name="LaunchTheme" parent="Theme.MaterialComponents.DayNight.NoActionBar">
    <item name="android:windowBackground">@drawable/launch_background</item>
</style>
```

The Stripe SDK inflates AppCompat views. A `@android:style/Theme.*` parent
throws `IllegalStateException: You need to use a Theme.AppCompat theme`.

### 3. `minSdkVersion`

`android/app/build.gradle`:

```gradle
android {
    compileSdk 34
    defaultConfig {
        minSdk 21          // flutter_stripe requires 21+
        targetSdk 34
    }
}
```

### 4. Google Pay metadata

`android/app/src/main/AndroidManifest.xml`, inside `<application>`:

```xml
<meta-data
    android:name="com.google.android.gms.wallet.api.enabled"
    android:value="true" />
```

Google Pay does not appear in the Payment Sheet without this, with no error.

---

## iOS

### 1. Minimum deployment target

`ios/Podfile`:

```ruby
platform :ios, '13.0'
```

and set **iOS Deployment Target = 13.0** in Xcode (Runner target → General).

### 2. Apple Pay capability

1. Xcode → Runner target → **Signing & Capabilities** → **+ Capability** →
   **Apple Pay**.
2. Add your merchant ID (e.g. `merchant.com.example.stripepayments`).
3. The identifier must match `AppConstants.merchantIdentifier` in
   `lib/core/constants/app_constants.dart` **exactly**. A mismatch makes the
   Apple Pay button never appear, and `isApplePaySupported()` returns false
   with no diagnostic.
4. Register the same merchant ID in the
   [Stripe dashboard](https://dashboard.stripe.com/settings/payments/apple_pay)
   and upload the certificate Apple issues.

Apple Pay only works on a **real device** with a card in Wallet. The simulator
reports support but cannot authorise.

### 3. Return URL scheme (3D Secure)

`Stripe.urlScheme` is set to `flutterstripe` in `StripeServiceImpl.initialize`.
Declare the matching scheme in `ios/Runner/Info.plist` so the bank's 3DS page
can hand control back to the app:

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleTypeRole</key>
    <string>Editor</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>flutterstripe</string>
    </array>
  </dict>
</array>
```

---

## Verifying the setup

| Check | Expected |
|---|---|
| `flutter run` with no `STRIPE_PUBLISHABLE_KEY` | App shows the "Configuration error" screen, not a crash |
| Card `4242 4242 4242 4242` | Payment succeeds |
| Card `4000 0025 0000 3155` | A 3D Secure sheet appears and can be completed |
| Card `4000 0000 0000 9995` | "Your card has insufficient funds." |
| Google Pay on a device with a saved card | Button appears in the Payment Sheet |
| Apple Pay on a real device with Wallet set up | Button appears in the Payment Sheet |

If the 3DS card crashes on Android, revisit step 1 — `FlutterFragmentActivity`.
