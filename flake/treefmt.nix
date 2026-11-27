{ lib, pkgs, ... }:
{
  runtimeInputs = [
    pkgs.gitMinimal
    pkgs.jujutsu
  ];

  settings = {
    tree-root-file = "flake.nix";
    on-unmatched = "error";
    excludes = [
      "*.lock"
      "*.patch"
      ".gitattributes"
      ".gitignore"
      ".python-version"
      # Literal payloads and templates keep their source formatting
      "pkgs/ghidra/knowledge/windows/data/assertions.h"
      "pkgs/ghidra/knowledge/xbox/data/preamble.h"
      "pkgs/tools/apktool/update/support.gradle.in"
    ];

    formatter = {
      nixfmt = {
        command = lib.getExe pkgs.nixfmt;
        includes = [ "*.nix" ];
      };
      java = {
        command = lib.getExe pkgs.google-java-format;
        options = [
          "--aosp"
          "--replace"
        ];
        includes = [ "*.java" ];
      };
      shfmt = {
        command = lib.getExe pkgs.shfmt;
        options = [
          "-w"
          "-i"
          "4"
        ];
        includes = [ "*.sh" ];
      };
      ruff = {
        command = lib.getExe pkgs.ruff;
        options = [
          "format"
          "--no-cache"
          "--config"
          ''target-version = "py315"''
          # Nix-shell selects Python with a second interpreter directive
          "--config"
          ''lint.per-file-ignores = {"modules/ai/*.py" = ["EXE003", "EXE005"], "pkgs/**/*.py" = ["EXE003", "EXE005"]}''
        ];
        includes = [ "*.py" ];
      };
      prettier = {
        command = lib.getExe pkgs.prettier;
        options = [ "--write" ];
        includes = [
          "*.cjs"
          "*.json"
          "*.ts"
        ];
      };
      rumdl = {
        command = lib.getExe pkgs.rumdl;
        options = [
          "fmt"
          "--config"
          ''global.extend-enable = ["MD060"]''
          "--config"
          "MD013.line-length = 80"
          "--config"
          "MD013.code-blocks = false"
          "--config"
          "MD013.reflow = true"
          "--config"
          "MD060.enabled = true"
          "--config"
          ''MD060.style = "aligned"''
        ];
        includes = [ "*.md" ];
      };
      taplo = {
        command = lib.getExe pkgs.taplo;
        options = [ "format" ];
        includes = [ "*.toml" ];
      };
      cmake = {
        command = lib.getExe pkgs.cmake-format;
        options = [ "--in-place" ];
        includes = [ "**/CMakeLists.txt" ];
      };
      groovy = {
        command = lib.getExe pkgs.npm-groovy-lint;
        options = [
          "--format"
          "--no-parse"
          "--noserver"
        ];
        includes = [ "*.gradle" ];
      };
    };
  };
}
