# reuski/nix

## Switch

- NixOS: `sudo nixos-rebuild switch --flake ".#$(hostname -s)"`
- Mac: `sudo darwin-rebuild switch --flake .#abraxas`

Published: `--refresh --flake 'github:reuski/nix/main#<host>'`. [Daily updates](.github/workflows/update-lock.yml) · [CI](.github/workflows/ci.yml)

## Boot recovery · hiisi, sampo, ukko

- Inspect entries: `sudo bootctl list`. After boot: `systemctl status boot-complete.target systemd-bless-boot.service`.
- After three attempts without reaching boot completion, the next boot prefers another available generation. A hung machine still needs a reset.
- Manual recovery: select a working generation in the boot menu. To make the booted generation the default: `sudo /run/booted-system/bin/switch-to-configuration boot`. Fix `main` before the next upgrade.

## NixOS install / reinstall

`hiisi` / `sampo` / `shodan` / `ukko` · `x86_64-linux` builder · NixOS ISO with root SSH.

**Both methods erase the configured disks.** Verify off-host backups and match every device.

```sh
HOST=hiisi
TARGET='root@<installer-ip>'
FLAKE=".#$HOST"
git status --short
rg -n '/dev/' "modules/hosts/$HOST/_disko.nix"
ssh "$TARGET" 'lsblk -o NAME,SIZE,MODEL,SERIAL,MOUNTPOINTS; ls -l /dev/disk/by-id'
```

