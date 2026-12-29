"""Vordergrunddienst, damit der eingebaute Server im Hintergrund weiterläuft (flutter_background)."""
import sys

PERMISSIONS = ("FOREGROUND_SERVICE", "FOREGROUND_SERVICE_SPECIAL_USE", "WAKE_LOCK", "POST_NOTIFICATIONS")

SERVICE = """        <service
            android:name="de.julianassmann.flutter_background.IsolateHolderService"
            android:exported="false"
            android:foregroundServiceType="specialUse">
            <property
                android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
                android:value="Lokaler Testserver im eigenen WLAN" />
        </service>
"""


def add(text):
    if "</application>" not in text or "<application" not in text:
        sys.exit("<application> nicht gefunden")
    lines = "".join(
        f'    <uses-permission android:name="android.permission.{name}"/>\n' for name in PERMISSIONS
    )
    text = text.replace("<application", lines.lstrip() + "    <application", 1)
    return text.replace("</application>", SERVICE + "    </application>", 1)
