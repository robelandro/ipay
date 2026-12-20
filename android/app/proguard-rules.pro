# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep app entry points referenced by AndroidManifest.xml and channels
-keep class com.nfta.ipay.MainActivity { *; }
-keep class com.nfta.ipay.SmsReceiver { *; }

# Flutter embedding references optional Play Core deferred components
-dontwarn com.google.android.play.core.**
