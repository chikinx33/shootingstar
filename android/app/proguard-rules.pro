# WorkManager (pulled in by Google Mobile Ads) creates its Room database by
# reflection. R8 removed the generated WorkDatabase_Impl constructor, so the
# release app crashed on launch (v13.1.6, build 148: "Failed to create an
# instance of androidx.work.impl.WorkDatabase"). The Flutter Gradle plugin
# picks this file up for release builds.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
