# Chess Engine Arena

A reproducible GitHub Actions tournament runner for **Stockfish 19** vs **PlentyChess 8.0.0**.

## Run a match

1. Open the repository's **Actions** tab.
2. Select **Stockfish vs PlentyChess**.
3. Select **Run workflow** and choose the match settings.
4. Open the completed run and download the `stockfish19-vs-plentychess8-results` artifact.

The workflow also runs automatically when benchmark files are pushed to `main`.

## Default match settings

- 10 games, five fixed opening positions, each played with colours swapped
- 1,000 ms per move for both engines
- 2 threads and 512 MB hash per engine
- Same GitHub-hosted Ubuntu 24.04 runner
- Stockfish 19 official universal Linux x86-64 build
- PlentyChess 8.0.0 official Linux SSSE3 build

## Results

Each run publishes:
- `match.pgn` — all games, importable into chess GUIs
- `results.json` — machine-readable settings, scores and game records
- `report.md` — final score and game-by-game summary

## Reproducibility

The workflow verifies the official release downloads with pinned SHA-256 digests before running. Both engines receive identical time, Threads and Hash settings. The tournament uses a fixed per-move time limit, not a shared game clock. Games reaching the configured 300-ply cap are recorded as draws and labelled in the report.

A 10-game sample is not enough to establish a reliable Elo difference. Use longer matches and more opening positions for stronger conclusions.

## Upstream releases

- [Stockfish 19](https://github.com/official-stockfish/Stockfish/releases/tag/sf_19)
- [PlentyChess 8.0.0](https://github.com/Yoshie2000/PlentyChess/releases/tag/b-v8.0.0)
