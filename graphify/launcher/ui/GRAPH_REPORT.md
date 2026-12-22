# Graph Report - project  (2026-12-22)

## Corpus Check
- 6 files · ~1,883 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 53 nodes · 115 edges · 9 communities (8 shown, 1 thin omitted)
- Extraction: 49% EXTRACTED · 51% INFERRED · 0% AMBIGUOUS · INFERRED: 59 edges (avg confidence: 0.8)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- tests/launcher_smoke.gd
- harbor.gd
- frontdesk.gd
- _box
- _ready
- _dispatch
- _ready
- _animate
- _layout

## God Nodes (most connected - your core abstractions)
1. `_ready()` - 8 edges
2. `_ready()` - 8 edges
3. `_box()` - 7 edges
4. `_round()` - 7 edges
5. `_landscape()` - 7 edges
6. `_object()` - 6 edges
7. `_beam()` - 6 edges
8. `_boat()` - 6 edges
9. `_palm()` - 6 edges
10. `_dispatch()` - 5 edges

## Surprising Connections (you probably didn't know these)
- `_ready()` --calls--> `_button()`  [INFERRED]
  frontdesk.gd → frontdesk.gd  _Bridges community 4 → community 2_
- `_ready()` --calls--> `_dispatch()`  [INFERRED]
  frontdesk.gd → frontdesk.gd  _Bridges community 4 → community 5_
- `_ready()` --calls--> `_layout()`  [INFERRED]
  frontdesk.gd → frontdesk.gd  _Bridges community 4 → community 8_
- `_ready()` --calls--> `_animate()`  [INFERRED]
  harbor.gd → harbor.gd  _Bridges community 6 → community 7_
- `_ready()` --calls--> `_boat()`  [INFERRED]
  harbor.gd → harbor.gd  _Bridges community 6 → community 1_

## Import Cycles
- None detected.

## Communities (9 total, 1 thin omitted)

### Community 0 - "tests/launcher_smoke.gd"
Cohesion: 0.33
Nodes (3): _run(), ck(), settle()

### Community 1 - "harbor.gd"
Cohesion: 0.36
Nodes (5): _boat(), _colored(), _sand(), _sand_point(), _tri()

### Community 2 - "frontdesk.gd"
Cohesion: 0.38
Nodes (4): _boxstyle(), _button(), _call_core(), _core_ready()

### Community 3 - "_box"
Cohesion: 0.57
Nodes (7): _box(), _landscape(), _material(), _object(), _pebble(), _round(), _stall()

### Community 4 - "_ready"
Cohesion: 0.33
Nodes (6): _add_to(), _apply_motion(), _panel(), _ready(), _text(), _toggle_motion()

### Community 5 - "_dispatch"
Cohesion: 0.47
Nodes (6): _dispatch(), _end_action(), _feedback(), _open_folder(), _process(), _root_dir()

### Community 6 - "_ready"
Cohesion: 0.67
Nodes (4): _beam(), _dock(), _palm(), _ready()

### Community 7 - "_animate"
Cohesion: 0.67
Nodes (3): _animate(), _compose(), _process()

## Knowledge Gaps
- **1 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.