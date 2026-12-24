# Keep kotlinx.serialization serializers & models
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt
-keepclassmembers class kotlinx.serialization.json.** {
    *** Companion;
}
-keepclasseswithmembers class kotlinx.serialization.json.** {
    kotlinx.serialization.KSerializer serializer(...);
}
-keep,includedescriptorclasses class com.thanhduong.dmxhub.data.model.**$$serializer { *; }
-keepclassmembers class com.thanhduong.dmxhub.data.model.** {
    *** Companion;
}
-keepclasseswithmembers class com.thanhduong.dmxhub.data.model.** {
    kotlinx.serialization.KSerializer serializer(...);
}
-keep class com.thanhduong.dmxhub.data.model.** { *; }
