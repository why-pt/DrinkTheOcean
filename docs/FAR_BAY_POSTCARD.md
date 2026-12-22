# Открытка Дальней бухты

Two actual landmark compositions on the eastern mainland. Inspect the
old landing from its existing overlook, then cross the short track to the
net shed, or take the two in reverse. Two people may split the frames; alone,
neither frame has a deadline. Finish both for a single **6 tokens** for the
shared world. This is separate from survey stamps, courier work and the
tourist photo at the register.

| Frame | Camera stand X/Z | Subject X/Z | Subject height over ground |
| --- | --- | --- | --- |
| Сломанный причал | 47.20 / 49.24 | 51.92 / 51.55 | 0.61 m |
| Домик сетей | 49.70 / 68.30 | 53.20 / 72.10 | 1.45 m |

The route around the high-tide inlet is 22.9 m between frames, and the
approach from the east survey was checked against full-rank obstacles.
The rules verify terrain visibility, not arbitrary future visual props,
so keep the shot corridors free of new tree or building placement.

Walk into either marked frame and hold **C** while the subject is centered.
A brief shutter flash marks an accepted frame, and the world shows both
captures. It does not write screenshot files. There is no loading screen
or mandatory second player.

`main.gd` displays the live focus ring; `Session` verifies it using the
pure `isle_photo_postcard.gd` rules. Integration details:

* Persistent state is **one mask** (0..3), default 0. On load call
  `Postcard.initial(saved_mask)`. Do not save partial lens progress,
  player identity, capture images, or clock ticks with that mask.
* When near a marked frame, show `Postcard.focus(site, camera_position,
  -camera.global_basis.z)` locally; the returned target and angle feed
  the reticle. The maximum accepted angle is 13°, in 3D.
* While the shutter is held, send fresh aim samples about every 100 ms.
  On the host, use the admitted player's stable slot, **real current
  authoritative X/Z and foot Y**, host monotonic milliseconds, and grounded
  status. Build the eye point using `player_eye`. Only the aim direction
  is supplied by the player. `sample` allows 150 ms credit per sample,
  resets after a 280 ms gap or losing aim, and needs 1050 ms of continuous
  focus. Stop/cancel on release, menu, or disconnect.
* The returned `recorded` bit indicates a committed new frame in memory.
  Apply the returned tokens to the shared wallet **in the same host save
  transaction as the new mask**; on write failure restore both. No
  reward for repeated captures, solo/duo uses the same fixed reward.
  UI confirmation should show a flash or thumbnail placeholder rather than
  imply a real screenshot file was saved.

QA: `godot --headless --path . --script res://tests/isle_photo_postcard.gd`.
Checks the actual high-tide trail, terrain visibility from the whole
standing ring, focus loss/gaps, both completion orders, both players
shooting different frames in parallel and racing for one frame.


## Compatibility and saves

Release wire protocol is **25** because live shoreline intake changed
which locations accept E. Both players must use preview.7; preview.6
(wire 24) is rejected with a clear upgrade message, in either direction.
The host advertises photo support and current mask through an optional
`_postcard_v1` key in a temporary copy of the market RPC dictionary, not
in the economy model or the save. `Session/IslandPostcard` sends progress
only to peers who use the advertised feature.

Schema **21** saves use a separate `.v21.0.save` / `.v21.1.save` pair.
Opening v19/v20 on the newer build preserves titles, money and progression,
starts the new postcard at zero, and leaves original checkpoint files
unchanged. If preview.6 later advances its older copy, it cannot overwrite
either v21 checkpoint or a newly named v21 world's title. After a v21
checkpoint, a damaged newest copy can only fall back to another healthy v21
copy; don't reinterpret the older timeline as the same current world.

## Additional QA

* `tests/isle_photo_postcard_coop.gd`: two actual ENet peers, two viewpoints,
  on-disk write fault, offsite shooting denied, exact reward and rejoin.
* `tests/isle_photo_postcard_main.gd`: native display required; real Main
  camera and C input, wrong aim/release, solo completion, save/reload.
* `tools/postcard_qa/mixed_postcard_peer.gd`: run the same absolute script
  under both builds with `-- host|client PORT legacy|modern`; basic ordinary
  co-op trade tested in both mixed directions on loopback.
* `tools/postcard_qa/postcard_downgrade_fixture.gd`: use a **fresh separate
  XDG_DATA_HOME** and run `seed` on .6, `modern` on .7, `downgrade` on .6,
  then `check` on .7. Verifies protected modern checksums/title after
  actual legacy writes, followed by modern alternating-copy recovery.

## Photo feedback

The viewfinder gives a directional cue when the subject is off-center and
shows authoritative accumulation on the focus bar. Confirmation arrives only
after the world sets that frame's mask bit. For an active, aligned shutter at
the matching spot, it gives a brief shutter flash; any teammate sees a small
nonblocking receipt with the captured subject and progress instead of a
full-screen flash. The fixed camera above the physical photo sign gives a
short, depth-tested optical reflection, without adding a light or posing
either avatar. It does not change hands, held objects, carried cargo or
camera angle. Failed saves and resuming completed worlds never replay
the effect.

`tests/postcard_shutter_visuals.gd` covers partial/failed exposures, unrelated
teammate acceptance, same-frame acknowledgement, duplicate snapshots and
rejoin. `tools/postcard_qa/capture_postcard_visual.gd` runs on a native
display with `OUTPUT_DIRECTORY baseline|modern UDP_PORT`, takes the same
five actual first-person frames and uses a real ENet peer for the partner
capture. This fixture writes screenshots; ordinary gameplay does not.
