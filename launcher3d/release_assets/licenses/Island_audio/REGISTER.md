# Drink The Ocean — cash register and shop sounds (audio patch)

All external source recordings used here are explicitly **CC0 1.0 Universal**. Authors' own asset pages link to the [dedication and terms](https://creativecommons.org/publicdomain/zero/1.0/). Public original downloads require no account. No other catalog previews, music, voice recordings or AI-generated audio are used. Files listed below may be included in the repository as well as the playable build. No artist endorsement is implied.

## Sources actually used

- **artisticdude**, [RPG Sound Pack](https://opengameart.org/content/rpg-sound-pack), [author's ZIP](https://opengameart.org/sites/default/files/rpg_sound_pack.zip), SHA-256 `f80754a9c04854e30c9da89d0186540ad097309d98b41387b6e83029e2601421`. Files under `RPG Sound Pack/inventory/`: `wood-small.wav`, `metal-ringing.wav`, `cloth.wav`, `coin2.wav`.
- **rubberduck**, [100 CC0 SFX #2](https://opengameart.org/content/100-cc0-sfx-2), [author's ZIP](https://opengameart.org/sites/default/files/sfx_100_v2.zip), SHA-256 `0fc61b4494e2e893c0c015ced4877b3f689c7d84a48cb61daecd7ddb52db797b`. Used `sfx100v2_lock_open_01.ogg`.
- **Kenney Vleugels** (Kenney), [50 RPG sound effects](https://opengameart.org/content/50-rpg-sound-effects), also [RPG Audio](https://kenney.nl/assets/rpg-audio), [author's OpenGameArt ZIP](https://opengameart.org/sites/default/files/RPGsounds_Kenney.zip), SHA-256 `3ae398ad63e293f9c450bda22d5d81c3af69c74df66fc1400f33c012c0bbc231`. Used `OGG/bookClose.ogg`; its `license.txt` also specifies CC0.

## Edits / output

All edits: downmix to mono, pitch by resampling where indicated, high- and low-pass filtering, trim, short free-of-click fades, mix and normalize. Final one-shots are nonlooping PCM16 WAV, 44.1 kHz; no package dependencies or network traffic at runtime.

| Asset | What plays | Specific edits | Duration | Peak | SHA-256 |
|---|---|---|---:|---:|---|
|cash_sale.wav|A mechanical release and a single ring|artisticdude wood-small and rubberduck lock_open at 0/31 ms (0.82× and 0.91× speed); artisticdude metal-ringing at 95 ms (0.83×), roll off above 5 kHz|0.654 s|−7 dBFS|1100b55384be81d183e37ee2499084baa87d3990a00905e23c80e739e27d6a6d|
|cash_collect.wav|A pouch movement with a handful of coins; no bell|artisticdude cloth at 0 ms, coin2 at 23 ms (0.74×), gentle waveform compression and 4.5-kHz rolloff|0.533 s|−8.5 dBFS|0a3240eabd5f3e1aceb624923b81c794958f22eae607dbf4ec8a739ddfbd9d05|
|shop_purchase.wav|Wooden acknowledgement and two rising rings|Kenney bookClose at 0 ms; two edits of artisticdude metal-ringing at 52/159 ms played at 0.65×/0.82× and filtered to 4.3/4.7 kHz|0.559 s|−8 dBFS|516fb69d4534ae6c4680c8cd45291ab7891fd4505148806ca03a9d8f0c049a11|

## Selection and validation

- Compared the actual decoded recordings (time envelope, spectral energy, ring tails), not filenames. In the RPG pack, basic `coin.wav` and `coin3.wav` have 94%/83% of their energy above 6 kHz. `coin2.wav` has 66%, with a longer, multi-impact envelope. Kept its middle burst and reduced >6 kHz energy to **2.4%** in the collection sound. This leaves an audible distinction from the isolated cash bell.
- Also assessed StarNinjas's [12 Coin Sound Effects](https://opengameart.org/content/12-coin-sound-effects), CC0, not included. Candidate 7 was exceptionally short and high (0.10 s, spectral peak ~14.36 kHz); candidates 2, 5 and 12 had ≥92% energy above 6 kHz. None was needed in the mix.
- rubberduck's `metal_01` peaks around 7.1 kHz, whereas artisticdude's `metal-ringing` peaks near 3.5 kHz before transposition. Selected the latter for a less piercing (and separate) sale/upgrade ring. The shop denial uses Kenney's `bookClose`, with principal energy near 262 Hz before transposition, not another high-frequency clang.
- The three included files and one unshipped rejection prototype were independently decoded and checked for expected durations/channel count, finite values, true silent endpoints and headroom. Numeric checks only; play by ear on actual Windows output in the integrated game before final mix sign-off.
