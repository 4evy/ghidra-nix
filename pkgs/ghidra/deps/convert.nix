{ lib, input }:
lib.generators.toPretty { } (lib.trivial.importJSON input) + "\n"
