# Optional ML Kit vision text scripts not bundled in Latin-only APK builds
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Keep local notifications + Gson models intact under R8
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# Keep permissions, camera, SQLite, audio, and file picker bridges intact
-keep class com.baseflow.permissionhandler.** { *; }
-keep class com.llfbandit.record.** { *; }
-keep class com.ryanheise.just_audio.** { *; }
-keep class com.tekartik.sqflite.** { *; }
-keep class io.flutter.plugins.camerax.** { *; }
