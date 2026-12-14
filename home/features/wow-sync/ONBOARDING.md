# Onboarding another PC

This guide adds a new Linux PC (for example `tachyon`) to the WoW Forever sync.
It assumes PC 1 (`hyperion`) already works and the homelab hub is running.
The homelab side is the Syncthing app in the homelab repo (`clusters/homelab/apps/syncthing/`).

## What you get

`wowsync` on the new PC switches Tailscale to the homelab tailnet, pulls the `WTF` folder (settings and addon saved variables) from the hub, prints which files were received or sent, and switches Tailscale back.
It also prints which addons the other PCs have that this PC lacks.
Addon code itself is not synced. You install missing addons in WowUp.

## Prerequisites

- WoW Forever is installed and has been started at least once, so `<_forever_>/WTF` exists.
- Tailscale is installed and the system `tailscaled` is running.
- The dotfiles repo (`~/.config/nix-dotfiles`) is cloned and the host has a home-manager config.
- The homelab Syncthing is reachable at `https://syncthing.ts.kevin-rudde.de` from the homelab tailnet.
- You have the homelab Syncthing device ID (homelab GUI, Actions, Show ID).

The module assumes these paths. If either differs on the new PC, change it before continuing:

- WoW Forever at `~/Faugus/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_`. Override with `wowSync.wowDir` in the host's home config.
- WowUp as a Flatpak, with data in `~/.var/app/io.wowup.WowUp/config/WowUpCf`. This path is hardcoded in `home/features/wow-sync/addons-lock.py`.

## 1. Install the module

In the dotfiles repo:

1. Import `./features/wow-sync` in `home/<host>.nix`.
2. Make sure the tailscale operator is set to your user. On `tachyon` and `hyperion`, `scripts/rebuild-system.sh` handles it through `apply-system-state.sh`. On another host, run `sudo tailscale set --operator=$USER` once.
3. Commit and push, then on the new PC run `git pull` and `scripts/rebuild-system.sh`.

This installs the `wowsync` fish function, the `wow-syncthing` user service, `wow-addons-lock`, and `WTF/.stignore`, which excludes `Config.wtf` so graphics and locale settings stay per device.

Check: `type wowsync` prints a function, and `<_forever_>/WTF/.stignore` exists.

## 2. Add the homelab tailnet profile

`tailscale switch` only works for profiles the PC already knows.

```
tailscale login
```

Sign in with `kevin.rudde1999@gmail.com`, then confirm with `tailscale switch --list` that the account appears.

## 3. Prepare the WTF folder

Close WoW first. The new PC must start from an empty `WTF` so the hub's files do not merge with old local ones.
Keep `Config.wtf` and `.stignore`, and keep a backup:

```
cd "<_forever_>"
cp -a WTF WTF.bak
find WTF -mindepth 1 -maxdepth 1 ! -name Config.wtf ! -name .stignore -exec rm -rf {} +
```

## 4. Pair with the hub

Start the local Syncthing by hand for this first time:

```
tailscale switch kevin.rudde1999@gmail.com
systemctl --user start wow-syncthing.service
```

Then:

1. Open `http://127.0.0.1:8384` and set a GUI user and password.
2. Add Remote Device with the homelab device ID. On its Advanced tab, set Addresses to `tcp://100.108.173.118:22000`, not `dynamic`.
3. Open `https://syncthing.ts.kevin-rudde.de` and accept the new PC when the device request appears.
4. In the homelab GUI, edit folder `wow-wtf` and share it with the new PC.
5. In the new PC's GUI, accept the folder offer. Set the path to `<_forever_>/WTF` and keep the folder type Send & Receive.
6. Wait until the folder shows Up to Date on both sides.

Finish by stopping the service and switching back to your work account:

```
systemctl --user stop wow-syncthing.service
tailscale switch --list
tailscale switch <work account id>
```

## 5. Use it

With WoW closed, run:

```
wowsync
```

Expected output ends with `In sync.`, a list of `received` and `sent` files (or `No file changes.`), and the addon comparison.
Run it after you quit WoW on one PC and before you start WoW on the other.

Install any addon marked `MISSING` in WowUp with Install from URL, using the CurseForge URL from the output.
`EXTRA` means this PC has an addon the other PC lacks, and `VERSION old -> new` means the versions differ.

## Troubleshooting

| Symptom | Likely cause and fix |
| --- | --- |
| `WoW is running. Quit it first` | Quit the game. Addons write saved variables on logout. |
| `Cannot determine the active tailscale account` | Run `tailscale switch --list`. One entry must be marked with `*`. |
| `tailscale switch` is denied | The tailscale operator is not set. Run `sudo tailscale set --operator=$USER`. |
| `Hub 100.108.173.118:22000 not reachable` | The tunnel did not come up. Run `tailscale switch kevin.rudde1999@gmail.com` and `tailscale up`, and complete a browser login if one is offered. |
| `Sync did not finish` | Start `wow-syncthing.service` by hand and inspect the GUI at `http://127.0.0.1:8384` for errors or conflicts. |
| `*.sync-conflict-*` files in `WTF` | Both PCs changed the same file. Keep the newer one and delete the other. |
| `Addon list export failed` | WowUp or WoW is not at the expected path. See the prerequisites. |

To undo a bad sync, restore the file from `.stversions` on the homelab volume (30 day staggered history).
