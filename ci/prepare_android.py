"""Passt das von `flutter create` erzeugte Android-Projekt an."""
import pathlib
import re
import shutil
import sys

import background_service

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
text = manifest.read_text()

permissions = "".join(
    f'    <uses-permission android:name="android.permission.{name}"/>\n'
    for name in ("INTERNET", "ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION")
)
text, count = re.subn(r"(\n\s*<application)", "\n" + permissions.rstrip("\n") + r"\1", text, count=1)
if count != 1:
    sys.exit("<application> nicht gefunden")

text, count = re.subn(r'android:label="[^"]*"', 'android:label="Vendifind"', text, count=1)
if count != 1:
    sys.exit("android:label nicht gefunden")

manifest.write_text(background_service.add(text))

# App-Icon (siehe design/make_icon.py) über das Flutter-Standardicon kopieren.
shutil.copytree("ci/icon/res", "android/app/src/main/res", dirs_exist_ok=True)
