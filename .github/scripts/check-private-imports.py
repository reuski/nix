import glob
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HOSTS = ROOT / "modules" / "hosts"
REFERENCE = re.compile(r"(?:hosts|\.\.?)/([\w-]+)/(_[\w.-]+\.nix)\b")


def main():
    errors = 0
    for name in sorted(glob.glob(str(ROOT / "**/*.nix"), recursive=True)):
        path = Path(name)
        for host, module in REFERENCE.findall(path.read_text()):
            owner = HOSTS / host
            if owner.is_dir() and path.parent != owner:
                print(f"FAIL {path.relative_to(ROOT)} imports {host}/{module}")
                errors += 1
    if errors:
        return 1
    print("all private modules stay within their host directory")
    return 0


if __name__ == "__main__":
    sys.exit(main())
