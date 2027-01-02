"""Passt das Android-Projekt der Server-App an. Aufruf im Ordner server_app."""
import pathlib
import re
import shutil
import sys

import background_service

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
text = manifest.read_text()
text, count = re.subn(r"(\n\s*<application)",
                      '\n    <uses-permission android:name="android.permission.INTERNET"/>' + r"\1",
                      text, count=1)
if count != 1:
    sys.exit("<application> nicht gefunden")
text, count = re.subn(r'android:label="[^"]*"', 'android:label="Vendifind Server"', text, count=1)
if count != 1:
    sys.exit("android:label nicht gefunden")
manifest.write_text(background_service.add(text))

# Gleiches Icon wie die App, aber grüner Grund, damit man beide unterscheiden kann.
res = pathlib.Path("android/app/src/main/res")
shutil.copytree("../ci/icon/res", res, dirs_exist_ok=True)
colors = res / "values/ic_launcher_colors.xml"
colors.write_text(colors.read_text().replace("#121212", "#1F5C54"))
