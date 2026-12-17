#!/usr/bin/env python3
"""Apply app identity and permissions to fresh stable Flutter native templates."""
import argparse
import os
import pathlib
import plistlib
import re
import shutil
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[1]
ANDROID_NS = 'http://schemas.android.com/apk/res/android'
A = '{' + ANDROID_NS + '}'
ET.register_namespace('android', ANDROID_NS)


def configure_android():
    manifest = ROOT / 'android/app/src/main/AndroidManifest.xml'
    tree = ET.parse(manifest)
    root = tree.getroot()
    app = root.find('application')
    if app is None:
        raise RuntimeError('Missing Android application element')
    app.set(A + 'label', 'albumy')
    # Avoid silent automatic cloud backup of only part of a private photo catalog.
    app.set(A + 'allowBackup', 'false')
    app.set(A + 'icon', '@mipmap/ic_launcher')
    permissions = {
        'android.permission.READ_EXTERNAL_STORAGE': {'maxSdkVersion': '32'},
        'android.permission.READ_MEDIA_IMAGES': {},
        # photo_manager's Android 13 compatibility requires declaring both
        # image/video permissions. The app requests RequestType.image only.
        'android.permission.READ_MEDIA_VIDEO': {},
        'android.permission.READ_MEDIA_VISUAL_USER_SELECTED': {},
    }
    for name, attrs in permissions.items():
        existing = next((el for el in root.findall('uses-permission')
                         if el.get(A + 'name') == name), None)
        if existing is None:
            existing = ET.Element('uses-permission', {A + 'name': name})
            root.insert(0, existing)
        for k, v in attrs.items():
            existing.set(A + k, v)
    feature = next((el for el in root.findall('uses-feature')
                    if el.get(A + 'name') == 'android.hardware.camera'), None)
    if feature is None:
        feature = ET.Element('uses-feature', {A + 'name': 'android.hardware.camera',
                                              A + 'required': 'false'})
        root.insert(0, feature)
    ET.indent(tree, space='    ')
    tree.write(manifest, encoding='utf-8', xml_declaration=True)
    kotlin = ROOT / 'android/app/src/main/kotlin/com/tinbrex/albumy/MainActivity.kt'
    kotlin.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / 'platform/android/MainActivity.kt', kotlin)
    shutil.copy2(ROOT / 'platform/android/proguard-rules.pro', ROOT / 'android/app/proguard-rules.pro')
    gradle = ROOT / 'android/app/build.gradle.kts'
    text = gradle.read_text()
    # Pin only the lower bound required by image_picker; keep newer templates.
    text, n = re.subn(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = maxOf(flutter.minSdkVersion, 24)', text)
    if n != 1 and 'minSdk = maxOf(flutter.minSdkVersion, 24)' not in text:
        raise RuntimeError('Unexpected Flutter minSdk template; inspect generated Gradle file.')
    if 'proguard-rules.pro' not in text:
        text, n = re.subn(r'(buildTypes\s*\{\s*release\s*\{)',
            r'\1\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")', text, count=1)
        if n != 1:
            raise RuntimeError('Unable to configure Android release ProGuard rules')
    # Stable signing is optional. Without secrets the Flutter template debug
    # signing produces an APK suitable for initial installation/testing.
    if os.environ.get('ALBUMY_SIGNING') == 'true':
        if 'signingConfigs.create("albumyRelease")' not in text:
            match = re.search(r'android\s*\{', text)
            if not match:
                raise RuntimeError('Android Gradle configuration not found')
            snippet = '''
    signingConfigs.create("albumyRelease") {
        storeFile = file(System.getenv("ALBUMY_KEYSTORE_PATH"))
        storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
        keyAlias = System.getenv("ANDROID_KEY_ALIAS")
        keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
    }
'''
            text = text[:match.end()] + snippet + text[match.end():]
            text, count = re.subn(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
                                   'signingConfig = signingConfigs.getByName("albumyRelease")', text)
            if count != 1:
                raise RuntimeError('Android signing template changed')
    if 'com.tinbrex.albumy' not in text:
        raise RuntimeError('Wrong Android application ID')
    gradle.write_text(text)


def configure_ios():
    plist = ROOT / 'ios/Runner/Info.plist'
    data = plistlib.loads(plist.read_bytes())
    data.update({
        'CFBundleDisplayName': 'albumy',
        'CFBundleName': 'albumy',
        'NSCameraUsageDescription': 'albumy에서 가족사진을 직접 촬영하고 보관하기 위해 카메라를 사용합니다.',
        'NSPhotoLibraryUsageDescription': '가족사진의 원본과 촬영일을 가져와 날짜별 앨범을 만들기 위해 사진 보관함에 접근합니다.',
        'UIFileSharingEnabled': True,
        'LSSupportsOpeningDocumentsInPlace': True,
    })
    plist.write_bytes(plistlib.dumps(data, fmt=plistlib.FMT_XML, sort_keys=False))
    pbx = ROOT / 'ios/Runner.xcodeproj/project.pbxproj'
    s = pbx.read_text()
    # Minimum deployment target: keep template's higher value if present.
    s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = (\d+(?:\.\d+)?);',
               lambda m: 'IPHONEOS_DEPLOYMENT_TARGET = ' + (m[1] if float(m[1]) >= 15 else '15.0') + ';', s)
    if not re.search(r'PRODUCT_BUNDLE_IDENTIFIER = com\.tinbrex\.albumy;', s):
        raise RuntimeError('Wrong iOS bundle identifier')
    if not re.search(r'TARGETED_DEVICE_FAMILY = "?1,2"?;', s):
        raise RuntimeError('iPhone and iPad must be supported')
    pbx.write_text(s)
    podfile = ROOT / 'ios/Podfile'
    if podfile.exists():
        s = podfile.read_text()
        s = re.sub(r'^\s*#?\s*platform :ios, [\'"][^\'"]+[\'"]', "platform :ios, '15.0'", s, count=1, flags=re.M)
        podfile.write_text(s)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--platform', choices=['android', 'ios', 'both'], default='both')
    args = parser.parse_args()
    if args.platform in ('android', 'both'):
        configure_android()
    if args.platform in ('ios', 'both'):
        configure_ios()
    print('Platform identity and permissions configured:', args.platform)
