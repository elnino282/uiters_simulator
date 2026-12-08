@tool
extends EditorPlugin
## Adds the Android sign-in library (android/uiters_signin, built by android/build.sh) to the exports that use Gradle
## ("Android Hosted", PD-100). The "Android" preset and every other platform are left alone.

var _export: SignInExport


func _enter_tree() -> void:
	_export = SignInExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)


class SignInExport extends EditorExportPlugin:
	const LIBRARY := "uiters_signin/bin/uiters_signin.aar"
	const DEPENDENCIES: PackedStringArray = [
		"androidx.credentials:credentials:1.6.0",
		"androidx.credentials:credentials-play-services-auth:1.6.0",
		"com.google.android.libraries.identity.googleid:googleid:1.1.1",
	]

	func _get_name() -> String:
		return "UitersSignIn"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return [LIBRARY] if _uses_gradle() else PackedStringArray()

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return DEPENDENCIES if _uses_gradle() else PackedStringArray()

	func _uses_gradle() -> bool:
		return bool(get_option(&"gradle_build/use_gradle_build"))
