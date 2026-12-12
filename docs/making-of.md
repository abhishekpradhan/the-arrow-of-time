# The making of *The Arrow of Time*

*The Arrow of Time* runs 6:12 at 1920×1080 and 24 fps. The same 2.39:1 frame holds the
first spark, the first eye and the last light. Code generates the images and score.
The one recording comes from NASA’s Apollo 11 air-to-ground loop. For practical details
see [Working on the film](working-on-the-film.md).

## The idea

Time has one direction. The film follows it from the Big Bang to the heat death of the universe
and is paced by a ticking clock. The clock falls silent in the Big Bang, accelerates through human
history, stops dead at **Now**, then resumes and slows as the stars die, until the last tick.
After it the universe, and the audience, has one brief moment to look at itself. The score is
built on the same clock ([the score](score.md)).

## How a frame is made

```text
timeline.json ──► project.ts ──► shots (GLSL, sprites, ray marching) ──► HDR composite ──► post ──► frame
      │                 └──────► captions (glyph cache, per-beat layout) ─────────────────────┘
      └──────────────► score.py ──► audio/studio synth ──► mix ──► master ──► score.wav ──┐
                                                                                          ▼
                      headless Chromium ──► raw RGBA ──► ffmpeg (x264) ──────────────► film.mp4
```

Each shot is a span of time and a function that draws linear, HDR light into the frame; shots
overlap to dissolve. The post chain adds bloom, halation, anamorphic streaks, light shafts,
tonemapping, grading and film grain. The letterbox stays fixed. Captions are drawn
last, from a sub-pixel glyph cache, in each shot's negative space. The score reads the same
timeline, so a hit in the picture and in the music is the same number. The engine behind all this
is described in [The engine](engine.md).

The film changes style on purpose. The universe and the far future are rendered: plasma, particle
fields, ray-marched volumes and a black hole's lensing. Life and people, from the Cambrian seas to
the savanna and eleven millennia of civilization, are painted: layered silhouettes against
skies lit by one clear source. The space race is photographic 3D, built for scale.

## Scene by scene

- **Prologue** (`film/shots/universe.ts`): dust too faint to see, 170,000 motes of it, lit by a
  shell of light that each tick of the clock sends out through it, so the dark glitters in
  expanding rings behind the two opening lines. The focus travels through the motes. Cold and
  amber filaments appear where the rings pass through the thicker folds of dust.
  Through the riser the cloud collapses as a
  uniform sphere does, every mote arriving at once, and a lone point holds for the hush before
  the bang.
- **Big Bang, inflation, the first elements, first light**: one continuous medium, a ray-marched
  flight through a baked, tiling noise volume (`film/shaders/universe-plasma.glsl`), so the
  dissolves between the four shots are invisible. The bang is seen from inside: volumetric fire
  rushing past at 40 units a second, slowing as the expansion does, with embers drawn as the
  streaks they cover in each exposure. In inflation the same flight runs away exponentially and
  stretches the plasma into streams. The camera integrates its speed in the stretched
  coordinates so that a change in the stretch never reverses the flight. Protons and neutrons
  glow under a shallow lens. In one of the early fusion reactions a deuteron and a triton
  form a helium-4 nucleus and release a neutron. The thinning fog reveals a false-colour
  pattern inspired by the microwave background. The camera draws us into the cosmic web.
- **Cosmic web and the first galaxies** (`film/shots/dawn.ts`): a 112³ periodic Voronoi density
  volume (filaments where three cells meet), ray-marched at half resolution, with sprite stars and
  small galaxies (spheroids, clumpy irregulars, soft disks) placed on its nodes. A second noise
  volume breaks the filaments into knots. Objects fade as they cross the near plane. The flight
  through it ends at one galaxy, drawn by the same volumetric renderer as the Milky Way: it first
  shows as a blue, clumpy disk and grows its bulge, old stars and dust as the camera nears.
- **Milky Way** (`engine/components/galaxy.ts`): a barred spiral rendered as a volume. Its
  face-on structure (old stars, young stars, dust, H-II regions) is baked once into a map and
  ray-marched as a thin disk, so dust lanes darken only what lies behind them, with pink H-II
  knots along the arms' inner edges, an analytic bulge and nucleus, and 150,000 resolved stars on
  top, each dimmed by the dust in front of it. One camera carries across the dissolve from the
  cosmic web: it lands low over the disk as the theme arrives, then rises to a three-quarter
  view as the frame opens.
- **The solar nebula** (`film/shaders/nebula-cloud.glsl`): the cloud is a volume, a distance
  field of dust displaced by tiling 3D noise and marched with shadows towards a star cluster
  behind it, so the dust facing us is dark and its edges glow, as in the Eagle and Carina
  nebulae. Gas is teal near the stars and rose further out. A nearby star flares into a
  supernova; its blast wave is a shell that lights the gas it crosses and lags in dense dust,
  and the head of the tallest pillar contracts around an ember.
