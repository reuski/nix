# reuski/nix

| [Host](modules/hosts) | Platform       | Role                         |
| --------------------- | -------------- | ---------------------------- |
| `hiisi`               | x86_64-linux   | Niri laptop                  |
| `sampo`               | x86_64-linux   | Plasma gaming desktop        |
| `shodan`              | x86_64-linux   | Web VPS                      |
| `ukko`                | x86_64-linux   | Home server, deploy, backups |
| `abraxas`             | aarch64-darwin | MacBook                      |

- Shell snippets: Bash, from repo root. System switches include Home Manager.
- [Inputs](flake.nix): SSH read access to **both** `reuski/juttu` and `reuski/hevi.live` on the evaluating machine.
- [Maintenance rules](AGENTS.md) · [Host checks](.github/workflows/check.yml) · [Daily input and package updates](.github/workflows/update.yml)

## NixOS install / reinstall

**1. Preflight** — admin machine: `x86_64-linux` builder. Target: NixOS ISO, root SSH.

```sh
HOST=hiisi                         # hiisi | sampo | shodan | ukko
TARGET='root@<installer-ip>'
FLAKE=".#$HOST"
git status --short                 # installing this checkout, including tracked edits
rg -n '/dev/' "modules/hosts/$HOST/_disko.nix"
ssh "$TARGET" 'lsblk -o NAME,SIZE,MODEL,SERIAL,MOUNTPOINTS; ls -l /dev/disk/by-id'
```

