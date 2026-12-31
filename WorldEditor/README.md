# Jade Studio

Open `build/Jade Studio.app` on macOS. The first launch opens **Willow Creek**.
Press **⌘R** and walk north to enter the tea house. Walk south over the mat to
leave. The village and tea house are ready, and the bamboo grove is a draft.
The project is fully editable. File → Open Sample World opens a fresh copy.

To rebuild on another Mac, run `bash WorldEditor/build.sh --test` from the
repository root. This requires macOS 14+ and recent Apple Swift command-line
tools; it does not require a browser, Python, an Apple account, or an Xcode
workspace. It builds for the current Mac's architecture, signs locally, and
also creates `build/JadeStudio.zip`. The build folder is intentionally ignored
by Git. The app is not notarized for public distribution.

## Characters and trade

**File → Open Anji Village** opens a fresh editable world with five residents.
Cross the bridge and follow the east road to Bamboo Garden Lane. From west
to east the doors lead to Zhou’s workshop, Li’s office and Xiaoyu’s rental.
Chen Bo tends the plots until late afternoon, when he heads to the outskirts.
Xiaoyu visits the tea house in late afternoon and returns home at night.
Li checks her rental while she's out. Wang Mei runs the tea house all day.

**Cast → Add Anji villagers** places five editable residents in one undoable
operation. Existing names are skipped. Placement favors the tea house,
garden, workshop and property office when available, with village fallback.
In play, **拼** toggles pronunciation and **译** toggles English for both sides.
Revisit a resident for new topics. Introductions, conversation progress,
inventory and Li Ming’s rental agreement resume with your project in Studio.
Tour either rental for free, leave through the bottom doorway, or confirm
the rent and deposit and use **Go home** from the bag. After renting, ask
Zhou about the damaged boards (8 gold), then a study (24 gold). The choices
marked with a coin authorize payment; the other replies decline the work.

Each `Anji/*.txt` has ten greetings (first meeting, five repeats, then four
times of day) and eighteen six-line blocks (intro, ten everyday, three
neighbors, three personal, one work). Zhou has two additional job blocks.
Each block has a question and reply,
then two alternative responses with their own replies. Run
`python3 WorldEditor/Tests/check_anji.py` to check the source and compare
target words with the bundled curriculum. Editing a project never requires
editing these files; each character stores its own copy.

Open **Cast** (or the people icon) → **New Character**. Edit the profile,
layer clothing and hair, then add greetings and player questions. Use **Add
follow-up** on an exchange to make a choice appear only after its reply.
Each line has optional pinyin and English. Blank pinyin uses the system’s
Mandarin reading; override it for words with several pronunciations.
**Save Character** commits the entire sheet as one undoable edit.

- **Save & Place** starts a placement. Click a walkable tile. In **Cast**,
  **Place for** defaults to **All day**. Choose **Morning**, **Midday**,
  **Late afternoon**, **Night** or **Daylight** (all except night) to override
  just those times. Placing switches the canvas to the chosen period.
  You can also drag a character from the list. This moves the chosen shifts;
  it never clones a person. Dragging an existing sprite moves only the
  current shift. Double-click to edit, Delete to take that shift off duty.
- Use the arrows and walking icon under the portrait to preview four directions
  and the walk cycle. Each look generates its own frames automatically.
- In **Schedule**, select a time and map, then click a tile on the preview
  or choose **Off duty**. Use the time buttons in the toolbar to check it.
  In playtest, changing time starts a walk to the next shift. Villagers favor
  paths, use connected doors and travel lanes, and leave via an exit when off
  duty. If a destination is unreachable they stay put. Check for blocked
  tiles or missing return links if a villager can't make the trip.
  Publication omits shifts on drafts and characters without any ready shifts.
- **Shop** uses the merchant's perspective. **Sells for** is what you pay,
  **Buys for** is what you receive. Stock decreases when you purchase;
  selling replenishes it. Optional limits cap how many a merchant will buy
  per visit to the world, even if you leave and re-enter the shop.