- `sampo`: wipes system, home, projects and games.
- `ukko`: preserve the separate `/srv/media` disk. [Test restore](#ukko-backup--restore) first; restic covers selected service data only.

Stage host SSH key outside checkout:

```sh
umask 077
ROOT=$(mktemp -d) && install -d -m 0700 "$ROOT/etc/ssh"
KEY="${ROOT:?}/etc/ssh/ssh_host_ed25519_key"
```

- Reinstall: `install -m 0600 '<saved-ssh_host_ed25519_key>' "$KEY" && ssh-keygen -y -f "$KEY" > "$KEY.pub"`.
- New/lost: `ssh-keygen -t ed25519 -N '' -C "$HOST" -f "$KEY"`; back up encrypted off-host.
- `ssh-to-age -i "$KEY.pub"` must match `&<host>` in [.sops.yaml](.sops.yaml); else [update recipients](#sops-recipients) first.

### nixos-anywhere

```sh
nix run github:nix-community/nixos-anywhere -- \
  --flake "$FLAKE" --extra-files "$ROOT" --target-host "$TARGET"
```

### Manual ISO

```sh
BUILD=".#nixosConfigurations.$HOST.config.system.build"
SYSTEM=$(nix build --no-link --print-out-paths "$BUILD.toplevel") &&
DISKO=$(nix build --no-link --print-out-paths "$BUILD.destroyFormatMount") &&
nix copy --to "ssh://$TARGET" "$DISKO" "$SYSTEM" &&
ssh -t "$TARGET" "$DISKO/bin/disko-destroy-format-mount" &&
ssh "$TARGET" 'install -d -m 0700 /mnt/etc/ssh' &&
scp -p "$KEY" "$KEY.pub" "$TARGET:/mnt/etc/ssh/" &&
ssh "$TARGET" "nixos-install --system '$SYSTEM' --no-root-passwd --no-channel-copy" &&
ssh "$TARGET" reboot
```

After either install: match the SSH fingerprint to `ssh-keygen -lf "$KEY.pub"`. Verify the backup before removing staged keys. On target: `hostnamectl --static`, `systemctl --failed`, `sudo ls /run/secrets`.

## abraxas install / reinstall

1. Reuse saved `keys.txt`; new/lost only: `age-keygen -o keys.txt` outside Git; back up encrypted off-host.
2. `age-keygen -y keys.txt` must match `&abraxas` in `.sops.yaml`; else [update recipients](#sops-recipients) first. Transfer securely to Mac.
3. On Mac as `reuski`: `xcode-select --install`; wait. If Nix absent:

```sh
curl -fsSL https://nixos.org/nix/install | sh -s -- --daemon
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

4. Build as SSH-authorized user; activate as root:

```sh
AGE_KEY="$HOME/Library/Application Support/sops/age/keys.txt"
install -d -m 0700 "$(dirname "$AGE_KEY")" &&
install -m 0600 '<received-key-file>' "$AGE_KEY" &&
SYSTEM=$(nix --extra-experimental-features 'nix-command flakes' build --no-link --print-out-paths .#darwinConfigurations.abraxas.system) &&
sudo nix-env -p /nix/var/nix/profiles/system --set "$SYSTEM" &&
sudo "$SYSTEM/sw/bin/darwin-rebuild" activate
```

5. Verify: `test -r "$HOME/.config/sops-nix/secrets/ssh/id_ed25519"`.

## SOPS recipients

Edit: `sops secrets/env.yaml` on `abraxas`, `hiisi` or `sampo`.

Replace only the host’s public recipient in `.sops.yaml`. Keep `*admin`.

```sh
(for file in secrets/*.yaml; do sops updatekeys --yes "$file" || exit 1; done) &&
python3 .github/scripts/check-sops-recipients.py
git diff --stat -- .sops.yaml secrets/
```

Commit `.sops.yaml` and ciphertext together. Use the updated checkout or push before installing from GitHub.

## ukko backup / restore

[Paths and exclusions](modules/hosts/ukko/_services.nix) · [Timers and retention](modules/nixos/backup.nix) · `rclone:filen:nixbackup/ukko`

On `ukko` (`-check` reads all data):

```sh
systemctl list-timers 'restic-backups-ukko*'
sudo systemctl start restic-backups-ukko.service
sudo systemctl start restic-backups-ukko-check.service
journalctl -u restic-backups-ukko.service -u restic-backups-ukko-check.service -n 80
sudo restic-ukko snapshots --group-by host
sudo restic-ukko stats --mode raw-data
sudo restic-ukko forget --group-by host --dry-run \
  --keep-within 1d --keep-daily 7 --keep-weekly 4 --keep-monthly 3
```

### Restore or drill

Never restore over live data. Check snapshot and space:

```sh
SNAP='<snapshot-id>'
sudo restic-ukko ls "$SNAP"
df -h /var/tmp
```

Pause timers. Wait for both jobs to finish:

```sh
sudo systemctl stop restic-backups-ukko.timer restic-backups-ukko-check.timer
systemctl show restic-backups-ukko{,-check}.service -p Id -p ActiveState -p SubState
```

Stage and verify:

```sh
RESTORE=$(sudo mktemp -d /var/tmp/ukko-restore.XXXXXX) &&
sudo restic-ukko restore "$SNAP" --target "$RESTORE" --verify &&
sudo ls -la "$RESTORE/var"
```

Recovery only: stop writers → move live data aside → copy back with ownership → restart and test. Linkding: `backup.sqlite3` → `db.sqlite3`, plus `assets` and `secretkey.txt`.

After recovery or drill, restart timers and remove staged data.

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

On matching builders:

```sh
nix build --no-link -L .#checks.x86_64-linux.nixos-sampo
nix build --no-link -L .#checks.aarch64-darwin.darwin-abraxas
```

## Web deployment

The [updater](.github/workflows/update-lock.yml) refreshes the public site revisions and npm hashes in `modules/packages/web.nix` and the private Juttu and hevi.live inputs in `flake.lock`. Review the changes and the `nixos (shodan)` build before merging. CI uses read-only deploy keys. Only builds on `main` upload to public Cachix. Treat app code in those closures as public; never embed deployment credentials.

At 02:00 local time, ukko resolves `main` once, builds Shodan, then switches it over SSH. GitHub never needs a host login or a SOPS decryption key. Ukko uses its own read-only GitHub keys. Shodan loads service credentials at runtime from `secrets/shodan.yaml`; the hevi.live decision key is only for the sync timer.

## Operations

| Task                            | Command / reference                                                                               |
| ------------------------------- | ------------------------------------------------------------------------------------------------- |
| ukko deploy + cache status      | `ssh root@ukko systemctl status deploy atticd attic-cache`                                        |
| Deploy now / inspect            | `ssh root@ukko systemctl start deploy` · `ssh root@ukko journalctl -u deploy -n 80 --no-pager`    |
| AdGuard UI                      | `ssh -N -L 13000:127.0.0.1:3000 reuski@home.reuski.dev` → `http://127.0.0.1:13000`                |
| shodan tailnet / web restart    | `sudo tailscale up` · `sudo systemctl restart web-beebud web-wahuu-games caddy`                   |
| sampo image generation          | `sd-cli --list-devices` · `sd-cli -m ./model.safetensors -p 'A lakeside cabin' -o ./image.png`    |
| sampo image server              | `sd-server -m ./model.safetensors` → `http://127.0.0.1:1234`                                      |
| llama / pi (sampo, abraxas)     | `llama-server` → `http://127.0.0.1:9931` · `pi`                                                   |
| Filen trash cleanup (permanent) | `sudo nix shell nixpkgs#rclone -c rclone --config /run/secrets/backup/rclone-conf cleanup filen:` |
