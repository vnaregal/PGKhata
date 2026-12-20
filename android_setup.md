# Android setup after `flutter create`

These edits are applied once, after `flutter create --platforms android --org in.pgkhata --project-name pg_khata .` generates `android/`.

## `android/app/build.gradle.kts`

```kotlin
plugins {
    id("com.android.application")
    id("com.google.gms.google-services")        // Firebase
    id("com.google.firebase.crashlytics")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "in.pgkhata.app"
    defaultConfig {
        applicationId = "in.pgkhata.app"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "PG Khata DEV")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "PG Khata")
        }
    }
    // release signingConfig reads android/key.properties (never committed)
}
```

`android/settings.gradle.kts` plugins block also needs
`id("com.google.gms.google-services") version "4.4.2" apply false` and
`id("com.google.firebase.crashlytics") version "3.0.2" apply false` (use current versions).

## `android/app/src/main/AndroidManifest.xml`

- `android:label="@string/app_name"` on `<application>`.
- Inside `<manifest>`:

```xml
<queries>
  <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
  <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="sms"/></intent>
  <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
  <package android:name="com.whatsapp"/>
  <package android:name="com.whatsapp.w4b"/>
</queries>
```

No `READ_CONTACTS` and no `READ_SMS` permission.