- **Voice** lists all ElevenLabs voices automatically at startup when configured,
  with Chinese and Mandarin labels first. Use the refresh icon for new voices.
  Choose a voice (or enter its ID under **Advanced**), adjust speed, and click **Generate preview** to audition
  a line. This sends text to ElevenLabs and uses credits. Replay the last
  clip locally before leaving the tab. Only voice ID and speed are saved;
  playtest and mobile dialogue are text-based and make no voice API calls.
  The Mac editor accepts a session key or `ELEVENLABS_API_KEY`. The local
  `build/Jade Studio.app` also reads that setting from the repository’s
  ignored `.env`. Neither credentials nor `.env` belong in a world or bundle.

Try **File → Open Sample World** (or **Cast → Add sample · Lin Mei** and
**Save Character** in an older project). During daylight, enter the tea
house and walk north toward Lin Mei. Press **E** or **Space**, or tap
**Talk**, then choose a question or **Trade**. The **Buy** tab shows stock
and the price in gold for one item. **Sell** shows the items in your bag
the merchant accepts, their payouts and any remaining limits.

## 安顿下来 · A Place to Call Home

In Play, click the scroll beside the journal or press **Q**. Select **安顿下来**
and choose **去找李明**. Approach the speaker, press **E** and choose the
reply marked with a scroll. The quest log shows completed and current
objectives, travel shortcuts, rewards, vocabulary and past conversations.
Use **L** near furniture or materials to inspect or pick them up, **P** to
place the chair inside the cottage, and the usual seed and planting controls
in the yard. Touch players can use the matching on-screen actions.

The quest uses the existing Anji residents when available. Missing or
off-duty speakers can meet you in the yard. The cottage, yard, rewards and
progress are saved separately and never overwrite the edited project.
The gardening introduction unlocks the cottage plot and 王梅's shop; other
plots and merchants remain available for testing. Saved vocabulary carries
over through the word journal.

## Word journal

Hold **⌘** to outline words in dialogue, including your replies. **⌘-click**
a marked word, a map object or an item in the bag or shop to inspect it.
Click the bookmark to save or remove it. Open the book beside the bag
with **J**. Words are kept on this device across playtests, outside the
world file. On iOS, toggle **词** to look up dialogue words.

## Growing vegetables

Paint **Rich soil** for a field. In the sample village, find the field
southwest of the tea house. Its vegetables start ripe, so harvest a tile
first. You can also place any stage from **Crops** on rich soil to choose
the starting growth. On other ground these sprites remain decorative.

1. Press **I** or tap the bag and **Select** a seed. You start with one
   of each type, produce to sell and 100 gold. Buy more from Lin Mei.
2. Face the soil or stand on it. Press **F** or tap **Plant** to sow the
   targeted tile. You can also click or tap a specific adjacent soil tile.
   Select another seed in the bag or tap the seed chip to put it away.
3. The crop passes through five stages in real time. Approach a crop to
   see **生长中** (growing) or **收获** (harvest).
4. Press **F** or tap **Harvest** when ripe. One vegetable goes into your
   bag and the tile can be planted again.

Crops keep growing across map changes and while shopping. Crop growth and
the clock pause between Studio playtests.

## Resume a playtest

**Play** resumes your last position and progress. Use **World → Play from
Selected Map** to start at the selected map's spawn with the same progress.
Studio saves every 30 seconds, on Stop, and on quit. Each project path has
a separate local checkpoint in `~/Library/Application Support/Jade Studio/Playtests`.
**Save As** copies progress; moving or renaming the project outside Studio
doesn't move the checkpoint. Progress isn't part of a published world.

Your edited terrain and characters take priority. NPCs follow their current
schedules at the saved time. If your position is blocked, Studio looks for a
nearby walkable tile; if a map was removed it uses the selected map instead.
Plots that no longer exist or have been replaced use the new map's layout.

## Clock and daylight

Tap the jade satchel or press **I** for inventory. Desktop shows your balance,
location, date and time. On phones, only the satchel and clock stay on screen;
check your balance in inventory or at a shop. The joystick and action buttons
float over the map and become clearer while you use them.

