#!/usr/bin/env nix-shell
#! nix-shell -i python3.15 -p 'python315.withPackages (ps: [ ps.json5 ps.tomlkit ])'

"""Add session-local MCP configuration without replacing client state"""

import json
import os
import sys
import tomllib
from itertools import chain
from pathlib import Path

CLIENT_OPTIONS = {
    "claude": (
        ("--mcp-config", "configFile"),
        ("--append-system-prompt-file", "instructionsFile"),
    ),
    "pi": (
        ("--extension", "extension"),
        ("--append-system-prompt", "instructionsFile"),
    ),
    "omp": (
        ("--plugin-dir", "extension"),
        ("--append-system-prompt", "instructions"),
    ),
}


def opencode_private_args(argv):
    if "--standalone" in argv or any(
        arg == "--server" or arg.startswith("--server=") for arg in argv
    ):
        return argv
    if argv and argv[0] in {"api", "run", "mini", "models", "stats", "reload"}:
        return [argv[0], "--standalone", *argv[1:]]
    if argv and argv[0] in {"auth", "session"} and len(argv) > 1:
        return [*argv[:2], "--standalone", *argv[2:]]
    if not argv or argv[0].startswith("-") or os.path.isdir(argv[0]):
        return ["--standalone", *argv]
    return argv


def main():
    spec = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    client = spec["client"]
    config = spec["configFile"]
    user_args = [*spec["extraArgs"], *sys.argv[2:]]
    if client == "omp":
        environment = spec["runtimeEnvironment"]
        if inherited := os.environ.get("PI_CONFIG_FILES"):
            environment["PI_CONFIG_FILES"] = os.pathsep.join(
                (inherited, environment["PI_CONFIG_FILES"])
            )
        os.environ.update(environment)
        spec["instructions"] = Path(spec["instructionsFile"]).read_text(
            encoding="utf-8"
        )
    args = list(
        chain.from_iterable(
            (option, spec[field]) for option, field in CLIENT_OPTIONS.get(client, ())
        )
    )
    if client == "opencode":
        import json5

        # Inline config has higher precedence than project and custom configs
        current = json5.loads(os.environ.get("OPENCODE_CONFIG_CONTENT") or "{}")
        instructions = current.setdefault("instructions", [])
        if spec["instructionsFile"] not in instructions:
            instructions.append(spec["instructionsFile"])
        generated = json.loads(Path(config).read_text(encoding="utf-8"))
        current.setdefault("mcp", {}).setdefault("servers", {}).update(
            generated["mcp"]["servers"]
        )
        os.environ["OPENCODE_CONFIG_CONTENT"] = json.dumps(current)
        if spec["privateServer"]:
            user_args = opencode_private_args(user_args)
    elif client == "codex":
        from tomlkit import inline_table

        # Codex has no additive developer-instructions option
        # Preserve its configured guidance and normal AGENTS discovery
        servers = tomllib.loads(Path(config).read_text(encoding="utf-8"))["mcp_servers"]
        env_vars = sorted(os.environ)
        for name, server in servers.items():
            # Codex otherwise strips inherited provider secrets from stdio MCP
            # Pass names, never secret values, through its explicit allowlist
            server["env_vars"] = env_vars
            override = inline_table()
            override.update(server)
            args.extend(["--config", f"mcp_servers.{name}={override.as_string()}"])
    elif client == "claude":
        for variable, field in (
            ("MCP_TIMEOUT", "startupTimeoutSeconds"),
            ("MCP_TOOL_TIMEOUT", "timeoutSeconds"),
        ):
            os.environ.setdefault(variable, str(spec[field] * 1000))
    command = spec["command"]
    os.execvpe(command, [command, *args, *user_args], os.environ)


if __name__ == "__main__":
    try:
        main()
    except FileNotFoundError as error:
        sys.exit(
            f"ghidra client launcher: {error}. Configure the client's package or command"
        )
