# Graph Report - gograph  (2026-12-22)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 99 nodes · 261 edges · 11 communities (9 shown, 2 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 35 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- main_test.go
- releasepack/main.go
- testing.T
- source
- platform_windows.go
- main.go
- os.Root
- install
- folder
- run
- drinktheocean/launcher

## God Nodes (most connected - your core abstractions)
1. `install()` - 18 edges
2. `run()` - 14 edges
3. `inspect()` - 13 edges
4. `TestFilesystem()` - 11 edges
5. `TestInstallAndKeepOlder()` - 11 edges
6. `source` - 9 edges
7. `expectedError()` - 9 edges
8. `TestRefuseBeforeCommit()` - 9 edges
9. `openPlainDir()` - 9 edges
10. `fixture` - 8 edges

## Surprising Connections (you probably didn't know these)
- `TestIsolatedUniqueLogs()` --calls--> `newLogPath()`  [INFERRED]
  bundled_test.go → main.go
- `TestOfflineNoFeedOrUnexpectedFolders()` --calls--> `run()`  [INFERRED]
  bundled_test.go → main.go
- `TestOfflineVerifyAndSameSizeCorruption()` --calls--> `run()`  [INFERRED]
  bundled_test.go → main.go
- `TestWindowsJunctionRefused()` --calls--> `openPlainDir()`  [INFERRED]
  junction_windows_test.go → main.go
- `TestBadMetadata()` --calls--> `decodeRelease()`  [INFERRED]
  main_test.go → main.go

## Import Cycles
- None detected.

## Communities (11 total, 2 thin omitted)

### Community 0 - "main_test.go"
Cohesion: 0.13
Nodes (4): offlineFixture(), TestIsolatedUniqueLogs(), TestOfflineNoFeedOrUnexpectedFolders(), TestOfflineVerifyAndSameSizeCorruption()

### Community 1 - "releasepack/main.go"
Cohesion: 0.15
Nodes (7): fresh(), loadKey(), main(), prepare(), Asset, Envelope, Manifest

### Community 2 - "testing.T"
Cohesion: 0.41
Nodes (9): TestWindowsJunctionRefused(), expectedError(), makeFix(), TestBadMetadata(), TestFilesystem(), TestInstallAndKeepOlder(), TestRefuseBeforeCommit(), TestRefuseLinks() (+1 more)

### Community 3 - "source"
Cohesion: 0.29
Nodes (6): bounded(), config(), newSource(), pull(), TestTransportPolicy(), source

### Community 5 - "main.go"
Cohesion: 0.29
Nodes (5): sameFiles(), strict(), syncWrite(), asset, envelope

### Community 6 - "os.Root"
Cohesion: 0.53
Nodes (4): launch(), openPlainFile(), verifyBundled(), verifyFile()

### Community 7 - "install"
Cohesion: 0.80
Nodes (4): decodeRelease(), inspect(), install(), release

### Community 8 - "folder"
Cohesion: 0.50
Nodes (3): dirEntries(), folder(), sequences()

### Community 9 - "run"
Cohesion: 0.67
Nodes (4): main(), newLogPath(), openPlainDir(), run()

## Knowledge Gaps
- **1 isolated node(s):** `drinktheocean/launcher`
  These have ≤1 connection - possible missing edges. (Counts symbols only; 16 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **2 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `install()` connect `install` to `releasepack/main.go`, `testing.T`, `source`, `main.go`, `os.Root`, `folder`, `run`?**
  _High betweenness centrality (0.047) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `install()` (e.g. with `TestFilesystem()` and `TestInstallAndKeepOlder()`) actually correct?**
  _`install()` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `drinktheocean/launcher` to the rest of the system?**
  _1 weakly-connected nodes found - possible missing edges._
- **Should `main_test.go` be split into smaller, more focused modules?**
  _Cohesion score 0.13333333333333333 - nodes in this community are weakly interconnected._
- **Why does `source` connect `source` to `testing.T`, `main.go`, `install`?**
  _High betweenness centrality (0.042) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `run()` (e.g. with `TestOfflineNoFeedOrUnexpectedFolders()` and `TestOfflineVerifyAndSameSizeCorruption()`) actually correct?**
  _`run()` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Why does `run()` connect `run` to `main_test.go`, `source`, `main.go`, `os.Root`, `install`, `folder`?**
  _High betweenness centrality (0.036) - this node is a cross-community bridge._