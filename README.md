# ghidra-nix

Ghidra, extensions, and Python support, built from source with Nix

## Try it

From this checkout, with Nix flakes enabled:

```sh
nix run .                  # Ghidra
nix run .#ghidra-full      # With extensions
nix run .#ghidra-pyghidra  # With Python 3
```

## Install

Add this flake as an input named `ghidra-nix`, then import the module for your
configuration:

```nix
# Home Manager
imports = [ inputs.ghidra-nix.homeManagerModules.default ];

# Or NixOS
imports = [ inputs.ghidra-nix.nixosModules.default ];

# Or nix-darwin
imports = [ inputs.ghidra-nix.darwinModules.default ];
```

Enable it:

```nix
programs.ghidra.enable = true;
```

This includes extensions, PyGhidra, [REA](https://github.com/morluto/rea), MCP
servers, and AI-client launchers

After applying your configuration, run `ghidra`, `ghidra-python`, or an AI
client from your target directory:

```sh
ghidra-codex
# Also: ghidra-claude, ghidra-opencode, ghidra-pi, ghidra-omp
```

Bring your own client credentials. `ghidra-claude` expects `claude` on your
`PATH` by default. MCP backends start on demand, with no persistent service
or public listener enabled by default. Backends have separate analysis state,
not one shared GUI session

## Customize

```nix
programs.ghidra = {
  enable = true;
  headless.maxMemory = "8G";
  ai.clients.claude.enable = false;
  ai.servers.jadx.enable = false;
};
```

- [Ghidra options](modules/ghidra.nix)
- [AI clients and MCP servers](modules/ai)
- [Standalone packages](default.nix)

The base package also includes platform and API type archives. Run
`PopulatePlatformKnowledge.java` from Ghidra's Script Manager under **Data
Types** to populate an imported program.
[Implementation and profiles](pkgs/ghidra/knowledge/PopulatePlatformKnowledge.java)

## Development

```sh
nix develop
nix fmt             # Format source files
nix fmt -- --ci     # Check formatting
```

Refresh flake inputs without building packages:

```sh
nix flake update
```

Package-specific `passthru.updateScript` commands may build dependency caches.
Keep native bindings matched to their consumers' lockfiles, as handled by the
[npm source updater](pkgs/tools/update/npm.nix).
