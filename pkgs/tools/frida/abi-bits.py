#!/usr/bin/env python3

import os

# Only Node-API is used, so Nix's Node headers replace upstream's ABI download
print("node_defines: USING_UV_SHARED=1 USING_V8_SHARED=1")
print("node_incdir:", os.environ["NODE_INCLUDE_PATH"])