Each visit starts on Monday 1st at the starting map's
preset: 08:00, 12:00, 17:00 or 21:00. The clock advances five minutes every
ten seconds of active play (48 real minutes per day), including in shops.
It carries across doors and pauses while the app is inactive.

Lighting, shadows and lamps fade between presets around 06:00, 10:00,
16:00 and 19:00. Those times also switch NPC schedules. In playtest, use
the toolbar's time buttons to jump within the current day. This doesn't
change your saved maps or advance crop growth, which uses real minutes.

## Importing prepared maps

Open the destination project, then choose **Maps → Import Maps (5)** below
**New Map**. Hover over the button to see the pending names. One click adds
the five **Cottages** as editable, unconnected drafts, opens the first one
and saves the current project. Existing maps, travel links and the starting
map are preserved. **⌘Z** undoes the batch and **⇧⌘Z** restores it.

The button appears only when there are new maps to import. On this Mac,
successfully imported IDs stay out of the queue even after a restart or a
rebuild. Failed saves leave the queue intact. For future deliveries, the
build bundles standalone `WorldEditor/Examples/*.jade.json` files that use
built-in art and no gates. Keep IDs stable across builds.

## Shaping an interior

Choose **New Map → Interior**. Start with **Empty canvas**, a rectangle,
an L, or a central room with two connected wings (minimum 12 × 8). On an
existing map, turn on **Interior walls** in the right inspector.

- With Terrain active, **E** removes the floor and walls, leaving empty,
  impassable space. **Cut out** does the same with **B** for brush or
  **R** for a rectangle. **Add floor** or any floor tile extends the
  house again. The timber follows every exposed edge. The first two rows
  of each section form the tall wall; shallow one- or two-row connectors
  stay open. Cutouts don't delete furniture, so move it when reshaping.
- **Draw wall** or choose any finish in **Walls**. Indoors, drag along a row
  for panels or down a column for a timber divider. Leave one floor tile
  unpainted for a one-tile passage. Exposed ends use the room's **Timber**
  rather than the wall covering. Shift-drag draws a straight
  line. **R** outlines a room. On an empty canvas, close the outline, pick
  a floor and press **G** inside it. Place the spawn on the floor with **S**.
- With Buildings active, **E** removes a drawn partition, revealing the
  original floor or empty space. Erasing an automatic outer wall cuts back
  the footprint. You can also select a cell with **V** and press Delete.
- Set **Wall finish** and **Timber** for the room. **Browse** opens the
  related asset groups. Paint either half of a wall to override just that
  panel. With snapping enabled, windows and hangings align to its base.
  They remain individually selectable. Hide Buildings to hide the frame.
- Select an unobstructed panel or floor tile with **V** to damage or
  repair it in the inspector. For larger areas use **Damaged walls** or
  **Damaged floors** in the library. **Use default** clears a wall override.
- Walls and cutouts block movement. Draw a travel zone with **T** on an
  edge tile to open the frame there. Leave floor beneath the entrance.
  Use the collision overlay and playtest to check the route.
- Choose furniture in **Assets** and pick a thumbnail under **Place facing**
  (front, right, back or left). Drag a thumbnail directly onto the map or
  stamp the chosen view. With **V**, select a placed piece to change its
  facing in the same panel or cycle it with the inspector's rotate button.
  Rotation uses the matching footprint unless you customized the collision.
- With **Snap** on, point just above or below the wall–floor seam to place
  the back edge of the furniture against the wall. Point higher to put its
  feet on the wall baseline, or lower to snap to the regular floor grid.
  Turn off **Snap** for pixel placement.
- **Night ambient light** under **Interior walls** brightens the room at night,
  even with no lamps. It fades in at dusk and out at dawn.

## Make a connected world

1. **⌘N** creates a project with one blank map. Pick a base (try Tea meadow or
   Honey pine) and dimensions in 24-pixel tiles. **⌘S** chooses a project file.
   Use `Your world.jade.json` somewhere **outside** the `LearnChinese` app
   source tree so drafts don't get copied into the game by Xcode.
