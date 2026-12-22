# Ferry checkpoints
Format 1 is an optional `ferry_state` field within world schema 20, on the host
only. A blank world starts idle. Existing schema 19 and earlier schema 20
files lack a live manifest and resume with the existing resident roster and
an idle ferry. A malformed present record rejects that copy, allowing the
normal alternating-save fallback. No port, guest or real-world clock is
consulted during recovery.

The checkpoint contains phase, elapsed budget represented as remaining/total
milliseconds, trip number, next ticket ID, the manifest, check-in queue and
unused check-in service clock. The queue includes each person's walk total
and remaining time. Packed integer rows keep a worst-case queue comfortably
under the existing save-size cap. The normal resident roster and outstanding
ticket suffix are written in the same file revision; checking in a person
removes their ticket as it increases that roster. Recent visual IDs are not
saved since they only animate the transition to the already-saved home.

In the host's session rehydrate block, use this after loading tourism,
ship level and the resident roster, before publishing any world snapshot:

```gdscript
ferry_cycle = FerryCycle.recover(saved.get("ferry_state"), residents.size(), tourism, resident_ship_level) if trade_mode else FerryCycle.start()
resident_voyage_ms = int(ferry_cycle.left_ms) if int(ferry_cycle.phase) == FerryCycle.APPROACH else 0
```

Continue from the loaded milliseconds using host simulation delta; don't
apply the time spent outside the game or synthesize new people on load.
Session close persists the current checkpoint before clearing memory.
Normal world saves and resident settlements share the atomic writer. A
crash or killed process can only resume the last valid checkpoint; for
more frequent protection, checkpoint phase transitions, not every frame.

Godot regression: `godot --headless --path . --script res://tests/isle_ferry_save.gd`.
Use a fresh user-data directory; `EVREI_TEST_PORT` allows overriding the port.
The test requires the Session recovery call above, tests actual host
restart at berth/check-in, corrupt and missing legacy data, and file size.
