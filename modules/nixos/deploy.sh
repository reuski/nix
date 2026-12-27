cd "$RUNTIME_DIRECTORY" || exit 1
touch score detail warnings
channel=
packages=
rc=0

notify() {
  local result=$? status=OK priority=default
  if [ "$result" -ne 0 ]; then
    status=FAIL
    priority=high
  fi
  {
    printf 'DEPLOY %s/%s %s\n\n' "$(grep -c ' OK$' score)" "$(wc -l <score)" "$status"
    cat score
    if [ -s detail ]; then
      printf '\n'
      cat detail
    fi
    if [ -n "$channel" ]; then printf '\nCHANNEL %s\n' "$channel"; fi
    if [ -n "$packages" ]; then printf '\nINPUTS %s\n' "$packages"; fi
    if [ -s warnings ]; then
      printf '\nWARN\n'
      sort -u warnings | sed -n '1,10p'
    fi
  } | curl -fsS --max-time 30 -H "Priority: $priority" --data-binary @- "$NOTIFY" || true
}
trap notify EXIT

if ! nix flake metadata --refresh --no-update-lock-file --json github:reuski/nix/main >metadata.json ||
  ! revision=$(jq -er '.locked.rev' metadata.json); then
  echo 'RESOLVE main FAIL' >>score
  exit 1
fi
flake="github:reuski/nix/$revision"
flags=(--fallback --no-update-lock-file --max-jobs 1 --cores 4)

jq -r '.locks as $l | $l.nodes[$l.root].inputs | to_entries[]
       | select(.value | type == "string")
       | ($l.nodes[.value].locked.rev // empty) as $rev
       | "\(.key) \($rev[0:7])"' metadata.json | sort >inputs
if [ -s "$STATE_DIRECTORY/inputs" ]; then
  comm -13 "$STATE_DIRECTORY/inputs" inputs | cut -d' ' -f1 >changed
  packages=$(sed '/^nixpkgs$/d' changed | paste -sd, - | sed 's/,/, /g')
  if grep -qx nixpkgs changed; then
    channel=$(jq -r '.locks as $l | $l.nodes[$l.nodes[$l.root].inputs.nixpkgs].locked.lastModified
                    | numbers | strftime("nixpkgs %Y-%m-%d")' metadata.json)
  fi
fi
cp inputs "$STATE_DIRECTORY/inputs"

build() {
  nix build "$flake#nixosConfigurations.$1.config.system.build.toplevel" \
    "${flags[@]}" --no-link --print-out-paths
}

step() {
  local stage=$1 host=$2 out dest
  case "$stage" in
    PREFLIGHT) build "$host" ;;
    ACT)
      dest=${TARGETS[$host]}
      nixos-rebuild switch --flake "$flake#$host" --target-host "$dest" "${flags[@]}" || return 1
      ssh "$dest" '
        booted=$(readlink /run/booted-system/{kernel,initrd,kernel-modules})
        built=$(readlink /run/current-system/{kernel,initrd,kernel-modules})
        [ "$booted" = "$built" ] || systemctl reboot' || echo "warning: check reboot on $host"
      ;;
    WARM)
      out=$(build "$host") || return 1
      XDG_CONFIG_HOME="$ATTIC_CONFIG_HOME" attic push "local:$CACHE" "$out"
      ;;
  esac
}

run() {
  local stage=$1 host=$2 attempt result=FAIL
  : >log
  for attempt in 1 2 3; do
    if step "$stage" "$host" >>log 2>&1; then
      result=OK
      break
    fi
    if [ "$attempt" -lt 3 ]; then sleep $((attempt * 30)); fi
  done
  printf '%s %s %s\n' "$stage" "$host" "$result" >>score
  grep -i 'warning:' log >>warnings || true
  if [ "$result" = OK ]; then return 0; fi
  {
    printf '%s\n' "$host"
    grep -iE 'error|warning|fatal|fail|exception|unable|cannot|denied' log | tail -n 8 || tail -n 8 log
  } >>detail
  return 1
}

for host in "${!TARGETS[@]}"; do
  run PREFLIGHT "$host" || rc=1
done
if [ "$rc" -ne 0 ]; then exit "$rc"; fi

for host in "${!TARGETS[@]}"; do
  run ACT "$host" || rc=1
done

primed=1
for host in "${WARM_HOSTS[@]}"; do
  run WARM "$host" || primed=0
done
if [ "$primed" -eq 1 ]; then
  mkdir -p "$(dirname "$STAMP")"
  date -u +%s >"$STAMP"
else
  rc=1
fi
test "$rc" -eq 0