2. Click or drag artwork from **Assets**. Paint the ground with **B**. Use
   **R** for rectangles, **G** for connected fill, **E** for the active layer's
   eraser, **I** or right-click for sampling. Shift-sample ignores objects.
   Adjust the brush with **[** and **]**. Erasing terrain restores the map
   base outdoors and cuts out empty space indoors.
   **Shift-drag** with a terrain brush to preview a straight stroke at any angle.
   Release to paint the line in one undo step. Paths blend into the grass,
   and water forms banks automatically. Paint deep water inside a pond to
   graduate the shallows into a darker centre.
3. Draw walls horizontally. Place matching windows/doors at the same baseline
   and a roof two rows above a 48-pixel wall. Matching pieces join automatically
   across a row. Use separate crowns, fields, eaves and corners to build taller
   roofs. For **V** selection, Shift-click adds or removes objects, Option-click
   cycles overlapping artwork, and dragging empty space selects a rectangle.
   **F** flips; arrows nudge one pixel, Shift-arrows one tile. **⌘D** duplicates.
   **⌘K** stores the selection as a prefab. Stamps are independent objects;
   map-specific travel zones and collision paint aren't copied with a prefab.
4. **C** paints blocked, open or inherited terrain. Water, deep water and
   cliff faces block by default. Paint bridge surfaces across water. Select a
   placed object to change its footprint relative to its bottom centre, layer,
   sorting offset, interaction text/point or light. Terrain overrides don't
   remove solid objects. Use **U** to paint elevation; stairs or slopes on
   either side of a step connect levels differing by one. **S** places a spawn.
5. **⇧⌘N** adds a second map. Use **Maps** to switch, group, rename, duplicate
   and mark maps ready. Select the starting map there. Press **T** and click
   a doorway or drag across a road. Pick the destination map, click its
   preview to set the arrival and choose **Two-way** for a linked return.
6. Choose the monitor/phone preset beside **Play**. **⌘R** starts or stops
   playtesting, including draft maps. Use WASD, arrows, or the phone joystick.
   **E** talks to a nearby villager. **L** inspects the nearest object, even
   when a villager is also in reach. Daylight changes during a test affect the
   playtest clock; changes made while editing set the map's default. Phone presets
   approximate a 393×852 point phone and its safe areas; the camera, movement,
   interactions and controls use the same view as published worlds.
7. **⇧⌘P** publishes only ready maps. The start must be ready. Resolve any
   blocked spawns/arrivals, overlapping or blocked zones, links to drafts and
   maps with no route from the start. These are structural checks, not proof
   every walking path works; walk the route before shipping.

**To play in LearnChinese:** save the publication as
`LearnChinese/Game/Maps/JadeWorld.json`. The next iOS build bundles it
automatically. In Settings, open **A Home on Qingwa Road → Worlds → Explore
published world**. After installing a build with Worlds support, you can also
AirDrop any publication JSON to Files and select **Open world from Files…** on
the title screen, without rebuilding. Files previews last for the session.
Exploration is separate from the story campaign; it never modifies story
saves, quest logic, NPCs or the six legacy background maps.

## Connecting roads and doors

For a two-tile road leaving the left edge, drag **T** over the two vertically
stacked tiles at the edge. Choose the other map. **Opposite edge** places
the arrival at the right edge, keeping the same rows where possible. If the
road sits higher or lower, click its **top** tile in the preview. Use the
expand icon for a larger grid or adjust X and Y. Coordinates start at 0.

- **Match tiles in order** preserves the row and column offset within the
  rectangle. The numbers show which tile lands where. **Two-way** uses this
  mapping in both directions. It creates the return zone automatically;
  use **Edit return** to work from that end. Moving either landing updates
  the other end. Delete or erase either zone to remove both, or switch to
  **One-way** to remove just the return. Undo restores both maps together.
- **Split by tile** separates up to 64 tiles into independent connections,
  preserving their routes. Each can then lead to a different tile or map.
- For a wide door with one landing, use **One-way** and uncheck **Match tiles
  in order**. Older zones keep that behavior. Draw a separate exit if it
  should return somewhere different. Changing spawn never moves a landing.
