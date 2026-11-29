# R8 rules for release builds.

# ML Kit text recognition (camera math) only ships the Latin model. The plugin
# still references the optional Chinese / Devanagari / Japanese / Korean
# recognisers, which aren't bundled: tell R8 they are intentionally absent.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Flutter's engine references Play Core (deferred components), which this app
# doesn't use.
-dontwarn com.google.android.play.core.**
