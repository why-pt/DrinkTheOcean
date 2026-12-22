# Mainland development
Three fixed lots sit off the established mainland paths: Western Terrace
(`-25,40`), Green Lowland (`9.5,53.8`), and East Slope (`26.4,49.5`).
The sign at each lot is the interaction point. The current trade loop in
the starter harbor doesn't change.

Survey the corresponding district at its existing milestone. At the lot
sign, the shared plot plan can approve one action at a time: clear for 8
tokens, then choose a cottage (26), café (45), or restaurant (72). The café
adds 8 percentage points to buyer arrivals; the restaurant adds 16.
Cottages are visible residential buildings, but aren't part of the initial
ferry/home capacity model. There is no random free placement, demolition, or
building over another player.

`Session.lot_near(at)` identifies a sign in reach. `lot_quote(id)` describes
its surveyed/cleared/building state, fees and available actions.
`lot_action_local(id, kind, expected_revision)` sends an authoritative
request. The requester receives `lot_result(id, ok, message)` after the
authoritative world update. Kind 0 is clearing, and 1–3 are the buildings.
The host checks its actual player positions, exact funds, survey and
expected revision. Clearing and purchasing can each happen only once;
failed disk commits restore both plot and funds.

The authoritative plot state was introduced in wire 24 / save schema 20.
Preview.7 uses wire 25 and save schema 21, retains previous plots, and stores
three monotonic stages: raw 0, cleared 1, cottage 2, café 3, or restaurant 4.
A preview.5 (schema 19) save gains three raw plots and keeps previously
surveyed districts. The legacy trade and classic saves keep their original
progression.

Test: `godot --headless --path . --script res://tests/isle_build_lots_coop.gd`.
The two real ENet peers use an isolated user data dir; set
`EVREI_TEST_PORT` when needed. The test verifies competing clear/builds,
offsite/stale/insufficient funds/occupancy checks, save rollback, schema
migration and collision synchronization.