- A landing won't bounce you straight back. Step off the zone and back on,
  or turn and walk back out across the map boundary on a two-way road.
  Check every numbered tile for obstacles before publishing.

## Workflow notes

- **Elevation (U)**: **Raise** or **Lower** changes each tile once per stroke,
  even if a wide brush crosses it several times. Hold Option to reverse it.
  **Set level** paints an exact height from 0 to 8; Option resets to 0. Hover
  for the current height or enable **Show all height values**. The upper
  terrain supplies the edge material: grassy earth, sandstone, clay or rock.
  The collision overlay shows the footprint below a tall drop. Use a run of
  one-level steps for a climb, with a stair or slope at each change.
- The inspector's **Wind** setting is local to the current map, including
  playtest and publication. **Still** stops wind movement, **Light** (the
  default for new and older maps) adds occasional rustles, and **Breeze**
  and **Strong** increase sway. Fire, smoke and water keep their own timing.
- To frame a map, pan or zoom out and plant trees **below** the bottom edge.
  The editor shows the off-map part faintly. Click the faded trunk with **V**
  to move it or press Delete; **E** erases on the current object layer.
  Objects and prefabs have a 12-tile working margin (more for oversized
  imports). Only the part inside the map appears in play. The playable
  area, terrain and travel grid stay the same size.
- **Giant trees** includes a tall, open **Giant jade bamboo** and a wider
  **Golden bamboo screen**. Both respond to the map wind. **F** mirrors them.
- Paint any of the seven meadow surfaces, then use **Grass detail** in the
  map inspector to set **Short**, **Natural** or **Lush** growth. **Shuffle**
  changes the pattern of grass patches without repainting tiles or moving
  objects. Both settings support undo and persist in saves and publications.
- Paint **Rich soil** under crops. Adjacent cells share furrows, with a rounded
  earth edge against grass. Diagonally touching plots stay separate. Rough
  swatches in the library are previews; the inspector shows the full tile.
- Morning and late afternoon cast longer shadows in opposite directions.
  At night, use lights on objects to illuminate nearby ground and buildings.
  Set a light to activate only at night to keep midday unlit by that source.
- Pinch or scroll to zoom, two-finger scroll to pan (⌘-scroll zooms),
  Space-drag or middle-drag to pan, **0** to fit, **⌘'** for the grid,
  **⌘;** to toggle snapping, **⌘Z / ⇧⌘Z** for undo/redo. Click the canvas
  first when leaving a text field. The side and lower panels are resizable.
- Right-click an asset for favorites and collection membership. Create
  collections with the folder button. Import sprites, rectangular tilesets or
  looping animations using **⌘I** or by dropping a PNG. Sheet frames run
  left-to-right, then top-to-bottom, with no gutters; up to 256 frames,
  each at most 1024×1024. Terrain scales to 24×24; objects keep native size.
  The built-in terrain and architecture have special joining rules. Custom
  sheets use individual tiles or animation frames, not inferred join rules.
- The project contains imported PNGs, favorites, collections, prefabs and
  drafts. Saves are atomic and autosave follows edits after 1.25 seconds.
  Before the first explicit save, recovery files live in
  `~/Library/Application Support/Jade Studio/`. Use **File → Reveal Project**.
  A publication is a filtered copy; reopening it cannot recover excluded data.
- `LearnChinese/Game/WorldKit` is shared Swift source. `JadeModel.swift`
  defines version 1, stable map IDs, row-major terrain, object and gate data,
  and optional-purpose string properties on objects and maps for future
  gameplay. `JadeNavigation.swift` and `JadeRenderer.swift` are used by the
  shared `JadePlayView`. No authored environments are flattened.
- To regenerate the **built-in** atlas, install Pillow and run
  `python3 -B Tools/JadeArt/build.py`, then rebuild both apps. Keep existing
  asset IDs stable. `Tools/JadeArt/traveler.py` draws the playable character
  at one sprite pixel per world pixel, independent of the story sprites.
  To exercise native pointer dispatch and generate the
  editor preview after `--test`, run
  `build/JadeChecks "$PWD/build/Jade Studio.app" --window`.
