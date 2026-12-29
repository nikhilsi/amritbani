# kotlinx.serialization
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt
-keepclassmembers class kotlinx.serialization.json.** {
    *** Companion;
}
-keepclasseswithmembers class kotlinx.serialization.json.** {
    kotlinx.serialization.KSerializer serializer(...);
}
-keep,includedescriptorclasses class com.omspark.amritbani.**$$serializer { *; }
-keepclassmembers class com.omspark.amritbani.** {
    *** Companion;
}
-keepclasseswithmembers class com.omspark.amritbani.** {
    kotlinx.serialization.KSerializer serializer(...);
}

# LiteRT's Kotlin classes are called from its native code.
-keep class com.google.ai.edge.litert.** { *; }
-keep class org.tensorflow.lite.** { *; }
-dontwarn com.google.ai.edge.litert.**
