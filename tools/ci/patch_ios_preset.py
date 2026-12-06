#!/usr/bin/env python3
"""Fills in the signing and version fields of the "iOS" export preset.

Used by .github/workflows/ios.yml right before the export (the committed
preset keeps the team ID empty and a placeholder version):

    python3 tools/ci/patch_ios_preset.py --team-id ABCDE12345 \
        --short-version 1.2.0 --build 57 [--profile-uuid UUID] [--file export_presets.cfg]
"""
import argparse
import re
import sys


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--file", default="export_presets.cfg")
    ap.add_argument("--team-id", default="")
    ap.add_argument("--short-version", required=True)
    ap.add_argument("--build", required=True)
    ap.add_argument("--profile-uuid", default="")
    args = ap.parse_args()

    if not re.fullmatch(r"\d+(\.\d+){0,2}", args.short_version):
        print(f"short version must look like 1.2.3, got {args.short_version!r}", file=sys.stderr)
        return 1
    if not re.fullmatch(r"\d+", args.build):
        print(f"build number must be an integer, got {args.build!r}", file=sys.stderr)
        return 1
    if args.team_id and not re.fullmatch(r"[A-Z0-9]{10}", args.team_id):
        print("team ID must be 10 upper-case letters or digits", file=sys.stderr)
        return 1

    text = open(args.file, encoding="utf-8").read()
    # Find the options section of the preset named "iOS".
    head = re.search(r'^\[preset\.(\d+)\]\s*\n(?:(?!^\[).*\n)*?name="iOS"', text, re.M)
    if head is None:
        print('no export preset named "iOS"', file=sys.stderr)
        return 1
    section = f"[preset.{head.group(1)}.options]"
    start = text.index(section) + len(section)
    nxt = text.find("\n[", start)
    end = len(text) if nxt == -1 else nxt + 1
    body = text[start:end]

    values = {
        "application/short_version": args.short_version,
        "application/version": args.build,
    }
    if args.team_id:
        values["application/app_store_team_id"] = args.team_id
    if args.profile_uuid:
        values["application/provisioning_profile_uuid_release"] = args.profile_uuid
    for key, value in values.items():
        line = f'{key}="{value}"'
        pattern = re.compile(rf"^{re.escape(key)}=.*$", re.M)
        if pattern.search(body):
            body = pattern.sub(line, body)
        else:
            body = body.rstrip("\n") + "\n" + line + "\n"
    open(args.file, "w", encoding="utf-8").write(text[:start] + body + text[end:])
    print(f"iOS preset: version {args.short_version} ({args.build})"
          + (", team ID set" if args.team_id else "")
          + (", profile set" if args.profile_uuid else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
