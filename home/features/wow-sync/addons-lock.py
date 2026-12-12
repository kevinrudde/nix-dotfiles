#!/usr/bin/env python3
"""Share the WowUp addon list of the WoW Forever installation between hosts.

wow-addons-lock export   write this host's list to WTF/addons-lock/<host>.json
wow-addons-lock diff     compare this host's list with every other host's file

The files live in the synced WTF folder, so Syncthing carries them.
"""
import json
import os
import socket
import sys

WOWUP_DIR = os.path.expanduser("~/.var/app/io.wowup.WowUp/config/WowUpCf")
INSTALL_SUFFIX = "_forever_/Wow.exe"
HOST = socket.gethostname()


def load_forever():
    with open(f"{WOWUP_DIR}/preferences.json") as f:
        installs = json.load(f)["wow_installations"]
    forever = [i for i in installs if i["location"].endswith(INSTALL_SUFFIX)]
    install_ids = {i["id"] for i in forever}
    lock_dir = os.path.join(os.path.dirname(forever[0]["location"]), "WTF", "addons-lock")
    with open(f"{WOWUP_DIR}/addons.json") as f:
        addons = json.load(f)
    local = {
        a["externalId"]: {
            "name": a["name"],
            "provider": a["providerName"],
            "version": a["installedVersion"],
            "url": a["externalUrl"],
        }
        for a in addons.values()
        if a["installationId"] in install_ids
    }
    return local, lock_dir


def export(local, lock_dir):
    os.makedirs(lock_dir, exist_ok=True)
    with open(os.path.join(lock_dir, f"{HOST}.json"), "w") as f:
        json.dump(local, f, indent=2, sort_keys=True)
        f.write("\n")


def diff(local, lock_dir):
    others = sorted(n for n in os.listdir(lock_dir) if n.endswith(".json") and n != f"{HOST}.json")
    if not others:
        print("No other host has exported an addon list yet.")
    for name in others:
        with open(os.path.join(lock_dir, name)) as f:
            wanted = json.load(f)
        lines = []
        for key in sorted(set(wanted) - set(local)):
            lines.append(f"  MISSING  {wanted[key]['name']}  {wanted[key]['url']}")
        for key in sorted(set(local) - set(wanted)):
            lines.append(f"  EXTRA    {local[key]['name']}")
        for key in sorted(set(wanted) & set(local)):
            if wanted[key]["version"] != local[key]["version"]:
                lines.append(f"  VERSION  {local[key]['name']}  {local[key]['version']} -> {wanted[key]['version']}")
        print(f"vs {name[:-5]}: " + ("same addons" if not lines else ""))
        print("\n".join(lines))


def main():
    local, lock_dir = load_forever()
    if sys.argv[1] == "export":
        export(local, lock_dir)
    elif sys.argv[1] == "diff":
        diff(local, lock_dir)
    else:
        sys.exit(__doc__)


main()
