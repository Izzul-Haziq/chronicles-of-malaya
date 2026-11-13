@tool
extends EditorPlugin

var exporter

func _enter_tree():
    exporter = CCTExporter.new()
    add_export_plugin(exporter)

func _exit_tree():
    remove_export_plugin(exporter)

class CCTExporter extends EditorExportPlugin:
    func _get_name() -> String:
        return "CustomTabs"

    func _supports_platform(platform) -> bool:
        return platform is EditorExportPlatformAndroid

    func _get_android_manifest_application_element_contents(platform, debug) -> String:
        return '<meta-data android:name="org.godotengine.plugin.v2.CustomTabs" android:value="com.example.cct.CustomTabsPlugin"/>'