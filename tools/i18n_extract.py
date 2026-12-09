#!/usr/bin/env python3
"""Collects every player-facing English text into locale/messages.pot.

    python3 tools/i18n_extract.py            writes locale/messages.pot
    python3 tools/i18n_extract.py --check    also lists what each language file is missing

The English text is the key (gettext style), so a missing translation shows
English and never a key. Texts come from two places:
  * string literals in the game's scripts (menus, HUD, cards, toasts ...)
  * names and descriptions in the generated data (.tres under data/ and worlds/)
Texts with %s / %d are templates: the game matches a finished sentence
("Old Barn restored!") against them at run time (scripts/i18n/pattern_translation.gd).
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CODE_DIRS = ["scripts", "menus", "autoload", "characters"]
DATA_GLOBS = ["data/**/*.tres", "worlds/**/*.tres"]
SCENE_GLOBS = ["scenes/**/*.tscn", "worlds/**/*.tscn"]
SCENE_KEYS = ("title", "description", "display_name", "area_name", "zone_name")
DATA_KEYS = ("display_name", "description", "text", "condition", "effect_text", "reward_text", "group", "tab", "level_text", "zone_name", "label")
LANGS = ["es", "de", "fr", "it", "pt_BR"]
SKIP_FILES = {"scripts/ui/debug_overlay.gd", "autoload/audio_manager.gd", "scripts/i18n/pattern_translation.gd", "autoload/loc.gd", "scripts/ui/locale_format.gd"}

STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')
SKIP_LINE = re.compile(r'^\s*(##|#)|print\(|push_warning|push_error|assert\(|printerr|\.name = |get_node|find_child|has_method\(|\.call\(|add_to_group|is_in_group|get_nodes_in_group|get_first_node_in_group|Color\("|preload\(|load\("|has_meta|get_meta|set_meta|has_singleton|get_singleton|theme_type_variation|add_theme_|get_theme_|StringName\("|NodePath\("|\.connect\(|class_name|extends |@export|AudioManager\.play|\.play\(&|flags\[|flags\.has|counters\[|counters\.get|bump\(|get_stat\(|settings\[|settings\.get|\.get\("|\.has\("|\.erase\("|d\["|row\["|c\["|st\["|s\["|b\["|m\["|p\["|data\["|UiKit\.tex\(|UiKit\.panel\(|\.begins_with\(|\.ends_with\(|trim_prefix|trim_suffix|\.replace\(|\.split\(|\.contains\(|== "|!= "|match |OS\.|ProjectSettings|Engine\.|JSON|FileAccess|DirAccess|res://|user://')
WORDY = re.compile(r"[A-Za-z]{2,}")


def wanted(s):
    if len(s) < 2 or not WORDY.search(s):
        return False
    if re.fullmatch(r"[a-z0-9_./:%\-]+", s):          # ids, paths, node names in lower case
        return False
    if re.fullmatch(r"[A-Z][A-Za-z0-9]*", s) and not re.fullmatch(r"[A-Z][a-z]+", s):   # CamelCase node names
        return False
    if s.startswith(("_", "/", "%s_", "World/")) or "::" in s:
        return False
    if re.fullmatch(r"[A-Z0-9_]+", s) and len(s) > 3 and "_" in s:   # CONSTANT_NAMES
        return False
    if re.fullmatch(r"#?[0-9a-fA-F]{6,8}", s):
        return False
    return True


def unescape(s):
    return s.replace('\\"', '"').replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")


def collect():
    found = {}

    def add(text, where):
        text = unescape(text)
        if wanted(text):
            found.setdefault(text, where)

    for d in CODE_DIRS:
        for path in sorted(glob.glob(os.path.join(ROOT, d, "**", "*.gd"), recursive=True)):
            rel = os.path.relpath(path, ROOT)
            if rel in SKIP_FILES:
                continue
            in_debug = False
            with open(path, encoding="utf-8") as f:
                for n, line in enumerate(f, 1):
                    if line.startswith(("func ", "static func ")):
                        in_debug = "debug" in line.split("(")[0] or "_trace" in line
                    if in_debug or SKIP_LINE.search(line) or "debug" in line.lower():
                        continue
                    code = line.split("  # ")[0]
                    for m in STRING.finditer(code):
                        add(m.group(1), "%s:%d" % (rel, n))
    for pattern in DATA_GLOBS:
        for path in sorted(glob.glob(os.path.join(ROOT, pattern), recursive=True)):
            rel = os.path.relpath(path, ROOT)
            with open(path, encoding="utf-8") as f:
                for n, line in enumerate(f, 1):
                    m = re.match(r'^(\w+) = "((?:[^"\\]|\\.)*)"\s*$', line)
                    if m and m.group(1) in DATA_KEYS:
                        add(m.group(2), "%s:%d" % (rel, n))
                    m = re.match(r'^(step_names|loading_tips|farm_names) = PackedStringArray\((.*)\)\s*$', line)
                    if m:
                        for s in STRING.finditer(m.group(2)):
                            add(s.group(1), "%s:%d" % (rel, n))
    # Play-test 6: the names and cards set on scene nodes (a walk-in building's
    # title and description, the Workers Hut's sizes, a station's title).
    for pattern in SCENE_GLOBS:
        for path in sorted(glob.glob(os.path.join(ROOT, pattern), recursive=True)):
            rel = os.path.relpath(path, ROOT)
            with open(path, encoding="utf-8") as f:
                for n, line in enumerate(f, 1):
                    m = re.match(r'^(\w+) = "((?:[^"\\]|\\.)*)"\s*$', line)
                    if m and m.group(1) in SCENE_KEYS:
                        add(m.group(2).replace('\\"', '"'), "%s:%d" % (rel, n))
                    m = re.match(r'^(grow_names) = PackedStringArray\((.*)\)\s*$', line)
                    if m:
                        for s in STRING.finditer(m.group(2)):
                            add(s.group(1), "%s:%d" % (rel, n))
    return found


def po_escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")


def read_po(path):
    out = {}
    if not os.path.exists(path):
        return out
    msgid = None
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            m = re.match(r'^msgid "(.*)"$', line)
            if m:
                msgid = unescape(m.group(1))
                continue
            m = re.match(r'^msgstr "(.*)"$', line)
            if m and msgid is not None:
                out[msgid] = unescape(m.group(1))
                msgid = None
    return out


def main():
    found = collect()
    os.makedirs(os.path.join(ROOT, "locale"), exist_ok=True)
    pot = os.path.join(ROOT, "locale", "messages.pot")
    with open(pot, "w", encoding="utf-8") as f:
        f.write('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n\n')
        for text in sorted(found, key=lambda t: (found[t].split(":")[0], t.lower())):
            f.write('#: %s\nmsgid "%s"\nmsgstr ""\n\n' % (found[text], po_escape(text)))
    print("%d texts written to locale/messages.pot" % len(found))
    if "--check" in sys.argv:
        bad = 0
        for lang in LANGS:
            have = read_po(os.path.join(ROOT, "locale", lang + ".po"))
            missing = [t for t in found if not have.get(t)]
            broken = [t for t in found if have.get(t) and sorted(re.findall(r"%[sd]|%\.\df|%%", t)) != sorted(re.findall(r"%[sd]|%\.\df|%%", have[t]))]
            print("%s: %d translated, %d missing, %d with different placeholders" % (lang, len(found) - len(missing), len(missing), len(broken)))
            for t in missing[:400]:
                print("  missing key: %r" % t)
            for t in broken:
                print("  placeholders differ: %r -> %r" % (t, have[t]))
            bad += len(broken)
        sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
