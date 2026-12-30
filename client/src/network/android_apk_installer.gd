class_name AndroidApkInstaller
extends RefCounted
## Нативный мост установки APK на Android 7–16 через встроенный в Godot 4.8 FileProvider и JavaClassWrapper.

const FLAG_GRANT_READ_URI_PERMISSION := 1
const FLAG_ACTIVITY_NEW_TASK := 268435456
const APK_MIME_TYPE := "application/vnd.android.package-archive"


static func is_android_device() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


static func can_request_package_installs() -> bool:
	if not is_android_device():
		return true
	var runtime := Engine.get_singleton("AndroidRuntime")
	if runtime == null:
		return false
	var activity: Variant = runtime.call("getActivity")
	if activity == null:
		return false

	var build_ver := JavaClassWrapper.wrap("android.os.Build$VERSION")
	var exc := JavaClassWrapper.get_exception()
	if exc == null and build_ver != null:
		var sdk_int := int(build_ver.get("SDK_INT"))
		if sdk_int > 0 and sdk_int < 26:
			return true

	var pm: Variant = activity.call("getPackageManager")
	if pm == null:
		return false
	var allowed := bool(pm.call("canRequestPackageInstalls"))
	var pm_exc := JavaClassWrapper.get_exception()
	if pm_exc != null:
		push_warning("AndroidApkInstaller: canRequestPackageInstalls JNI error: %s" % str(pm_exc))
		return false
	return allowed


static func open_unknown_sources_settings() -> Dictionary:
	if not is_android_device():
		return {"ok": true, "mode": "desktop_simulation"}

	var runtime := Engine.get_singleton("AndroidRuntime")
	var activity: Variant = runtime.call("getActivity") if runtime != null else null
	if activity == null:
		return {"ok": false, "code": "NO_ACTIVITY", "message": "Не удалось получить Android Activity."}

	var pkg_name := str(activity.call("getPackageName"))
	var uri_cls := JavaClassWrapper.wrap("android.net.Uri")
	var intent_cls := JavaClassWrapper.wrap("android.content.Intent")
	var pkg_uri: Variant = uri_cls.call("parse", "package:" + pkg_name)
	var intent: Variant = intent_cls.call("Intent", "android.settings.MANAGE_UNKNOWN_APP_SOURCES", pkg_uri)
	intent.call("addFlags", FLAG_ACTIVITY_NEW_TASK)
	activity.call("startActivity", intent)

	var exc := JavaClassWrapper.get_exception()
	if exc != null:
		return {"ok": false, "code": "SETTINGS_INTENT_ERROR", "message": str(exc)}
	return {"ok": true, "mode": "android_settings_opened"}


static func launch_apk_installer(user_apk_path: String) -> Dictionary:
	if not FileAccess.file_exists(user_apk_path):
		return {"ok": false, "code": "APK_NOT_FOUND", "message": "Файл обновления не найден в user://updates."}

	var abs_path := ProjectSettings.globalize_path(user_apk_path)
	if not is_android_device():
		return {
			"ok": true,
			"mode": "desktop_simulation",
			"abs_path": abs_path,
			"message": "APK скачан и проверен в системной папке игры (на Android здесь открывается системный установщик).",
		}

	if not can_request_package_installs():
		return {
			"ok": false,
			"code": "PERMISSION_REQUIRED",
			"message": "Разрешите установку обновлений для приложения в настройках Android.",
		}

	var runtime := Engine.get_singleton("AndroidRuntime")
	var activity: Variant = runtime.call("getActivity") if runtime != null else null
	if activity == null:
		return {"ok": false, "code": "NO_ACTIVITY", "message": "Android Activity недоступна."}

	var file_cls := JavaClassWrapper.wrap("java.io.File")
	var provider_cls := JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	var intent_cls := JavaClassWrapper.wrap("android.content.Intent")

	var java_file: Variant = file_cls.call("File", abs_path)
	var authority := str(activity.call("getPackageName")) + ".fileprovider"
	var content_uri: Variant = provider_cls.call("getUriForFile", activity, authority, java_file)
	var uri_exc := JavaClassWrapper.get_exception()
	if uri_exc != null or content_uri == null:
		return {
			"ok": false,
			"code": "FILE_PROVIDER_ERROR",
			"message": "Ошибка FileProvider: %s" % str(uri_exc),
		}

	var intent: Variant = intent_cls.call("Intent", "android.intent.action.VIEW")
	intent.call("setDataAndType", content_uri, APK_MIME_TYPE)
	intent.call("addFlags", FLAG_GRANT_READ_URI_PERMISSION | FLAG_ACTIVITY_NEW_TASK)
	activity.call("startActivity", intent)

	var start_exc := JavaClassWrapper.get_exception()
	if start_exc != null:
		return {
			"ok": false,
			"code": "INSTALL_INTENT_ERROR",
			"message": "Не удалось запустить установщик Android: %s" % str(start_exc),
		}

	return {
		"ok": true,
		"mode": "android_package_installer",
		"abs_path": abs_path,
		"message": "Запущен системный установщик Android.",
	}
