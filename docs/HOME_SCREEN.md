# Home screen: Active Squad & Rift Gate

Built from Luke's mockup and art sheets of 16 Dec 2026 (kept in
`assets/ui/source/`, not exported). Godot, not React: the game's menus are
Godot Controls (`src/meta/main_menu.gd`).

## Layout (720-wide portrait, `MainMenu.MENU_SCALE_SIZE`)

| Mockup element | Node / code |
|---|---|
| Top HUD: avatar, level, XP bar, trophies, gold, gems, settings | `_build_top_bar` (unchanged), currency icons now kit art |
| Stage banner "STAGE 1: SHATTERED CROSSING", "0 / 200 TO THE NEXT STAGE", trophy marker | `_stage_banner` (`StageBanner`, `ArenaName`, `TrophyBar`, `NextStageMarker`) |
| Quests, Road (left); Chests, Ranks (right) | `_side_button`, kit icons `icon_quests`, `icon_road`, `icon_chests`, `icon_ranks` |
| Courtyard, Rift Portal, torches, squad, "ACTIVE SQUAD · RIFTWARDENS" | `HomeCourtyard` (`src/meta/ui/home_courtyard.gd`) behind the Home page |
| Victory rewards ribbon | `_rewards_preview` (kit icons) |
| 5-card active deck row | `_deck_strip` (CardTile, portraits from the new art) |
| PLAY + "Trophy Battle · 30 Waves · Shattered Crossing" | `KitButton.make("button_play")`, `ModeInfo` |
| Bottom nav Home / Units / Battle / Clan / Shop | `MenuNavBar`; Battle, Clan, Shop icons are kit art |

## The courtyard

`assets/ui/home/courtyard.jpg` (756 x 1058) is the mockup's painted scene
with the squad and HUD removed by `tools/build_home_courtyard.py` (GrabCut +
OpenCV shift-map inpainting; needs `opencv-contrib-python-headless`). It is
fitted to the width and pinned to the top; its last 210-row cobblestone tile
repeats on taller screens. Positions are in picture pixels:

- `PORTAL_RECT` the portal opening: `rift_portal.gdshader` adds a turning,
  pulsing violet vortex over it, and sparks rise from it.
- `TORCHES` two flickering warm light pools.
- `FORMATION` the V: deck slot 1 centre front, 2 back left, 3 front left,
  4 front right, 5 back right (feet and height). The squad always shows
  `profile.deck`, so it follows deck edits.

Taps: a unit (`SquadMember`, body ellipse hit area) hops and opens its
`UnitInspector`; the portal opens the Battle tab's stage road
(`MainMenu.open_stage_select`). Reduce motion stops the breathing, hop,
vortex, sparks and flicker.

## Art pipeline

`tools/slice_ui_kit.py --squad … --dir8 … --kit …` keys the slate-blue sheet
background (flood fill from each box edge, halos un-mixed) and writes:

- `assets/units/<faction>/<id>/<id>_hero.png` Home squad poses (UnitArt.hero).
- `assets/units/<faction>/<id>/dir8/<id>_<dir>.png` 8 directions, order
  down, down_right, right, up_right, up, up_left, left, down_left
  (`UnitArt.DIRECTIONS_8`, `texture_8`, `direction_8(vector)`). 256 px canvas,
  feet on y 232. Not used in battle yet, so excluded from the web export.
- 4-view battle art + portraits for units that had none (Bellows Brute,
  Bramble Hound, Hex Scribe). Pip and Sporeling keep their earlier art.
- `assets/ui/home/*` portal, archway, torches, banners, pedestal, plaque,
  crates, lanterns (spare props for later scenes).
- `assets/ui/kit/*` trophy, gold, gem, XP, keys, 4 faction emblems,
  6 chests, PLAY / BATTLE plates, nav and lobby icons, 4 world sprites.

`UiKit` looks the kit up; `MenuIcon`, `FactionEmblem` and `ChestView` use it
and fall back to their drawn shapes when a file is missing.

## Notes and open points

- All five squad names are real card IDs: `ig_tinkerer_pip`,
  `ig_bellows_brute`, `vw_bramble_hound`, `vw_sporeling`, `ac_hex_scribe`.
- The starter deck is unchanged (Pip, Sporeling, Bellringer, Censer Bearer,
  Dawn Lancer). The mockup's squad shows once those five are in the deck;
  screenshots use `capture_menu.gd --mockup`.
- Two sheets draw Hex Scribe differently (masked hooded scribe vs. a
  purple witch girl) and Bellows Brute differently (steel-blue vs. bronze).
  Home uses the squad sheet; battle views use the 8-direction sheet.
- The kit's icon labels don't match their pictures (swords say UNITS, the
  bag says HOME). Icons are mapped by picture. The kit has no house or card
  icon, so Home and Units stay drawn.
