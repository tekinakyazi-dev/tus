"""`flutter create .` sonrası Android ayarlarını yapar (CI ve yerel kurulum için).

- AndroidManifest.xml'i bildirim izinli sürümle değiştirir
- build.gradle(.kts) dosyasına desugaring ekler (flutter_local_notifications için zorunlu)
- iOS Info.plist'e kamera/galeri izin açıklamalarını ekler
"""
import pathlib
import re
import shutil

root = pathlib.Path(__file__).resolve().parent.parent

# 1) Manifest
shutil.copy(root / "tool" / "AndroidManifest.xml", root / "android/app/src/main/AndroidManifest.xml")

# 2) Desugaring
kts = root / "android/app/build.gradle.kts"
groovy = root / "android/app/build.gradle"
if kts.exists():
    s = kts.read_text()
    # flutter_local_notifications ve androidx.core yeni sürümleri SDK 37 ister
    s = re.sub(r"compileSdk\s*=\s*flutter\.compileSdkVersion", "compileSdk = 37", s)
    if "isCoreLibraryDesugaringEnabled" not in s:
        s = re.sub(r"compileOptions\s*\{", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", s, count=1)
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    if "checkReleaseBuilds" not in s:
        # Android lint aracı derlemede çöküyor (araç hatası); yayın derlemesinde kapat
        s = re.sub(r"(\nandroid\s*\{)", r"\1\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }", s, count=1)
    if "keystoreProperties" not in s:
        # Sabit imza: android/key.properties varsa (CI'da şifreli anahtardan üretilir) sürüm
        # o anahtarla imzalanır; böylece her yeni APK eskisinin üstüne kurulur.
        s = re.sub(
            r"(\nandroid\s*\{)",
            "\nval keystorePropertiesFile = rootProject.file(\"key.properties\")\n"
            "val keystoreProperties = java.util.Properties().apply {\n"
            "    if (keystorePropertiesFile.exists()) load(java.io.FileInputStream(keystorePropertiesFile))\n"
            "}\n\\1\n"
            "    signingConfigs {\n"
            "        create(\"release\") {\n"
            "            if (keystorePropertiesFile.exists()) {\n"
            "                keyAlias = keystoreProperties[\"keyAlias\"] as String\n"
            "                keyPassword = keystoreProperties[\"keyPassword\"] as String\n"
            "                storeFile = file(keystoreProperties[\"storeFile\"] as String)\n"
            "                storePassword = keystoreProperties[\"storePassword\"] as String\n"
            "            }\n"
            "        }\n"
            "    }",
            s,
            count=1,
        )
        s, n = re.subn(
            r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
            'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") '
            'else signingConfigs.getByName("debug")',
            s,
        )
        if n == 0:
            raise SystemExit("build.gradle.kts: sürüm imza satırı bulunamadı")
    kts.write_text(s)
elif groovy.exists():
    s = groovy.read_text()
    s = re.sub(r"compileSdk(Version)?\s*=?\s*flutter\.compileSdkVersion", "compileSdk 37", s)
    if "coreLibraryDesugaringEnabled" not in s:
        s = re.sub(r"compileOptions\s*\{", "compileOptions {\n        coreLibraryDesugaringEnabled true", s, count=1)
        s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    if "checkReleaseBuilds" not in s:
        s = re.sub(r"(\nandroid\s*\{)", r"\1\n    lintOptions {\n        checkReleaseBuilds false\n        abortOnError false\n    }", s, count=1)
    groovy.write_text(s)
else:
    raise SystemExit("android/app/build.gradle(.kts) bulunamadı")

# 2b) Android ana ekran widget'ı
w = root / "tool/android_widget"
main = root / "android/app/src/main"
kt = main / "kotlin/com/tusdefterim/tus_defterim"
kt.mkdir(parents=True, exist_ok=True)
shutil.copy(w / "TusWidgetProvider.kt", kt / "TusWidgetProvider.kt")
for sub, name in [("layout", "tus_widget.xml"), ("drawable", "tus_widget_bg.xml"), ("xml", "tus_widget_info.xml")]:
    (main / "res" / sub).mkdir(parents=True, exist_ok=True)
    shutil.copy(w / name, main / "res" / sub / name)
(main / "res/values").mkdir(parents=True, exist_ok=True)
shutil.copy(w / "strings.xml", main / "res/values/tus_widget_strings.xml")

# 2c) Otomatik yedek kuralları (Google hesabına yedek ve telefondan telefona aktarım)
for name in ["backup_rules.xml", "data_extraction_rules.xml"]:
    shutil.copy(root / "tool/android_res" / name, main / "res/xml" / name)

# 3) iOS izin metinleri
plist = root / "ios/Runner/Info.plist"
if plist.exists():
    s = plist.read_text()
    if "NSCameraUsageDescription" not in s:
        add = (
            "\t<key>NSCameraUsageDescription</key>\n"
            "\t<string>Tabloların fotoğrafını çekip konulara eklemek için.</string>\n"
            "\t<key>NSPhotoLibraryUsageDescription</key>\n"
            "\t<string>Galeriden fotoğraf seçip konulara eklemek için.</string>\n"
        )
        s = s.replace("<dict>\n", "<dict>\n" + add, 1)
        plist.write_text(s)

print("Android/iOS ayarları tamam")
