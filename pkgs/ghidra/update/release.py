import base64
import json
import re
import sys
from pathlib import Path


path = Path(sys.argv[1])
metadata = json.load(sys.stdin)
version = metadata["tag_name"].removeprefix("Ghidra_").removesuffix("_build")
pattern = rf"ghidra_{re.escape(version)}_PUBLIC_(\d+)[.]zip"
[(match, asset)] = [
    (match, asset)
    for asset in metadata["assets"]
    if (match := re.fullmatch(pattern, asset["name"]))
]
algorithm, digest = asset["digest"].split(":")
if algorithm != "sha256":
    raise ValueError(f"Expected a SHA-256 digest, got {algorithm}")
sri = "sha256-" + base64.b64encode(bytes.fromhex(digest)).decode("ascii")
text = path.read_text()
for key, value in (("releaseDate", match[1]), ("releaseHash", sri)):
    text, count = re.subn(rf'({key} = )"[^"]+";', rf'\g<1>"{value}";', text)
    if count != 1:
        raise ValueError(f"Expected one {key} in {path}, got {count}")
path.write_text(text)