- Match **every** Disko device. `sampo`: wipes system, home, projects **and games**. `ukko`: preserve the separate `/srv/media` disk.
- Verify off-host data and key backups. `ukko`: [test a restore](#ukko-backup--restore); restic covers selected service data only.

**2. Stage the host identity** — outside the checkout, on the admin machine.

```sh
umask 077
ROOT=$(mktemp -d)
KEY="$ROOT/etc/ssh/ssh_host_ed25519_key"
install -d -m 0700 "$ROOT/etc/ssh"
```

- **Reinstall:** `install -m 0600 '<saved-ssh_host_ed25519_key>' "$KEY"` then `ssh-keygen -y -f "$KEY" > "$KEY.pub"`.
- **New/lost key:** `ssh-keygen -t ed25519 -N '' -C "$HOST" -f "$KEY"`; back it up encrypted off-host.
- Compare `ssh-to-age -i "$KEY.pub"` with `&<host>` in [.sops.yaml](.sops.yaml). Mismatch → [update recipients](#sops-recipients) first.

**3. Install — choose one. Both methods erase the configured disks.**

**A. nixos-anywhere** (automatic partition, install, reboot):

```sh
nix run github:nix-community/nixos-anywhere -- \
  --flake "$FLAKE" --extra-files "$ROOT" --target-host "$TARGET"
```

**B. Manual ISO** (build locally; ISO store must fit the system closure):

```sh
BUILD=".#nixosConfigurations.$HOST.config.system.build"
SYSTEM=$(nix build --no-link --print-out-paths "$BUILD.toplevel") &&
DISKO=$(nix build --no-link --print-out-paths "$BUILD.destroyFormatMount") &&
nix copy --to "ssh://$TARGET" "$DISKO" "$SYSTEM"
```

```sh
# Confirm the displayed disks at the Disko prompt. Stop on any failure.
ssh -t "$TARGET" "$DISKO/bin/disko-destroy-format-mount" &&
ssh "$TARGET" 'install -d -m 0700 /mnt/etc/ssh' &&
scp -p "$KEY" "$KEY.pub" "$TARGET:/mnt/etc/ssh/" &&
ssh "$TARGET" "nixos-install --system '$SYSTEM' --no-root-passwd --no-channel-copy" &&
ssh "$TARGET" reboot
```

**4. After boot** — match the SSH fingerprint to `ssh-keygen -lf "$KEY.pub"`. Remove the staged key after verifying its backup. On target:

```sh
hostnamectl --static
systemctl --failed
sudo ls /run/secrets
```

## abraxas install / reinstall

1. Admin machine: reuse the saved abraxas `keys.txt`. New/lost key only: `age-keygen -o keys.txt` outside Git; back it up encrypted.
2. Match `age-keygen -y keys.txt` to `&abraxas` in `.sops.yaml`; [update recipients](#sops-recipients) if changed. Transfer the key securely to the Mac.
3. Mac (`reuski`): `xcode-select --install`; wait for completion. If Nix is absent:

```sh
curl -fsSL https://nixos.org/nix/install | sh -s -- --daemon
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

4. Install the identity. Build the updated checkout as the SSH-authorized user; activate as root:

```sh
AGE_KEY="$HOME/Library/Application Support/sops/age/keys.txt"
install -d -m 0700 "$(dirname "$AGE_KEY")"
install -m 0600 '<received-key-file>' "$AGE_KEY"
SYSTEM=$(nix --extra-experimental-features 'nix-command flakes' build \
  --no-link --print-out-paths .#darwinConfigurations.abraxas.system) &&
sudo nix-env -p /nix/var/nix/profiles/system --set "$SYSTEM" &&
sudo "$SYSTEM/sw/bin/darwin-rebuild" activate
```

5. Verify as `reuski`: `test -r "$HOME/.config/sops-nix/secrets/ssh/id_ed25519"`.

## SOPS recipients

1. On an authorized admin machine: replace the host's **public** age recipient in `.sops.yaml`; keep each file's recipient scope.
2. Rekey and check (no plaintext export):

```sh
(for file in secrets/*.yaml; do sops updatekeys --yes "$file" || exit 1; done) &&
  python3 .github/scripts/check-sops-recipients.py
git diff --stat -- .sops.yaml secrets/
```

3. Commit `.sops.yaml` and the changed ciphertext together. Push before installing from GitHub; use the updated checkout for local installs.

Edit a secret: `sops secrets/env.yaml`.

## ukko backup / restore

[Paths and exclusions](modules/hosts/ukko/_services.nix) · [Timers and retention](modules/nixos/backup.nix) · `rclone:filen:nixbackup/ukko`

**Inspect / run** (on `ukko`):

```sh
systemctl list-timers 'restic-backups-ukko*'
sudo systemctl start restic-backups-ukko.service         # backup + retention + check
sudo systemctl start restic-backups-ukko-check.service   # optional full data read
journalctl -u restic-backups-ukko.service -u restic-backups-ukko-check.service -n 80
sudo restic-ukko snapshots --group-by host
sudo restic-ukko stats --mode raw-data
sudo restic-ukko forget --group-by host --dry-run \
  --keep-within 1d --keep-daily 7 --keep-weekly 4 --keep-monthly 3
```

**Optional Filen trash cleanup** (permanent; confirm remote and recovery needs first):

```sh
sudo nix shell nixpkgs#rclone -c rclone --config /run/secrets/backup/rclone-conf cleanup filen:
```

**Restore / test** (never restore directly over live data):

1. Select the snapshot by ID and inspect its contents. Check free space on the staging filesystem.

```sh
SNAP='<snapshot-id>'
sudo restic-ukko ls "$SNAP"
df -h /var/tmp
```

2. Pause timers. Wait for **both services** to be inactive; stopping timers does not stop running jobs.

```sh
sudo systemctl stop restic-backups-ukko.timer restic-backups-ukko-check.timer
systemctl show restic-backups-ukko{,-check}.service -p Id -p ActiveState -p SubState
```

3. Restore to a private directory and verify:

```sh
RESTORE=$(sudo mktemp -d /var/tmp/ukko-restore.XXXXXX) &&
sudo restic-ukko restore "$SNAP" --target "$RESTORE" --verify &&
sudo ls -la "$RESTORE/var"
```

4. Recovery only: stop affected writers → move current data aside → copy back service files with ownership intact → restart and test. Linkding: `backup.sqlite3` → `db.sqlite3`, plus matching assets and `secretkey.txt`.
5. Recovery **or drill**: restart timers; remove staged data when done.

```sh
sudo systemctl start restic-backups-ukko.timer restic-backups-ukko-check.timer
systemctl list-timers 'restic-backups-ukko*'
```

## Validate

```sh
nix fmt .
git diff --check
python3 .github/scripts/check-private-imports.py
python3 .github/scripts/check-sops-recipients.py
nix flake check --no-build --all-systems
```

Build the affected host (on a matching builder):

```sh
nix build --no-link -L .#checks.x86_64-linux.nixos-hiisi       # replace hiisi as needed
nix build --no-link -L .#checks.aarch64-darwin.darwin-abraxas
```

## Switch / service notes

```sh
sudo nixos-rebuild switch --flake .#hiisi          # local checkout; replace host
sudo darwin-rebuild switch --flake .#abraxas       # on the Mac
# For published main: use --flake 'github:reuski/nix/main#<host>' --refresh
```

| Task                         | Command / reference                                                                                                                                                                             |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ukko deploy + cache status   | `ssh root@ukko systemctl status deploy atticd attic-cache`                                                                                                                                      |
| Deploy now / inspect         | `ssh root@ukko systemctl start deploy` · `ssh root@ukko journalctl -u deploy -n 80 --no-pager`                                                                                                  |
| AdGuard UI                   | `ssh -N -L 13000:127.0.0.1:3000 reuski@home.reuski.dev` → `http://127.0.0.1:13000`                                                                                                              |
| shodan tailnet / web restart | `sudo tailscale up` · `sudo systemctl restart web-beebud web-wahuu-games caddy`                                                                                                                 |
| sampo ComfyUI                | `sudo systemctl start comfyui` → `http://localhost:8188` · `sudo systemctl stop comfyui`                                                                                                        |
| ComfyUI models / outputs     | `sudo install -o comfyui -g comfyui -Dm644 ./model.safetensors /var/lib/comfyui/models/checkpoints/model.safetensors` · `~/pictures/ComfyUI/` · [node config](modules/hosts/sampo/_comfyui.nix) |
