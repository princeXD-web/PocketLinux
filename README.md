# Chess Engine Arena

A reproducible GitHub Actions tournament runner for **Stockfish 19** vs **PlentyChess 8.0.0**.

## What it does

- Downloads the official Linux x86-64 Stockfish 19 release and PlentyChess 8.0.0 SSSE3 release.
- Verifies both downloads against the SHA-256 digests published by their GitHub releases.
- Runs both UCI engines on the same Ubuntu runner with identical settings.
- Plays 10 games by default, alternating colours across five fixed opening positions.
- Uses a fixed search time per move (1,000 ms by default), 2 threads, and a 512 MB hash table per engine.
- Saves a PGN, machine-readable JSON, and Markdown report as a GitHub Actions artifact.

## Run it

1. Open the **Actions** tab.
2. Select **Stockfish vs PlentyChess**.
3. Select **Run workflow**.
4. Keep the defaults for the 10-game match, or change the inputs.
5. Open the completed run and download the `stockfish19-vs-plentychess8-results` artifact.

The workflow also runs automatically when its tournament files are pushed to the dedicated benchmark branch.

## Output files

- `match.pgn` — all games, suitable for a chess GUI or PGN viewer.
- `results.json` — settings, individual results, and scores.
- `report.md` — readable match report.

## Fairness and limitations

Both engines receive the same per-move time limit, thread count, hash size, openings, and runner hardware. The engines are run sequentially for each move, so only the side to move is searching at a time.

A 10-game match is a small sample and does not establish a reliable Elo difference. A longer match with more opening positions and colour-swapped pairs is needed for a stronger comparison. Games that reach the configured 300-ply cap are recorded as draws and explicitly labelled in the report.

## Pinned upstream releases

- [Stockfish 19](https://github.com/official-stockfish/Stockfish/releases/tag/sf_19)
- [PlentyChess 8.0.0](https://github.com/Yoshie2000/PlentyChess/releases/tag/b-v8.0.0)

The engine binaries are downloaded during the workflow and are not committed to this repository.
