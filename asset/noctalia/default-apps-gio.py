"""List desktop handlers once per panel opening. Never change associations."""
import json
import re
import sys
from collections import Counter

from gi.repository import Gio


def usable(app):
    desktop_id = app.get_id()
    return (
        desktop_id
        and not desktop_id.startswith("-")
        and not re.search(r"url[-_]?handler", desktop_id, re.I)
        and not app.get_is_hidden()
    )


def discover(groups):
    apps = {app.get_id(): app for app in Gio.AppInfo.get_all() if usable(app)}
    by_group = {}
    for key, types in groups.items():
        ids = set()
        for mime in types:
            for app in Gio.AppInfo.get_all_for_type(mime):
                if usable(app):
                    # NoDisplay hides a launcher, not a registered file handler.
                    apps[app.get_id()] = app
                    ids.add(app.get_id())
        if key == "code":
            for desktop_id, app in apps.items():
                categories = set((app.get_categories() or "").split(";"))
                if app.should_show() and categories.intersection({"TextEditor", "IDE"}):
                    ids.add(desktop_id)
        by_group[key] = ids

    names = {key: app.get_name() or key for key, app in apps.items()}
    counts = Counter(names.values())
    for key, name in names.items():
        if counts[name] > 1:
            names[key] = f"{name} ({key.removesuffix('.desktop')})"

    def rows(ids):
        return [{"id": key, "name": names[key]}
                for key in sorted(ids, key=lambda k: (names[k].casefold(), k))]

    others = [key for key, app in apps.items() if app.supports_files() or app.supports_uris()]
    return {"groups": {key: rows(ids) for key, ids in by_group.items()},
            "names": names, "others": rows(others)}


if __name__ == "__main__":
    print(json.dumps(discover(json.loads(sys.argv[1])), ensure_ascii=False))
