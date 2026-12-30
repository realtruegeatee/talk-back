#!/usr/bin/env python3
"""Set texture import options by file name after `godot --import` created the
.import files; run `godot --import` again afterwards."""
import glob
import re

RULES = [  # (suffix pattern, options); the first match wins
    (r"_(normal|nor)\.\w+$", {"compress/mode": 2, "compress/high_quality": "false", "compress/normal_map": 1, "mipmaps/generate": "true"}),
    (r"assets/characters/.*_(color|hair)\.webp$", {"compress/mode": 2, "mipmaps/generate": "true", "process/fix_alpha_border": "false"}),
    (r"assets/world/sky\.webp$", {"compress/mode": 2, "compress/high_quality": "true", "mipmaps/generate": "false"}),
    (r"assets/world/(frond|leaves)\.webp$", {"compress/mode": 2, "mipmaps/generate": "true", "process/fix_alpha_border": "false"}),
    (r"assets/world/.*\.(jpg|webp|png)$", {"compress/mode": 2, "mipmaps/generate": "true"}),
]

for path in glob.glob("assets/**/*.import", recursive=True):
    for pattern, options in RULES:
        if re.search(pattern, path[:-7]):
            text = open(path).read()
            new = text
            for key, value in {**options, "detect_3d/compress_to": 0}.items():
                new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.M)
            if new != text:
                open(path, "w").write(new)
                print(path)
            break