- **The Sun is born** (`film/shaders/sun-disk.glsl`): the ember becomes the protostar at the
  centre of a disk of dust in hydrostatic balance, flared, with a puffed inner rim. A table of
  optical depth from the star lets the rim and each ringlet shade what lies behind. Light sweeps
  outward at ignition; gaps deepen as worlds sweep them, each trailing a spiral wake, under a
  bipolar jet.
- **The Moon-forming impact** follows [a SWIFT simulation](../tools/assets/giant_impact/README.md)
  of Theia striking the proto-Earth at 45° and the mutual escape speed. Of the 61,139
  particles in that run, the film plays back about 20,000. The camera follows the remnant
  out and back to its second impact six simulated hours later. In
  [the renderer](../film/shots/moon.ts), each parcel glows according to its temperature
  and absorbs light from behind it. [A second pass](../film/shaders/ejecta.glsl) adds
  cooling crust at scales smaller than the simulation resolves.
- **The young Moon** begins with the reversed swell at 1:48.6. We cut from the simulation
  to an illustrative time lapse. The lens rises towards the plane of a
  [disk of hot debris](../film/shaders/lunar-disk.glsl). In the rotating frame of the
  growing Moon, the inner material overtakes it. The bells enter as the Moon reaches
  full size. Its apparent radius and position carry across the cut to the waterline.
- **The basin** appears twice. In [the storm](../film/shaders/basin.glsl) the camera rides the
  waves as a flash lights the rain and the headlands. Over a billion years into the future
  we see the same headlands surrounding a salt flat. The Sun takes the Moon’s place.
  The score brings back the wave with its low frequencies filtered out.
- **Planets** (`engine/components/planet.ts`): one shader for every era. The magma ocean's
  rifts follow the zero lines of smooth noise fields, so they meander, branch and gape into pools
  like fractures rather than forming a net of cells; the Snowball's ice carries the same kind of
  long curving leads, as Europa does. Clouds are weather: the noise they are read from is wound
  round storm centres in the mid-latitudes into spiral bands and fronts, thinned by climate zones
  (a cloudy equator, clear subtropics), eroded into cells at their edges, lit from the Sun's side
  and made to shade the ground beyond, with shadows that stretch towards the terminator. The air
  is a thin scattering shell in closed form: its optical depth per colour tints the disc by day,
  deepens to a bright limb, and is what the low Sun loses, so blue air gives orange terminators
  and Mars's dust gives blue ones. Water takes a wide, wind-roughened glint that climbs with the
  Fresnel reflection towards the limb; land takes relief shading from its height field. Under
  that, real present-day Earth from Natural Earth maps (bathymetry shelves, deserts, city lights
  from populated places and roads), impact dust and fires, a blast wave that tears the cloud
  deck away, and the Moon.
- **Life** begins at a field of black smokers on the floor of the first ocean
  (`film/shaders/vent.glsl`). A rod-shaped microbe divides, each daughter carrying away its
  own part of the interior texture. In the sunlit shallows, bubbles collect on
  [microbial mats](../film/shaders/mats.glsl) and lift through the water. The next cut
  jumps 1.7 billion years to ice reaching the tropics. In [the Cambrian sea](../film/shaders/cambrian.glsl)
  a shaft of light catches the edge of each moving plate on Anomalocaris as it passes the
  camera. The sound of waves arrives a little before we surface.
- **The shore and the plain** use a very low viewpoint. In [the shallows](../film/shaders/shore.glsl),
  a wave rolls back to reveal Tiktaalik bracing on its fins. The camera follows its head,
  then picks up [a predator](../film/shaders/dinosaurs.glsl) walking in the same direction.
  The stride sets the pace. Each planted foot moves back relative to the hips at exactly the
  walking speed. Behind it the herd and the setting Sun break up in the ripples on the lake.
  After the impact, the Sun comes up through the remains of a forest and lights the fur of a
  small mammal on a fallen trunk (`film/shaders/mammals.glsl`).
- **The observers** stand above a campfire as a meteor crosses the sky
  (`film/shaders/humans.glsl`). At `lookUp` the camera cuts to [an eye](../film/shaders/gaze.glsl).
  The iris fibres gather around the pupil as it opens. The sky and fire move across a curved
  reflecting surface in front of them. A blink takes the picture to black. On
  [the cave wall](../film/shaders/caves.glsl) a torch picks out first a large hand stencil,
  then a small one. The shader bakes rock height, slope and ochre into one texture, so the
  light can rake across the stone and cast moving shadows as the camera passes.
- **Civilization** compresses roughly eleven millennia into a sequence of changing light.
  The camera passes behind a palm on the way from a grain harvest to Uruk. From there,
  [the montage](../film/shots/civilization.ts) cuts on the musical beat. We get close enough
  to see the shadow of a reed on wet clay. The tablet fills the frame until the cut to Giza,
  where an entire procession fits in the same space. From the rooftops below the Acropolis we cut
  to a completed page in Mainz. Window light picks out the illuminated initial beside two
  columns of blackletter. The train crosses the viaduct, the Wright Flyer rises into
  a windy morning, Trinity lights the desert and night settles on Baikonur.
  Each change of chord introduces a date and a short line. The date and line arrive
  together, so even the brief cut to Trinity leaves time to read both.
  [A Python builder](../tools/assets/build_cities.py) models Uruk and the Athenian
  Acropolis and lights them in Blender Cycles. WebGL moves the foreground figures
  independently and reflects the riverfront in the rippling water at Uruk.
