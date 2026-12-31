# reuski/nix

## Switch

| Target | Command |
| --- | --- |
| NixOS | `sudo nixos-rebuild switch --flake ".#$(hostname -s)"` |
| macOS | `sudo darwin-rebuild switch --flake .#abraxas` |
| GitHub flags | `--refresh --flake 'github:reuski/nix/main#<host>'` |

## Validate

```sh
nix fmt .
git diff --check
python3 .github/scripts/check-private-imports.py
nix develop --no-update-lock-file --command python3 .github/scripts/check-sops-recipients.py
nix flake check --no-build --all-systems --no-update-lock-file
```

| Builder | Check |
| --- | --- |
| macOS | `nix build --no-link -L .#checks.aarch64-darwin.darwin-abraxas` |
| Linux | `nix build --no-link -L .#checks.x86_64-linux.nixos-sampo` |

Linux hosts via Ukko (from Abraxas)

```bash
nix build --no-link --store ssh-ng://reuski@ukko --eval-store auto --max-jobs 1 --cores 4 \
  --print-out-paths .#checks.x86_64-linux.nixos-{ukko,shodan,sampo,hiisi}
```

## Operations

- Review [daily updates](.github/workflows/update-lock.yml), [web packages](modules/packages/web.nix), `flake.lock` and [Shodan CI](.github/workflows/ci.yml).
- Read-only deploy keys. Public Cachix uploads from `main`.
- At 02:00 Ukko deploys Shodan over SSH, then caches Sampo and Hiisi.

