import { readFileSync } from "node:fs";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function (pi: ExtensionAPI) {
  const config = JSON.parse(readFileSync("@configFile@", "utf8"));
  for (const [name, server] of Object.entries(config.mcpServers)) {
    pi.registerMcpServer(
      name,
      server as Parameters<ExtensionAPI["registerMcpServer"]>[1],
    );
  }
}
