# Keep Flutter engine & plugin entry points safe under R8 shrinking.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.ngkyann.alpha.** { *; }

# Flutter deferred components optional Play Core references.
-dontwarn com.google.android.play.core.**

# Google Tink & Protobuf (used by flutter_secure_storage 11.x, no consumer rules bundled).
-keep class com.google.crypto.tink.** { *; }
-keep class com.google.protobuf.** { *; }
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite { *; }
-dontwarn com.google.crypto.tink.**
-dontwarn com.google.protobuf.**

# Native / plugin JNI bindings.
-keep class com.github.dart_lang.jni.** { *; }
-keep class com.tekartik.sqflite.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class jp.espresso3389.pdfrx.** { *; }
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod

# Optional compile-time / annotation packages commonly missing under R8 full mode.
-dontwarn com.google.errorprone.annotations.**
-dontwarn com.google.j2objc.annotations.**
-dontwarn com.google.auto.value.**
-dontwarn javax.annotation.**
-dontwarn org.checkerframework.**
-dontwarn org.jspecify.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
