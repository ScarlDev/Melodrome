# Reglas de retención R8 para audio_service, just_audio (ExoPlayer/Media3) y MediaSession
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.just_audio.** { *; }
-keep class com.ryanheise.audio_session.** { *; }
-keep class androidx.media.** { *; }
-keep class android.support.v4.media.** { *; }
-keepclassmembers class **.R$drawable {
    public static int ic_stat_melodrome;
    public static int audio_service_*;
}
