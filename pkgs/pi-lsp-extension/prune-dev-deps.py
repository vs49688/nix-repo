#!/usr/bin/env python3
"""Rewrite the upstream manifest and lockfile down to the runtime closure.

Upstream keeps the host-provided Pi packages and its build tools in
devDependencies. Their workspace entries land in package-lock.json without
integrity hashes, which makes prefetch-npm-deps abort, and none of them are
needed here: dist/ is checked in and Pi supplies the peer packages itself.
"""

import json
import sys


def main(argv):
    ##
    # `--drop=<pkg>` removes a runtime dependency and its platform packages,
    # for optional native bindings we choose not to carry (they resolve one
    # architecture-specific package at install time, which makes the dependency
    # cache per-system and the .node patchable by hand).
    ##
    drop = [arg.split("=", 1)[1] for arg in argv if arg.startswith("--drop=")]
    paths = [arg for arg in argv if not arg.startswith("--")]

    def dropped(name):
        return any(
            name == f"node_modules/{dep}" or name.startswith(f"node_modules/{dep}-")
            or name.startswith(f"node_modules/{dep}/")
            for dep in drop
        )

    for path in paths:
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)

        for dep in drop:
            data.get("dependencies", {}).pop(dep, None)

        if path.endswith("package-lock.json"):
            data["packages"] = {
                name: entry
                for name, entry in data["packages"].items()
                if not entry.get("dev") and not dropped(name)
            }
            data["packages"][""].pop("devDependencies", None)
            for dep in drop:
                data["packages"][""].get("dependencies", {}).pop(dep, None)
        else:
            data.pop("devDependencies", None)

        with open(path, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=2)
            fh.write("\n")


if __name__ == "__main__":
    main(sys.argv[1:])
