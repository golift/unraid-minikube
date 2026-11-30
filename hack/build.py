#!/usr/bin/env python3
# Copyright (c) 2026 Go Lift Technologies, LLC
"""Generate minikube.plg from src/minikube.plg.in and versions.env."""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOKEN = re.compile(r"@@(?:FILE:)?([^@\n]+)@@")


def load_env(path: pathlib.Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        values[key] = value
    required = (
        "PLUGIN_VERSION",
        "MINIKUBE_VERSION",
        "MINIKUBE_SHA256",
        "KUBECTL_VERSION",
        "KUBECTL_SHA256",
    )
    missing = [key for key in required if not values.get(key)]
    if missing:
        sys.exit(f"versions.env is missing {', '.join(missing)}")
    return values


def render(template: str, env: dict[str, str]) -> str:
    def replace(match: re.Match[str]) -> str:
        token = match.group(0)
        name = match.group(1)
        if token.startswith("@@FILE:"):
            path = ROOT / name
            if not path.is_file():
                sys.exit(f"missing include {name}")
            body = path.read_text(encoding="utf-8")
            if "]]>" in body:
                sys.exit(f"{name} contains a CDATA terminator")
            return body.rstrip("\n")
        if name not in env:
            sys.exit(f"unknown token {token}")
        return env[name]

    rendered = TOKEN.sub(replace, template)
    if "@@" in rendered:
        sys.exit("unreplaced @@ token in generated plugin")
    if not rendered.endswith("\n"):
        rendered += "\n"
    return rendered


def main() -> None:
    dest = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "minikube.plg"
    env = load_env(ROOT / "versions.env")
    template = (ROOT / "src" / "minikube.plg.in").read_text(encoding="utf-8")
    dest.write_text(render(template, env), encoding="utf-8")


if __name__ == "__main__":
    main()
