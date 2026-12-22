# Graph Report - win_launcher  (2026-12-22)

## Corpus Check
- 9 files · ~5,688 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 104 nodes · 265 edges · 11 communities (6 shown, 5 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 35 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- install
- testing.T
- source
- bundled_test.go
- releasepack/main.go
- platform_windows.go
- win_launcher/main.go
- Выпей океан — проверяющее ядро 3D-лаунчера Windows x64, v0.2.0-preview.11
- main
- drinktheocean/launcher

## God Nodes (most connected - your core abstractions)
1. `install()` - 18 edges
2. `run()` - 14 edges
3. `inspect()` - 13 edges
4. `TestInstallAndKeepOlder()` - 11 edges
5. `TestFilesystem()` - 11 edges
6. `source` - 9 edges
7. `openPlainDir()` - 9 edges
8. `expectedError()` - 9 edges
9. `TestRefuseBeforeCommit()` - 9 edges
10. `decodeRelease()` - 8 edges

## Surprising Connections (you probably didn't know these)
- `TestOfflineVerifyAndSameSizeCorruption()` --calls--> `run()`  [INFERRED]
  launcher11_staging/source/tools/win_launcher/bundled_test.go → launcher11_staging/source/tools/win_launcher/main.go
- `TestOfflineNoFeedOrUnexpectedFolders()` --calls--> `run()`  [INFERRED]
  launcher11_staging/source/tools/win_launcher/bundled_test.go → launcher11_staging/source/tools/win_launcher/main.go
- `TestIsolatedUniqueLogs()` --calls--> `newLogPath()`  [INFERRED]
  launcher11_staging/source/tools/win_launcher/bundled_test.go → launcher11_staging/source/tools/win_launcher/main.go
- `TestWindowsJunctionRefused()` --calls--> `openPlainDir()`  [INFERRED]
  launcher11_staging/source/tools/win_launcher/junction_windows_test.go → launcher11_staging/source/tools/win_launcher/main.go
- `TestBadMetadata()` --calls--> `decodeRelease()`  [INFERRED]
  launcher11_staging/source/tools/win_launcher/main_test.go → launcher11_staging/source/tools/win_launcher/main.go

## Import Cycles
- None detected.

## Communities (11 total, 5 thin omitted)

### Community 0 - "install"
Cohesion: 0.20
Nodes (18): decodeRelease(), dirEntries(), inspect(), install(), launch(), newLogPath(), openPlainDir(), openPlainFile() (+10 more)

### Community 1 - "testing.T"
Cohesion: 0.32
Nodes (12): offlineFixture(), TestOfflineNoFeedOrUnexpectedFolders(), TestOfflineVerifyAndSameSizeCorruption(), TestWindowsJunctionRefused(), folder(), expectedError(), makeFix(), TestBadMetadata() (+4 more)

### Community 2 - "source"
Cohesion: 0.29
Nodes (6): bounded(), config(), newSource(), pull(), TestTransportPolicy(), source

### Community 4 - "releasepack/main.go"
Cohesion: 0.22
Nodes (3): Asset, Envelope, Manifest

### Community 8 - "Выпей океан — проверяющее ядро 3D-лаунчера Windows x64, v0.2.0-preview.11"
Cohesion: 0.40
Nodes (4): Выпей океан — проверяющее ядро 3D-лаунчера Windows x64, v0.2.0-preview.11, Для Ефима/Влада: включение канала (перед выводом на реальные ПК), Как это работает, Что реально проверено

### Community 9 - "main"
Cohesion: 0.67
Nodes (4): fresh(), loadKey(), main(), prepare()

## Knowledge Gaps
- **1 isolated node(s):** `drinktheocean/launcher`
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 20 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **5 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `install()` connect `install` to `testing.T`, `source`, `win_launcher/main.go`?**
  _High betweenness centrality (0.042) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `install()` (e.g. with `TestFilesystem()` and `TestInstallAndKeepOlder()`) actually correct?**
  _`install()` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `drinktheocean/launcher` to the rest of the system?**
  _1 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Why does `source` connect `source` to `install`, `testing.T`, `win_launcher/main.go`?**
  _High betweenness centrality (0.038) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `run()` (e.g. with `TestOfflineNoFeedOrUnexpectedFolders()` and `TestOfflineVerifyAndSameSizeCorruption()`) actually correct?**
  _`run()` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Why does `run()` connect `install` to `testing.T`, `source`, `win_launcher/main.go`?**
  _High betweenness centrality (0.032) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `inspect()` (e.g. with `TestFilesystem()` and `TestInstallAndKeepOlder()`) actually correct?**
  _`inspect()` has 2 INFERRED edges - model-reasoned connections that need verification._