"""Validate release tags and advance the canonical release xcconfig, never the project file."""
import argparse
from pathlib import Path
import re

VERSION = re.compile(r"(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)", re.ASCII)
KEYS = ("MARKETING_VERSION", "CURRENT_PROJECT_VERSION")


def read_config(path):
    text = Path(path).read_text()
    values = []
    for key in KEYS:
        matches = re.findall(rf"^{key}\s*=\s*(\S+)\s*$", text, re.MULTILINE)
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one {key} assignment")
        values.append(matches[0])
    validate(*values)
    return tuple(values)


def validate(version, build):
    if not VERSION.fullmatch(version):
        raise ValueError("Version must be major.minor.patch without leading zeroes")
    if not re.fullmatch(r"[1-9][0-9]*", build) or int(build) >= 999999999:
        raise ValueError("Build must be a positive integer below 999999999")


def next_version(version, build):
    validate(version, build)
    major, minor, patch = map(int, version.split("."))
    return f"{major}.{minor}.{patch + 1}", str(int(build) + 1)


def check_tag(path, tag):
    version, build = read_config(path)
    if tag != f"v{version}":
        raise ValueError(f"Tag {tag!r} must match v{version}")
    return version, build


def bump(path, released_version, released_build):
    expected = (released_version, released_build)
    following = next_version(*expected)
    current = read_config(path)
    if current == following:
        return False  # A retry of the same tag must not advance twice.
    if current != expected:
        raise ValueError(f"Branch version {current} conflicts with released {expected}; refusing overwrite")
    path = Path(path)
    text = path.read_text()
    for key, value in zip(KEYS, following):
        text = re.sub(rf"^{key}\s*=\s*\S+\s*$", f"{key} = {value}", text, flags=re.MULTILINE)
    temporary = path.with_suffix(".xcconfig.tmp")
    temporary.write_text(text.rstrip() + "\n")
    temporary.replace(path)
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", default="Config/Version.xcconfig")
    commands = parser.add_subparsers(dest="command", required=True)
    check = commands.add_parser("check-tag")
    check.add_argument("tag")
    advance = commands.add_parser("bump")
    advance.add_argument("--released-version", required=True)
    advance.add_argument("--released-build", required=True)
    args = parser.parse_args()
    try:
        if args.command == "check-tag":
            version, build = check_tag(args.config, args.tag)
            print(f"version={version}\nbuild={build}")
        else:
            changed = bump(args.config, args.released_version, args.released_build)
            print("Advanced next release" if changed else "Already advanced; no change")
    except ValueError as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()