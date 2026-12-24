"""Patches the generated Android project: permissions, minSdk 23, app name, icons, launch screen."""
import re, glob, shutil, sys, os

man = 'android/app/src/main/AndroidManifest.xml'
s = open(man, encoding='utf-8').read()
add = '''    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <queries>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="mailto"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="geo"/></intent>
    </queries>
'''
if 'ACCESS_FINE_LOCATION' not in s:
    if '<application' not in s:
        sys.exit('ERROR: <application> not found in AndroidManifest.xml')
    s = s.replace('<application', add + '    <application', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="My Own Cab"', s, count=1)
open(man, 'w', encoding='utf-8').write(s)

# minSdk 23 (needed by firebase_auth) + core library desugaring (needed by notifications)
ok = False
for f in glob.glob('android/app/build.gradle*'):
    t = open(f, encoding='utf-8').read()
    kts = f.endswith('.kts')
    line = 'minSdk = 23' if kts else 'minSdkVersion 23'
    n, c = re.subn(r'minSdk(Version)?[ \t]*=?[ \t]*[^\n]+', line, t, count=1)
    if c == 0:
        n, c = re.subn(r'defaultConfig\s*\{', lambda m: m.group(0) + '\n        ' + line, n, count=1)
    if c == 0:
        sys.exit('ERROR: could not set minSdk in ' + f)
    if 'coreLibraryDesugaring' not in n:
        en = 'isCoreLibraryDesugaringEnabled = true' if kts else 'coreLibraryDesugaringEnabled true'
        n, c2 = re.subn(r'compileOptions\s*\{', lambda m: m.group(0) + '\n        ' + en, n, count=1)
        if c2 == 0:
            sys.exit('ERROR: compileOptions block not found in ' + f)
        dep = 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if kts else "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
        n += '\ndependencies {\n    ' + dep + '\n}\n'
    open(f, 'w', encoding='utf-8').write(n)
    ok = True
if not ok:
    sys.exit('ERROR: android/app/build.gradle(.kts) not found')

# icons (light/dark adaptive + themed monochrome), launch background
src = 'branding/android_res'
dst = 'android/app/src/main/res'
shutil.copytree(src, dst, dirs_exist_ok=True)
print('Android project patched OK')

# Disable crashing Android Lint detector tasks during APK build
for f in glob.glob('android/app/build.gradle*'):
    if f.endswith('.kts'):
        block = '''

// Workaround for Android Lint detector crash
tasks.configureEach { task ->
    if (task.name.startsWith("lint", ignoreCase = true)) {
        task.enabled = false
    }
}
'''
    else:
        block = '''

// Workaround for Android Lint detector crash
tasks.configureEach { task ->
    if (task.name.toLowerCase().contains("lint")) {
        task.enabled = false
    }
}
'''
    with open(f, 'a', encoding='utf-8') as out:
        out.write(block)

print("Android Lint crash workaround added")

# Add Google-hosted Maven Central mirror to avoid HTTP 429 rate limits
settings = 'android/settings.gradle.kts'

if os.path.exists(settings):
    with open(settings, 'r', encoding='utf-8') as f:
        content = f.read()

    mirror = 'maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2") }'

    if mirror not in content:
        content = re.sub(
            r'repositories\s*\{',
            lambda m: m.group(0) + '\n        ' + mirror,
            content
        )

        with open(settings, 'w', encoding='utf-8') as f:
            f.write(content)

    print("Maven Central mirror configured")
else:
    print("WARNING: settings.gradle.kts not found")
