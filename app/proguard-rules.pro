# 1. PARA SA JNI / NATIVE BINDING
# Huwag galawin ang mga methods na may 'native' para hindi mag-error ang System.load()
-keepclasseswithmembernames class * {
    native <methods>;
}

# 2. PARA SA ANDROID COMPONENTS
# Kailangan itong i-keep para ma-launch ng Android OS ang app mo
-keep public class * extends android.app.Activity
-keep public class * extends android.app.Application
-keep public class * extends android.app.Service
-keep public class * extends android.content.BroadcastReceiver
-keep public class * extends android.content.ContentProvider

# 3. PARA SA REFLECTION (Class.forName)
# Dahil ginagamit mo ang Class.forName(GameActivity), kailangan mong i-keep 
# ang target para hindi ito ma-rename ng ProGuard.
-keep class com.tencent.tmgp.cod.** { *; }

# 4. PARA SA WEBVIEW
# Dahil may WebView ka para sa Get Key system, i-keep natin ang JS interfaces
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# 5. OPTIMIZATION & CLEANUP
# Tanggalin ang mga logs at gawing "a", "b", "c" ang mga method names
-optimizationpasses 5
-allowaccessmodification
-dontpreverify

# Itatago ang original source file name sa decompiler
-renamesourcefileattribute SourceFile
-keepattributes SourceFile,LineNumberTable,Signature,EnclosingMethod
