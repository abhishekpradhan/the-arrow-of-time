# The cities

[build_cities.py](../../tools/assets/build_cities.py) constructs Uruk and the Acropolis
from meshes generated in Python. The two transparent sRGB layers are original work
for [The Arrow of Time](../../film/LICENSE.md). The layouts and viewpoints are
illustrative. There are no imported models, photographs or stock textures.

From the repository root with Blender 5.2 installed, run

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/assets/build_cities.py
```

The two PNGs are included for ordinary rendering. Each spans two picture heights.
[The montage](../../film/shots/civilization.ts) loads the baked lighting and geometry.
Its shaders animate the foreground and the sky, add haze and reflect Uruk in the canal.
To review the result, run `npm run still -- --t 190.6 --t 198.8 --grid`.