- **The space race** runs through [ascent](../film/shots/ascent.ts),
  [orbit](../film/shots/sputnik.ts) and [the landing](../film/shots/apollo.ts).
  The camera cranes up after the painted R-7 into the cloud over the
  pad, and the cloud dissolves into the ray-marched sky above it: the rocket bursts out of a moonlit
  stratocumulus deck (a height field of rounded cells, lit through the engine's physically based
  `Atmosphere`, its fire glowing inside the cloud), climbs across the face of the gibbous Moon on a
  long lens (the Moon really was ten days old that night), and at 45 km, in slow motion, its four
  boosters peel away in the "Korolev cross" over the curve of the Earth. In orbit over the night
  side (the real maps, moonlit cloud, the thin green airglow over the limb) the fairing splits
  (the stage and fairing are painted sheet metal in rings and gores, with rivet rows, soot streaks
  and frost where the oxygen tank chills the skin),
  Sputnik springs off with its antennas swinging out, and the camera eases round behind it in one
  slow arc as the Sun breaks over the limb through a dawn arc of red and blue that comes out of
  single scattering; through the glare the film dissolves to the other side, where the polished
  sphere blazes against the night, and the camera draws back and turns to the gibbous Moon beyond
  it. 1969: Eagle comes down on the Sea of Tranquility, a baked height field of craters of every
  size and scattered stones, the regolith lit with Lommel-Seeliger scattering and the opposition
  surge by a Sun 10.7° above the eastern horizon. A sheet of dust blows outwards until
  engine cutoff. The music opens into a chord. We hold on Eagle while Armstrong’s voice
  comes over the radio in NASA’s recording. On the first piano note the camera cuts to
  a low angle looking high into the western sky. Eagle falls out of focus as the lens
  tightens on Earth. We cut straight to a low orbit over the cities of today.
  [The aurora](../film/shaders/airglow.glsl) follows a folded band of latitude in a thin
  luminous shell. The ground stops the rays on the near side of the planet.
- **The far future** opens on a blue sunset in a [Martian canyon](../film/shaders/mars.glsl).
  Two travellers repeat the pose of the figures above the campfire. The camera lifts over
  the canyon rim. The seven stars of the Big Dipper move for 100,000 years at their
  Hipparcos proper motions on a north-up chart. The other 16,000 field stars are
  procedural. We return to the dry basin, then cut on the Sun’s disc. The red giant (`film/shaders/giant.glsl`) is traced in AU as granules within granules, from a handful
  of giant convection cells down to granulation only the close view resolves, with strong,
  reddening limb darkening; its atmosphere is integrated along each ray with absorption, so
  plumes glow at the limb and stay faint against the disc. Mercury and Venus are swallowed when
  the surface reaches their orbits, and the Earth is left a black disc veined with the glow of
  its melting crust, ringed by the last of its air. The planetary nebula
  (`film/shaders/pneb.glsl`) is a volume modelled on the Ring and the Helix, coloured by
  ionisation (He II blue, O III green, H-alpha red), with cometary knots and thin older shells
  traced analytically, brightest where the ray grazes them; the white dwarf is a sub-pixel point
  with a diffraction cross.
- **The end** (`film/shots/end.ts`) imagines one possible encounter between the Milky Way
  and Andromeda. Two disks share 74,000 test particles. The first pass throws tidal tails.
  When the inner disks overlap on the return pass, stronger drag brings the cores together.
  The camera follows the resulting starburst. The last stars are
  red and white dwarf embers that die on the score's bells. The black hole
  (`film/shaders/blackhole-trace.glsl`) is a Schwarzschild geodesic tracer: every ray is a null
  geodesic, integrated with RK4 in its own orbital plane (the Binet equation) with exact disk
  crossings, so the far side of the disk arches over the shadow and its underside shows below,
  inside a photon ring; the disk's light is shifted by its orbital speed and the hole's gravity.
  The camera banks across the bright side of the disk and settles on the shadow.
  The disk drains and cools, the hole shrinks as it evaporates while its Hawking glow runs from
  red to blue-white, and it ends in a point and an expanding shell of light whose photons thin to
  black.
- **The epilogue** brings the observer back at `lookBack`. The fire has gone out. The
  catchlight sits at the exact position of Earth in the returning view from Voyager.
  [Both shots](../film/shots/gaze.ts) share that position and the duration of the dissolve.
  On the final major chord, only the pale blue dot remains in the shaft of sunlight.
  "That moment is now." The closing credits follow in silence.

## Science and history

[Notes by scene](science-and-history.md) give the sources for the dates and reconstructions.
They also explain where the simulations end, how Earth is placed above the landing site,
and why the galaxy encounter has no fixed date.
