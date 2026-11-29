#!/usr/bin/env python3
"""Run a reproducible UCI chess-engine match and export PGN + reports."""

from __future__ import annotations

import argparse
import json
import os
import sys
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import chess
import chess.engine
import chess.pgn


OPENINGS: list[tuple[str, tuple[str, ...]]] = [
    ("Open Game: Ruy Lopez", ("e4", "e5", "Nf3", "Nc6", "Bb5", "a6", "Ba4", "Nf6")),
    ("Queen's Gambit Declined", ("d4", "d5", "c4", "e6", "Nc3", "Nf6", "Bg5", "Be7")),
    ("English Opening", ("c4", "e5", "Nc3", "Nf6", "g3", "d5", "cxd5", "Nxd5")),
    ("King's Indian Attack structure", ("Nf3", "d5", "g3", "c5", "Bg2", "Nc6", "O-O", "e5")),
    ("Sicilian Defence: Najdorf setup", ("e4", "c5", "Nf3", "d6", "d4", "cxd4", "Nxd4", "Nf6")),
]


@dataclass
class GameResult:
    number: int
    opening: str
    white: str
    black: str
    result: str
    winner: str
    termination: str
    plies: int


def opening_board(san_moves: tuple[str, ...]) -> chess.Board:
    board = chess.Board()
    for san in san_moves:
        board.push_san(san)
    return board


def configure_engine(engine: chess.engine.SimpleEngine, threads: int, hash_mb: int) -> None:
    supported: dict[str, Any] = {}
    if "Threads" in engine.options:
        supported["Threads"] = threads
    if "Hash" in engine.options:
        supported["Hash"] = hash_mb
    if "Ponder" in engine.options:
        supported["Ponder"] = False
    if supported:
        engine.configure(supported)
    engine.ping()


def play_one(
    board: chess.Board,
    white_engine: chess.engine.SimpleEngine,
    black_engine: chess.engine.SimpleEngine,
    white_name: str,
    black_name: str,
    number: int,
    opening_name: str,
    opening_plies: int,
    movetime_ms: int,
    max_plies: int,
) -> tuple[GameResult, chess.pgn.Game]:
    game = chess.pgn.Game()
    game.setup(board)
    game.headers["Event"] = "Stockfish 19 vs PlentyChess 8.0.0"
    game.headers["Site"] = "GitHub Actions"
    game.headers["Date"] = datetime.now(timezone.utc).strftime("%Y.%m.%d")
    game.headers["Round"] = str(number)
    game.headers["White"] = white_name
    game.headers["Black"] = black_name
    game.headers["Opening"] = opening_name
    game.headers["TimeControl"] = f"{movetime_ms}ms/move"
    game.headers["Termination"] = "unterminated"

    node: chess.pgn.GameNode = game
    limit = chess.engine.Limit(time=movetime_ms / 1000.0)
    while not board.is_game_over(claim_draw=True) and board.ply() < max_plies:
        mover = white_engine if board.turn == chess.WHITE else black_engine
        try:
            response = mover.play(board, limit, game=game)
        except chess.engine.EngineError as exc:
            raise RuntimeError(
                f"{mover.id.get('name', 'Engine')} failed in game {number}: {exc}"
            ) from exc
        if response.move is None or response.move not in board.legal_moves:
            raise RuntimeError(f"Engine returned no legal move in game {number}")
        node = node.add_variation(response.move)
        board.push(response.move)

    outcome = board.outcome(claim_draw=True)
    if outcome is None:
        result = "1/2-1/2"
        termination = f"ply cap ({max_plies}); scored as draw"
        winner = "Draw"
    else:
        result = outcome.result()
        termination = outcome.termination.name.lower().replace("_", " ")
        winner = white_name if outcome.winner == chess.WHITE else (
            black_name if outcome.winner == chess.BLACK else "Draw"
        )

    game.headers["Result"] = result
    game.headers["Termination"] = termination
    record = GameResult(
        number=number,
        opening=opening_name,
        white=white_name,
        black=black_name,
        result=result,
        winner=winner,
        termination=termination,
        plies=board.ply() - opening_plies,
    )
    return record, game


def score_for(name: str, games: list[GameResult]) -> dict[str, float | int]:
    wins = draws = losses = 0
    points = 0.0
    for game in games:
        if game.winner == name:
            wins += 1
            points += 1.0
        elif game.winner == "Draw":
            draws += 1
            points += 0.5
        else:
            losses += 1
    total = len(games)
    return {
        "wins": wins,
        "draws": draws,
        "losses": losses,
        "points": points,
        "score_percent": round((points / total) * 100, 1) if total else 0.0,
    }


