"""Compares the bosses and other creatures of Core/Data/ForeverDungeonData.lua with what the game client has cached about them.

    python tools/forever_dungeons.py "<game folder>/_forever_/Cache/WDB"      (run from the guildgames folder)

The client writes a creature to its cache the first time it asks the server for it, and saves the file when it closes:
visit the dungeon, target the creature, log out, then run this. Per creature it prints "ok", "not cached yet" or every fact
that differs (type, model, classification, name per client language). It only reads; edit the data file by hand, then
drop the creature's `guess` field. Exit code 1 while anything differs or is still a guess.
"""
import os
import re
import struct
import sys

DATA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Core", "Data", "ForeverDungeonData.lua")
CLASSES = {0: "normal", 1: "elite", 2: "rareelite", 3: "worldboss", 4: "rare"}
LINE = re.compile(r'\{ npc = (\d+), ty = (\d+), disp = (\d+),(?: cls = "(\w+)",)?( guess = true,)? '
                  r'n = \{ deDE = "((?:[^"\\]|\\.)*)", enUS = "((?:[^"\\]|\\.)*)" \}')


def read_cache(folder, locale):
    """{npc id: raw record} of one client language, empty when the client never ran in it."""
    path = os.path.join(folder, locale, "creaturecache.wdb")
    if not os.path.isfile(path):
        return {}
    with open(path, "rb") as handle:
        data = handle.read()
    records, offset = {}, 24
    while offset + 8 <= len(data):
        entry, length = struct.unpack_from("<II", data, offset)
        if entry == 0 and length == 0:
            break
        records[entry] = data[offset + 8:offset + 8 + length]
        offset += 8 + length
    return records


def facts(record):
    """The name, type id, classification and model ids of a record, or None when it is not laid out as expected."""
    try:
        end = record.index(b"\0", 15)
        after = end + 1
        count = struct.unpack_from("<I", record, after + 26)[0]
        if not 1 <= count <= 8:
            return None
        models = [struct.unpack_from("<I", record, after + 34 + 12 * index)[0] for index in range(count)]
        return {"name": record[15:end].decode("utf-8"), "ty": record[after + 12],
                "cls": CLASSES.get(record[after + 17], "?"), "disp": models}
    except (ValueError, IndexError, struct.error, UnicodeDecodeError):
        return None


def main():
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
        print(__doc__)
        return 2
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    caches = {locale: read_cache(sys.argv[1], locale) for locale in ("deDE", "enUS")}
    with open(DATA, encoding="utf-8") as handle:
        creatures = LINE.findall(handle.read())
    open_points = missing = 0
    for npc, ty, disp, cls, guess, german, english in creatures:
        planned = {"deDE": german.replace('\\"', '"'), "enUS": english.replace('\\"', '"')}
        notes, seen = [], False
        for locale, records in caches.items():
            if int(npc) not in records:
                continue
            found = facts(records[int(npc)])
            if not found:
                notes.append("%s: record not readable" % locale)
                continue
            seen = True
            if found["name"] != planned[locale]:
                notes.append("%s name is %s" % (locale, found["name"]))
            if found["ty"] != int(ty):
                notes.append("type is %d, not %s" % (found["ty"], ty))
            if int(disp) not in found["disp"]:
                notes.append("model is %s, not %s" % ("/".join(map(str, found["disp"])), disp))
            if found["cls"] != (cls or "elite"):
                notes.append("classification is %s, not %s" % (found["cls"], cls or "elite"))
        if not seen and not notes:
            missing += 1
            notes.append("not cached yet")
        if guess:
            notes.append("a stand-in in the data file")
        if guess or (seen and notes):
            open_points += 1
        print("%-7s %-28s %s" % (npc, planned["enUS"], "; ".join(dict.fromkeys(notes)) or "ok"))
    print("%d creatures, %d not cached yet, %d with open points" % (len(creatures), missing, open_points))
    return 1 if open_points else 0


if __name__ == "__main__":
    sys.exit(main())
