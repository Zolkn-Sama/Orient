#!/usr/bin/env python3
"""Génère la source SideStore / AltStore (JSON) décrivant la dernière version de l'IPA.

Usage : altstore-source.py <ipa> <version> <build> <download_url> <notes> > altstore-source.json
"""
import datetime
import json
import os
import sys

ipa, version, build, download_url, notes = sys.argv[1:6]
repo = os.environ.get("GITHUB_REPOSITORY", "Zolkn-Sama/Orient")
raw = f"https://raw.githubusercontent.com/{repo}/main"

source = {
    "name": "Orient",
    "identifier": "io.github.zolkn-sama.orient",
    "subtitle": "Suivi d'habitudes avec Max",
    "sourceURL": f"https://github.com/{repo}/releases/latest/download/altstore-source.json",
    "website": f"https://github.com/{repo}",
    "iconURL": f"{raw}/Orient/Assets.xcassets/AppIcon.appiconset/icon_ios_1024.png",
    "tintColor": "34C759",
    "apps": [
        {
            "name": "Orient",
            "bundleIdentifier": "Zolkn-sama.Orient",
            "developerName": "Zolkn-Sama",
            "subtitle": "Habitudes, séries, gels et Max l'ourson",
            "localizedDescription": (
                "Suis tes habitudes au quotidien : rappels écrits par Max, séries avec flammes, "
                "gels automatiques, niveaux, check d'humeur et widgets (écran d'accueil et écran verrouillé)."
            ),
            "iconURL": f"{raw}/Orient/Assets.xcassets/AppIcon.appiconset/icon_ios_1024.png",
            "tintColor": "34C759",
            "category": "lifestyle",
            "screenshots": [],
            "versions": [
                {
                    "version": version,
                    "buildVersion": build,
                    "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
                    "localizedDescription": notes,
                    "downloadURL": download_url,
                    "size": os.path.getsize(ipa),
                    "minOSVersion": "17.0",
                }
            ],
            "appPermissions": {
                "entitlements": ["com.apple.security.application-groups"],
                "privacy": {},
            },
        }
    ],
    "news": [],
}
json.dump(source, sys.stdout, ensure_ascii=False, indent=2)