def write_report(
    report_path: Path,
    payload: dict[str, Any],
    stockfish_score: dict[str, Any],
    plenty_score: dict[str, Any],
) -> None:
    lines = [
        "# Stockfish 19 vs PlentyChess 8.0.0",
        "",
        f"- Run date (UTC): {payload['run_date_utc']}",
        f"- Games: {payload['settings']['games']}",
        f"- Search limit: {payload['settings']['movetime_ms']} ms per move",
        f"- Threads per engine: {payload['settings']['threads']}",
        f"- Hash per engine: {payload['settings']['hash_mb']} MB",
        f"- Runner: {payload['runner']}",
        "- Colours: alternated in pairs; each opening is played once with each engine as White",
        "- Draw rule: normal chess draw rules are claimable; games reaching the ply cap are recorded as draws",
        "",
        "## Final score",
        "",
        "| Engine | Wins | Draws | Losses | Points | Score |",
        "|---|---:|---:|---:|---:|---:|",
        f"| Stockfish 19 | {stockfish_score['wins']} | {stockfish_score['draws']} | {stockfish_score['losses']} | {stockfish_score['points']} | {stockfish_score['score_percent']}% |",
        f"| PlentyChess 8.0.0 | {plenty_score['wins']} | {plenty_score['draws']} | {plenty_score['losses']} | {plenty_score['points']} | {plenty_score['score_percent']}% |",
        "",
        "## Game-by-game results",
        "",
        "| # | Opening | White | Black | Result | Winner | Plies | Termination |",
        "|---:|---|---|---|---|---|---:|---|",
    ]
    for item in payload["games"]:
        lines.append(
            f"| {item['number']} | {item['opening']} | {item['white']} | {item['black']} "
            f"| {item['result']} | {item['winner']} | {item['plies']} | {item['termination']} |"
        )
    lines.extend(
        [
            "",
            "## Reproducibility notes",
            "",
            "Both engines ran on the same GitHub-hosted Ubuntu runner. Each received the same per-move search limit, Threads setting, and Hash setting. Engine builds are pinned to their official release assets and verified with SHA-256 before execution.",
            "",
            "This is a 10-game sample, not a statistically conclusive Elo test. Results depend on runner CPU, opening set, time limit, and engine versions.",
            "",
        ]
    )
    report_path.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stockfish", default=os.environ.get("STOCKFISH_BIN"))
    parser.add_argument("--plentychess", default=os.environ.get("PLENTYCHESS_BIN"))
    parser.add_argument("--games", type=int, default=10)
    parser.add_argument("--movetime-ms", type=int, default=1000)
    parser.add_argument("--threads", type=int, default=2)
    parser.add_argument("--hash-mb", type=int, default=512)
    parser.add_argument("--max-plies", type=int, default=300)
    parser.add_argument("--pgn", type=Path, default=Path("match.pgn"))
    parser.add_argument("--json", type=Path, default=Path("results.json"))
    parser.add_argument("--report", type=Path, default=Path("report.md"))
    args = parser.parse_args()

    if not args.stockfish or not args.plentychess:
        parser.error("Both --stockfish and --plentychess (or their environment variables) are required")
    if args.games < 2 or args.games > 200 or args.games % 2:
        parser.error("--games must be an even number between 2 and 200 for balanced colours")
    if args.movetime_ms < 100 or args.threads < 1 or args.hash_mb < 16 or args.max_plies < 20:
        parser.error("Use movetime >= 100ms, threads >= 1, hash >= 16MB, and max-plies >= 20")

    args.pgn.parent.mkdir(parents=True, exist_ok=True)
    args.pgn.write_text("", encoding="utf-8")

    names = ("Stockfish 19", "PlentyChess 8.0.0")
    records: list[GameResult] = []
    try:
        with chess.engine.SimpleEngine.popen_uci(args.stockfish) as stockfish, chess.engine.SimpleEngine.popen_uci(
            args.plentychess
        ) as plenty:
            configure_engine(stockfish, args.threads, args.hash_mb)
            configure_engine(plenty, args.threads, args.hash_mb)
            for index in range(args.games):
                opening_index = (index // 2) % len(OPENINGS)
                opening_name, san_moves = OPENINGS[opening_index]
                board = opening_board(san_moves)
                opening_plies = len(board.move_stack)
                if index % 2 == 0:
                    white_engine, black_engine = stockfish, plenty
                    white_name, black_name = names
                else:
                    white_engine, black_engine = plenty, stockfish
                    white_name, black_name = names[1], names[0]

                print(
                    f"Game {index + 1}/{args.games}: {white_name} (White) vs {black_name} (Black) — {opening_name}",
                    flush=True,
                )
                record, pgn_game = play_one(
                    board,
                    white_engine,
                    black_engine,
                    white_name,
                    black_name,
                    index + 1,
                    opening_name,
                    opening_plies,
                    args.movetime_ms,
                    args.max_plies,
                )
                records.append(record)
                with args.pgn.open("a", encoding="utf-8") as pgn_file:
                    exporter = chess.pgn.StringExporter(headers=True, variations=False, comments=False)
                    pgn_file.write(pgn_game.accept(exporter) + "\n\n")
                print(
                    f"  Result: {record.result} | Winner: {record.winner} | "
                    f"{record.plies} played plies | {record.termination}",
                    flush=True,
                )
    except (OSError, chess.engine.EngineError, RuntimeError) as exc:
        print(f"Tournament failed: {exc}", file=sys.stderr)
        return 2

    sf_score = score_for(names[0], records)
    pc_score = score_for(names[1], records)
    payload: dict[str, Any] = {
        "title": "Stockfish 19 vs PlentyChess 8.0.0",
        "run_date_utc": datetime.now(timezone.utc).isoformat(),
        "runner": os.environ.get("ImageOS", "GitHub-hosted Ubuntu 24.04"),
        "settings": {
            "games": args.games,
            "movetime_ms": args.movetime_ms,
            "threads": args.threads,
            "hash_mb": args.hash_mb,
            "max_plies": args.max_plies,
        },
        "scores": {
            names[0]: sf_score,
            names[1]: pc_score,
        },
        "games": [asdict(item) for item in records],
    }
    args.json.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    write_report(args.report, payload, sf_score, pc_score)
    print("\n" + args.report.read_text(encoding="utf-8"), flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