| Task | Command |
| --- | --- |
| Ukko status | `ssh reuski@ukko systemctl status deploy.timer atticd` |
| Cache log | `ssh reuski@ukko journalctl -b -u attic-cache -n 10` |
| Deploy now | `ssh reuski@ukko sudo systemctl start deploy` |
| Deploy log | `ssh reuski@ukko sudo journalctl -u deploy -n 80` |
| [AdGuard](http://127.0.0.1:13000) | `ssh -N -L 13000:127.0.0.1:3000 reuski@ukko` |
| Shodan tailnet | `sudo tailscale up` |
| Shodan web | `sudo systemctl restart web-beebud web-wahuu-games caddy` |
| Sampo devices | `sd-cli --list-devices` |
| Sampo image | `sd-cli -m ./model.safetensors -p 'A lakeside cabin' -o ./image.png` |
| Sampo [image server](http://127.0.0.1:1234) | `sd-server -m ./model.safetensors` |
| [Llama](http://127.0.0.1:9931) (Sampo, Abraxas) | `llama-server` |
| Pi (all workstations) | `pi` |
| Ukko Filen trash (**permanent**) | `sudo nix shell nixpkgs#rclone -c rclone --config /run/secrets/backup/rclone-conf cleanup filen:` |

## Boot recovery (hiisi, sampo, ukko)

- `sudo bootctl list`, `systemctl status boot-complete.target systemd-bless-boot.service`
- Fallback after three failed boots. Reset hangs manually.
- Boot a working generation, then `sudo /run/booted-system/bin/switch-to-configuration boot`. Fix `main` before upgrading.

## Install

- Restore keys outside Git. Generate only for new or lost keys. Back up encrypted off-host.
- Check [.sops.yaml](.sops.yaml) first. [Rekey](#sops-recipients) on mismatch.

### NixOS

`hiisi`, `sampo`, `shodan`, `ukko`. `x86_64-linux` builder, NixOS ISO with root SSH.

**Both methods erase configured disks.** Verify device IDs and off-host backups.

- Sampo wipes system, home, projects and games.
- Ukko backs up selected services only. [Test restore](#restore). Preserve the separate `/srv/media` disk.

```sh
HOST=hiisi
TARGET='root@<installer-ip>'
git status --short
rg -n '/dev/' "modules/hosts/$HOST/_disko.nix"
ssh "$TARGET" 'lsblk -o NAME,SIZE,MODEL,SERIAL,MOUNTPOINTS; ls -l /dev/disk/by-id'

umask 077
ROOT=$(mktemp -d) && install -d -m 0700 "$ROOT/etc/ssh"
KEY="${ROOT:?}/etc/ssh/ssh_host_ed25519_key"
```

| SSH host key | Command |
| --- | --- |
| Restore | `install -m 0600 '<saved-ssh_host_ed25519_key>' "$KEY" && ssh-keygen -y -f "$KEY" > "$KEY.pub"` |
| Generate | `ssh-keygen -t ed25519 -N '' -C "$HOST" -f "$KEY"` |
| Check `&<host>` | `ssh-to-age -i "$KEY.pub"` |

For a new Shodan key, update [Ukko's known host](modules/hosts/ukko/_network.nix) from `"$KEY.pub"`.

#### nixos-anywhere

```sh
nix run github:nix-community/nixos-anywhere -- \
  --flake ".#$HOST" --extra-files "$ROOT" --target-host "$TARGET"
```

#### Manual ISO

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

#### Verify

- Match the SSH fingerprint to `ssh-keygen -lf "$KEY.pub"`. Verify backups before deleting staged keys.
- On the target run `hostnamectl --static`, `systemctl --failed` and `sudo ls /run/secrets`.

### Abraxas

- Restore `keys.txt` or run `age-keygen -o keys.txt`. Match `age-keygen -y keys.txt` to `&abraxas`.
- Transfer securely. As `reuski`, run `xcode-select --install` and wait.

Install Nix if missing.

```sh
curl -fsSL https://nixos.org/nix/install | sh -s -- --daemon
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

Build as `reuski` with GitHub access.

```sh
AGE_KEY="$HOME/Library/Application Support/sops/age/keys.txt"
install -d -m 0700 "$(dirname "$AGE_KEY")" &&
install -m 0600 '<received-key-file>' "$AGE_KEY" &&
SYSTEM=$(nix --extra-experimental-features 'nix-command flakes' build --no-link --print-out-paths .#darwinConfigurations.abraxas.system) &&
sudo nix-env -p /nix/var/nix/profiles/system --set "$SYSTEM" &&
sudo "$SYSTEM/sw/bin/darwin-rebuild" activate &&
test -r "$HOME/.config/sops-nix/secrets/ssh/id_ed25519"
```

## SOPS recipients

- `sops edit secrets/env.yaml` on Abraxas, Hiisi or Sampo. Fish exports `KEY=value` to child processes.
- `sops edit secrets/shodan.yaml` for hevi.live's decision key (sync only).
- Keep `*admin` in [.sops.yaml](.sops.yaml). Back up the shared age key encrypted off-host.

```sh
(for file in secrets/*.yaml; do sops updatekeys --yes "$file" || exit 1; done) &&
git diff --stat -- .sops.yaml secrets/
```

- After removal, `sops rotate -i 'secrets/<affected>.yaml'` per affected file.
- After compromise, replace the admin key and rotate exposed credentials. Git retains old ciphertext.
- [Validate](#validate), commit rules and ciphertext together, install that revision.

## Ukko backups

- `rclone:filen:nixbackup/ukko`: [selected service state and Calibre books](modules/hosts/ukko/_services.nix), not the rest of `/srv/media`.
- [Every four hours](modules/nixos/backup.nix): back up, prune and check. Sunday's `-check` reads all data.
- Check snapshot paths and export times. Missing inputs can produce a successful partial backup.

```bash
systemctl list-timers 'restic-backups-ukko*'
journalctl -u restic-backups-ukko.service -u restic-backups-ukko-check.service -u backup-vaultwarden.service -n 80
findmnt --mountpoint /srv/media
sudo stat /srv/media/books/metadata.db /var/backup/vaultwarden/db.sqlite3
sudo restic-ukko snapshots --group-by host
sudo restic-ukko stats --mode raw-data
sudo restic-ukko forget --group-by host --dry-run \
  --keep-within 1d --keep-daily 7 --keep-weekly 4 --keep-monthly 3
```

| Manual run | Command |
| --- | --- |
| Backup, prune and check | `sudo systemctl start restic-backups-ukko.service` |
| Verify all repository data | `sudo systemctl start restic-backups-ukko-check.service` |

### Restore

**Never restore over live data.** On a replacement host, keep backup timers disabled until recovery is complete.

```bash
SNAP='<snapshot-id>'
sudo restic-ukko ls --long "$SNAP"
df -h /var/tmp
```

For recovery, pause timers and wait for both jobs to finish. Skip this step for a staged drill between runs.

```bash
sudo systemctl stop restic-backups-ukko{,-check}.timer
systemctl show restic-backups-ukko{,-check}.service -p Id -p ActiveState -p SubState
```

For a Linkding-only drill, add `--include /var/lib/linkding` to `restore`.

```sh
RESTORE=$(sudo mktemp -d /var/tmp/ukko-restore.XXXXXX) &&
sudo restic-ukko restore "${SNAP:?}" --target "$RESTORE" --verify &&
sudo ls -la "$RESTORE/var"
```

- For recovery, stop writers, move live data aside and copy back with ownership. Restart and test before removing staged data.
- Linkding: install `backup.sqlite3` as `db.sqlite3` with `assets` and `secretkey.txt`.
- Vaultwarden: copy `$RESTORE/var/backup/vaultwarden/` into `/var/lib/vaultwarden/`. Valheim: extract the chosen save archive.
- Verify all backup paths and mounts before resuming timers. A missed run can start immediately and prune.

```bash
sudo systemctl start restic-backups-ukko{,-check}.timer
systemctl list-timers 'restic-backups-ukko*'
```
