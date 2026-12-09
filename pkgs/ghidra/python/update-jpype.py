import json
import re
import sys
from pathlib import Path


metadata = json.load(sys.stdin)
version = metadata["info"]["version"]
release = {wheel["filename"]: wheel["digests"]["sha256"] for wheel in metadata["urls"]}
path = Path(sys.argv[1])


def update(match):
    platform, pins = match.groups()

    def hash_for(pin):
        abi = pin[1]
        return f'{abi} = "{release[f"jpype1-{version}-{abi}-{abi}-{platform}.whl"]}";'

    return f'platform = "{platform}";' + re.sub(
        r'(cp\d+) = "[a-f0-9]+";', hash_for, pins
    )


text = re.sub(r'(\bversion = ")[^"]+', rf"\g<1>{version}", path.read_text())
path.write_text(
    re.sub(r'platform = "([^"]+)";((?:\s*cp\d+ = "[a-f0-9]+";)+)', update, text)
)
