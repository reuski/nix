import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
AGE = re.compile(r"age1[a-z0-9]{58}")
CIPHER = re.compile(
    r"ENC\[AES256_GCM,data:[A-Za-z0-9+/=]+,iv:[A-Za-z0-9+/=]+,tag:[A-Za-z0-9+/=]+,type:\w+\]"
)
ARMOR = re.compile(
    r"-----BEGIN AGE ENCRYPTED FILE-----\n[A-Za-z0-9+/=\n]+-----END AGE ENCRYPTED FILE-----\n?"
)
WORKSTATION_FILES = {"admin.yaml", "env.yaml", "ssh.yaml"}


class Invalid(Exception):
    pass


class Loader(yaml.SafeLoader):
    def construct_mapping(self, node, deep=False):
        result = super().construct_mapping(node, deep)
        if len(result) != len(node.value):
            raise Invalid("duplicate YAML key")
        return result


def encrypted(value):
    if isinstance(value, (dict, list)):
        items = value.values() if isinstance(value, dict) else value
        return bool(value) and all(map(encrypted, items))
    return isinstance(value, str) and CIPHER.fullmatch(value)


def recipients(path):
    data = yaml.load(path.read_text(), Loader=Loader)
    meta = data.pop("sops")
    if not encrypted(data) or not CIPHER.fullmatch(meta["mac"]):
        raise Invalid("empty or unencrypted field")
    if (
        set(meta) != {"age", "mac", "version", "lastmodified", "unencrypted_suffix"}
        or meta["unencrypted_suffix"] != "_unencrypted"
        or not re.fullmatch(r"\d+\.\d+\.\d+", meta["version"])
        or not re.fullmatch(r"[\dT:+.Z-]+", meta["lastmodified"])
    ):
        raise Invalid("unexpected SOPS metadata or recipient type")
    keys = set()
    for entry in meta["age"]:
        if set(entry) != {"recipient", "enc"} or not ARMOR.fullmatch(entry["enc"]):
            raise Invalid("invalid age envelope")
        key = entry["recipient"]
        if not AGE.fullmatch(key) or key in keys:
            raise Invalid("invalid or duplicate recipient")
        keys.add(key)
    return keys


def main():
    source = (ROOT / ".sops.yaml").read_text()
    rules = yaml.load(source, Loader=Loader)["creation_rules"]
    keys = {
        e.anchor: e.value
        for e in yaml.parse(source)
        if isinstance(e, yaml.ScalarEvent) and e.anchor
    }
    admins = {keys[name] for name in ("abraxas", "hiisi", "sampo", "admin")}
    if len(set(keys.values())) != len(keys):
        raise Invalid("age recipients must be distinct")

    paths = sorted((ROOT / "secrets").iterdir())
    if not WORKSTATION_FILES <= {p.name for p in paths}:
        raise Invalid("missing workstation secrets")
    used = set()
    for path in paths:
        rel = path.relative_to(ROOT).as_posix()
        print(f"checking {rel}", flush=True)
        if path.is_symlink() or not path.is_file() or path.suffix != ".yaml":
            raise Invalid("only regular YAML files are allowed in secrets/")
        matches = [rule for rule in rules if re.search(rule["path_regex"], rel)]
        if len(matches) != 1:
            raise Invalid(f"{rel} must match exactly one creation rule")
        rule = matches[0]
        used.add(rule["path_regex"])
        (group,) = rule["key_groups"]
        expected = set(group["age"])
        if set(group) != {"age"} or keys["admin"] not in expected:
            raise Invalid(f"{rel} requires an age-only group with admin access")
        if len(expected) != len(group["age"]):
            raise Invalid(f"{rel} has duplicate recipients in .sops.yaml")
        if path.name in WORKSTATION_FILES and expected != admins:
            raise Invalid(f"{rel} requires all three workstations and admin")
        if recipients(path) != expected:
            raise Invalid(f"{rel} recipients differ from .sops.yaml")
    if len(used) != len(rules):
        raise Invalid("unused SOPS creation rule")


if __name__ == "__main__":
    try:
        main()
    except Invalid as error:
        sys.exit(f"FAIL {error}")
    except (
        yaml.YAMLError,
        OSError,
        re.error,
        KeyError,
        TypeError,
        ValueError,
        AttributeError,
        RecursionError,
    ):
        sys.exit("FAIL invalid SOPS configuration or encrypted YAML")
