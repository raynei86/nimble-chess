# AGENT.md

Working notes for anyone (human or AI) continuing work on this repository.
Keep this file current when the architecture, dependencies, or workflow
change.

## Project

`nimblechess` is a Nim chess library heavily inspired by
[python-chess](https://github.com/niklasf/python-chess).

- The goal is an idiomatic Nim library, not a line-for-line translation.
- The project is AI-assisted; the human owner orchestrates and verifies.
- Only standard chess is supported. The Nimony rewrite leaves out Chess960 and
  every other variant.

## Nimony rewrite (this branch)

The `nimony` branch rewrites the library for Nimony, one module at a time in
dependency order. `master` keeps the frozen Nim 2 implementation. The rest of
this file still describes the Nim 2 version until a module is rewritten.

`NIMONY.md` collects what we learn about Nimony: performance, useful features,
bugs and complaints. Update it whenever you find something new, and check a
finding with a small program before adding it.

- `nimble test` runs only the tests listed in `nimonyTests` in
  `nimblechess.nimble`. Add a test there when its module is rewritten.
- Write plain Nimony: no `when defined(nimony)` and no Nim 2 fallbacks. Look
  for Nimony features that help, such as contracts, before translating a module
  line by line.
- Leave out variant code when rewriting a module: the `chess960` flag, castling
  as king takes rook, Shredder-FEN and X-FEN castling rights, drops, and pieces
  marked as promoted.
- `nimony.args` and `nimony.paths` hold the compiler options and search paths.
- Tests use `tests/minitest.nim`, because Nimony has no `unittest`. Import the
  module under test directly. Only `tnimblechess.nim` imports `nimblechess`, to
  test what it exports.
- The API may break where that helps. Return `Option` when there is only one
  possible reason for failure. An empty `Option.get` ends the program, so
  check `isSome` first.
- Parsers return `Result[T, string]` from `std/result`. Write `return ok(value)`
  and `return err(message)`, use `? parse(text)` to pass an error on, and handle
  one with `case result` and the branches `of Ok(value)` and `of Err(message)`.
- `Result[void, string]` is not allowed. Return the new value instead of
  changing a parameter.
- `get` needs a default value, which hides errors. Tests use `valueOf` from
  `tests/minitest.nim`, which reports the error and ends the program.
- State preconditions with `{.requires.}`. The compiler rejects a call that it
  can prove wrong. A call that it cannot decide is checked at run time, except
  with `-d:danger`.
- The compiler can prove `bb.lsb`, `bb.msb` and `bb.pop()` after a check such as
  `bb != bbEmpty`. Store an expression such as `a and b` in a `let` first, since
  it only follows variables and their fields.
- `{.assume.}` is not checked at all. Use it only for facts that the compiler
  cannot know, such as the range of a bit scan.
- `{.feature: "staticContracts".}` requires every contract to be proven. It
  cannot be used yet, because it also rejects array lookups by enum.
- Converting an out-of-range integer to an enum is not checked, not even in a
  debug build. Use `Square.fromIndex(index)` unless the range is obvious.
- When a module runs its own code at compile time, `in` cannot find a `contains`
  from that same module. Call `bb.contains(square)` there.
- `static:` blocks are not supported. To check something at compile time, write
  `when not condition: {.error: "message".}` instead.
- The compiler rejects a call that may pass the same variable twice, such as
  `swap(a[White], a[Black])`. Copy the values instead.
- A sequence of named tuples cannot be passed as one of unnamed tuples.
- `echo` ignores a custom `$` for an enum. Use `square.name` instead.
- Use `private/bits.nim` for bit scans. `std/bitops` uses loops, which are only
  fast if the C compiler recognizes them.
- An iterator does not copy its arguments, so a loop sees every change to them.
  The public iterators of `Board` start with `withoutStack`, which copies only
  the position. That is as fast, and lets a loop push moves.
- The compiler cannot prove anything about the length of a sequence, so `push`,
  `pop` and `peek` are checked at run time.
- Tests use `position(fen)` and `move(uci)` from `tests/positions.nim`, which
  report an invalid FEN or move and end the program.
- A function that returns `lent T` does not protect the original. Assigning to
  a part of the result compiles, and changes it. Return a copy instead.
- `compiles` does not notice when a value that cannot be changed is passed to a
  `var` parameter. Check that in a separate file.
- A set of integers such as `{7, 9}` can only be tested with a small integer
  type, not with an `int`.
- `var board = initBoard()` does not compile at the top level of a file that
  imports `board.nim`, because the module has the same name. It works inside a
  procedure or a block. This is why `nimblechess.nim` exports names instead of
  modules.
- Add every new public type, constant and sum type branch to `nimblechess.nim`.
  A function only needs an entry if none of its parameters has a type from its
  own module, or if it can be passed to `transform`. Write `fen.fen` for a name
  that is also a module, but only the name for a template.
- Use a sum type for a value that can be of several kinds, as in `EpdValue`.
  Give its branches a prefix, because they hide other types with the same name.
  Write `==` by hand.
- Notation gets its own modules, such as `fen.nim`, which only use what
  `board.nim` exports. `initBoard(base, turn, ...)` creates any position and
  computes its hash once.
- Rewritten so far: `piece.nim`, `bitboard.nim`, `move.nim`, `status.nim`,
  `outcome.nim`, `zobrist.nim`, `baseboard.nim`, `board.nim`, `fen.nim`,
  `notation.nim`, `epd.nim`, `packed.nim` and `nimblechess.nim`. Together they
  cover the core of `master`, except for the variants. `polyglot.nim` comes
  next.

API changes from the Nim 2 version:

- `Piece.fromSymbol` takes a `char`, and `Piece.symbol` returns one.
- `PieceType.fromSymbol` is new, and `PieceType.symbol` replaces `pieceSymbol`.
- `FileIndex` and `RankIndex` are enums (`FileA`, `Rank1`) instead of integer
  ranges, so that they cannot be mixed up. Use `ord` for arithmetic.
- `square.file`, `square.rank` and `square.name` replace `squareFile`,
  `squareRank` and `squareName`. `Square.fromName` replaces `parseSquare`.
- `file.name` and `rank.name` return a `char`. `FileIndex.fromName` and
  `RankIndex.fromName` take one, and replace `parseFile` and `parseRank`.
- `distance`, `manhattanDistance`, `knightDistance`, `flipVertical`, `rotate90`
  and the other square functions lost their `square` prefix.
- `squareMirror` is gone. Use `flipVertical`.
- `Bitboard` is an object with a `bits` field instead of a `uint64`, and
  replaces `SquareSet`. Use `Bitboard(bits: value)` and `bb.bits` to convert.
- `bb.len` replaces `popcount` and `card`. Iterating over a bitboard replaces
  `scanForward`, and `itemsReversed` replaces `scanReversed`.
- `lsb`, `msb` and `pop` return a `Square` instead of an `Option`, and require
  that the bitboard is not empty.
- `and`, `or`, `xor`, `not`, `shl`, `shr` and `isSubset` replace the `SquareSet`
  operators. `Bitboard.fromSquares` replaces `initSquareSet`.
- `zobristKeys.pieces`, `.blackToMove`, `.castling` and `.epFile` replace
  `zobristPieceKeys`, `zobristTurnKey`, `zobristCastlingKeys` and
  `zobristEpKeys`.
- `BaseBoard` stores its pieces in `byType` and `byColor`, which replaces
  `occupiedCo`. `board.pawns`, `board.kings` and so on can still be read.
- `pieces`, `attacks`, `attackers` and `pin` return a `Bitboard`, and replace
  the functions ending in `Mask`.
- `resetBoard`, `clearBoard`, `applyTransform` and `applyMirror` are gone from
  `BaseBoard`. Assign a new board instead, such as `board = board.mirror`.
- `setBoardFen` is gone from `BaseBoard` too. Use `BaseBoard.fromBoardFen`.
- `Board()` is an empty board with white to move, and replaces
  `initEmptyBoard`. `reset`, `clear`, `resetBoard`, `clearBoard`,
  `applyTransform` and `applyMirror` are gone. Assign a new board instead, such
  as `board = initBoard()`.
- `board.base` gets the pieces as a `BaseBoard`. Assigning to it replaces
  `setBoardFen`.
- `board.castlingRights` is a `set[CastlingRight]` instead of a bitboard of rook
  squares, such as `{WhiteKingside, BlackQueenside}`. `allCastlingRights`
  replaces `bbCorners`.
- Assigning to `turn`, `castlingRights`, `epSquare`, `halfmoveClock` or
  `fullmoveNumber` keeps the hash correct. `board.pawns`, `board.occupied` and
  so on can only be read.
- The iterators lost their `generate` prefix. `legalMoves`, `legalCaptures`,
  `legalQuietMoves`, `castlingMoves` and the `pseudoLegal` versions all take
  masks. `generateLegalEp` is `legalEnPassant`.
- `castlingMoves` and the masks use the target square of the king, not the
  square of the rook. A king that takes its own rook is not a legal move.
- `pop` can be used without `discard`. `push`, `pop` and `peek` have contracts
  instead of raising an error.
- `moveStack` is an iterator, and `moveCount` replaces `moveStack.len`.
- `checkers` returns a `Bitboard`, and replaces `checkersMask`.
- `isIntoCheck(move)` is gone. Use `not board.isLegal(move)`.
- Pawns on the first rank cannot move two squares. That was only useful for a
  variant.
- `startingFen`, `EnPassantMode`, `fen` and `Board.fromFen` are in `fen.nim`.
  `setFen` is gone. Assign the new board instead.
- `EnPassantMode.Always` replaces `Fen`, and `PseudoLegal` replaces `Xfen`.
- `Board.fromFen` allows more than one space between the parts, and the castling
  rights in any order. It rejects a repeated castling right, castling rights
  with file letters such as `HAha`, and counters with anything but digits.
- `castlingXfen`, `castlingShredderFen`, `shredderFen` and `setCastlingFen` are
  gone. Assign to `board.castlingRights` instead.
- `parseUci`, `pushUci`, `san`, `lan`, `parseSan`, `pushSan` and `variationSan`
  are in `notation.nim`.
- `board.uci(move)` is gone. Use `move.uci`.
- `parseUci` and `parseSan` reject a king that takes its own rook, such as
  `e1h1`.
- `board.withoutStack` is new. It copies the position without the move stack.
- `Board.fromEpd` returns a tuple with a `board` and its `operations`. `setEpd`
  is gone. Assign the new board instead.
- `EpdOperations` is a sequence of pairs instead of a table. `board.epd` takes
  it as it is, and `operations.value("bm")` gets an operand as an `Option`.
- `EpdValue` is a sum type. Use `case value of EpdText(text)` instead of `kind`
  and the fields. `EpdMoves` replaces both `SingleMove` and `MoveList`.
- The operands of `am`, `bm` and `pv` are always moves or a text, never a
  number.
- Every operation can have several moves. Only those of `am` and `bm` are
  sorted.
- `hmvc` and `fmvn` must be whole numbers that are not negative. An opcode
  cannot contain a quote or a semicolon.
- `board.pack` and `Board.fromPacked` are in `packed.nim`. `unpack` is gone.
  Assign the new board instead.
- `Board.fromPacked` rejects a castling rook outside its corner, an en passant
  pawn on the wrong rank, and data after the position other than zeros.
- `board.epSquare(mode)` is new. It gets the en passant square if this
  `EnPassantMode` includes it.
- `isRepetition`, `canClaimThreefoldRepetition` and `outcome` compare the
  positions on the move stack, instead of taking back all moves.
- `import nimblechess` no longer exports its modules, so `board.initBoard()`
  does not work. It also exports the most useful names of `std/options` and
  `std/result`.
- `Move.drop`, `BaseBoard.promoted`, `Status.Variant`, the variant values of
  `Termination`, `isVariantEnd` and the like, and the Chess960 functions are
  gone. A `~` in a FEN is an error.

## Quick start

Requirements: Nim >= 2.4.0, Nimble.

```bash
nimble test                              # all test files (20)
nim c -r tests/tboard.nim                # a single suite

# Perft benchmark (release build recommended)
nim c -d:release -r --path:src bench/perft.nim

# Demo UCI engine
nim c -r --path:src --outdir:build examples/uci_engine.nim
printf 'uci\nposition startpos\ngo depth 4\nquit\n' | build/uci_engine
```

`tests/config.nims` adds `../src` to the path and writes binaries to
`../build`. The root `config.nims` is generated by Nimble 2 and is tracked;
`nimble.paths` is generated and git-ignored.

Dependencies (`nimblechess.nimble`): `results >= 0.5.1`, `regex >=
0.27.0`. `nimble.lock` is tracked. After changing dependencies, run
`nimble lock` to regenerate the lock file.

## Repository layout

Core library (`src/nimblechess/`):

| Module          | Contents                                                         |
|-----------------|------------------------------------------------------------------|
| `piece.nim`     | `Color`, `PieceType`, `Piece`, symbols                           |
| `bitboard.nim`  | `Square`, `Bitboard`, attack/ray tables, flips/rotations         |
| `move.nim`      | `Move`, UCI parsing/formatting, 16-bit `pack`                    |
| `status.nim`    | `Status` reasons why a position is invalid                       |
| `outcome.nim`   | `Termination`, `Outcome`                                         |
| `baseboard.nim` | `BaseBoard`: placement, board FEN, attacks, pins                 |
| `zobrist.nim`   | deterministic Zobrist key tables                                 |
| `board.nim`     | `Board`: rules, movegen, history, game end, validity             |
| `fen.nim`       | reading and writing FEN                                          |
| `notation.nim`  | reading and writing moves in UCI and SAN                         |
| `epd.nim`       | reading and writing EPD with operations                          |
| `packed.nim`    | the binary format of Lichess for positions                       |
| `polyglot.nim`  | Polyglot Zobrist hashing and `.bin` opening book reader          |
| `pgn.nim`       | PGN game tree, parser, writer, time controls and annotations      |
| `private/parsing.nim` | internal integer parsing that reports overflow instead of raising |
| `private/bits.nim` | internal bit scans based on compiler intrinsics |

`src/nimblechess.nim` exports the names of the core modules only. Polyglot, PGN
and the engine protocol layer are imported separately (`nimblechess/polyglot`,
`nimblechess/pgn`, `nimblechess/engine`):

| Module                       | Contents                                                                                  |
|------------------------------|-------------------------------------------------------------------------------------------|
| `src/nimblechess/engine.nim` | umbrella importing/exporting the modules below                                            |
| `engine/errors.nim`          | `EngineError`, `EngineTerminatedError`, `AnalysisComplete`, `EngineCancelled`             |
| `engine/score.nim`           | `Score` (`Cp`, `Mate`), `PovScore`, `Wdl`, `PovWdl`, Stockfish/Lichess WDL models         |
| `engine/options.nim`         | `ConfigValue`, `EngineOption`, `UciOptionMap`, `ConfigMapping`                            |
| `engine/limit.nim`           | `Limit` (time/depth/nodes/mate/clocks/remaining moves)                                    |
| `engine/info.nim`            | `Info` flags, `InfoKey`/`InfoValue`/`InfoDict`, `BestMove`, `PlayResult`, `Opponent`      |
| `engine/uci.nim`             | UCI text helpers: tokenizing, `go`/`position` parsing, info/bestmove/option/id parsing, formatting |

Other directories:

- `tests/` — one file per area, with `config.nims` for include paths.
- `bench/perft.nim` — perft benchmark. The whole `bench/` directory is
  currently untracked, including two compiled perft binaries.
- `examples/uci_engine.nim` — exploratory demo showing how the library can
  be used to build an engine; not a production engine. The compiled
  `examples/uci_engine` binary is untracked.

## API surface (quick reference)

Board:

- Construction: `initBoard`, `initEmptyBoard`, `Board.fromFen`,
  `Board.fromChess960Pos`, `Board.fromPacked`.
- Position: `fen`, `shredderFen`, `epd`, `boardFen`, `castlingXfen`,
  `castlingShredderFen`, `setFen`, `setBoardFen`, `setPieceAt`,
  `removePieceAt`, `setPieceMap`, `setCastlingFen`, `setChess960Pos`.
- Moves: `generateLegalMoves`, `legalMoves`, `pseudoLegalMoves`,
  `generateLegalCaptures`, `isLegal`, `isPseudoLegal`, `findMove`,
  `uci`, `parseUci`, `pushUci`, `san`, `lan`, `parseSan`, `pushSan`,
  `variationSan`, `push`, `pop`, `peek`.
- State: `turn`, `castlingRights`, `epSquare`, `halfmoveClock`,
  `fullmoveNumber`, `chess960`, `moveStack`, `zobrist`, `computeZobrist`.
- Game end: `isCheckmate`, `isStalemate`, `isInsufficientMaterial`,
  `hasInsufficientMaterial`, `isFiftyMoves`, `isSeventyfiveMoves`,
  `canClaimFiftyMoves`, `canClaimThreefoldRepetition`, `canClaimDraw`,
  `isRepetition`, `isFivefoldRepetition`, `isGameOver`, `outcome`, `result`.
- Validity: `status` (a `set[Status]`, empty means valid), `isValid`.
- Packing: `pack`, `Board.fromPacked`.

EPD: `EpdValue` (a sum type), `EpdOperations` (a sequence of pairs),
`epdValue(...)`, `epd(operations, ...)`, `value(opcode)`, `Board.fromEpd`.

Polyglot (`nimblechess/polyglot`): `polyglotHash`, `PolyglotEntry`,
`PolyglotBook`, `parsePolyglotBook`, `openPolyglotBook`, `len`, `[]`,
`findAll`, `find`, `choice`, `weightedChoice`. Board-context lookups convert
castling notation and filter illegal moves; key-only lookups return raw
entries.

PGN (`nimblechess/pgn`): `PgnGame`, `PgnNode`, `Headers`, `initGame`,
`withoutTagRoster`, `readGame`, `readGames`, `toPgn`, `$`, `fromBoard`,
`setup`, `addVariation`, `addLine`, `mainline`, `mainlineMoves`,
`game.board(node)`, `game.turn(node)`, `game.san(node)`, plus
`TimeControl` parsing/formatting and the `eval`/`clock`/`emt` annotation
helpers. `toPgn` takes `PgnWriteOptions` (headers/comments/variations/nags/
columns).

Engine (`nimblechess/engine`): `Limit`, `Score`/`PovScore`, `Wdl`/`PovWdl`,
`EngineOption`/`UciOptionMap`, `Info`/`InfoDict`, `BestMove`, and
`parseGo(board, args): Result[GoParameters, string]` and
`parsePosition(args, chess960 = false): Result[Board, string]`.
`GoParameters` holds a `Limit`, `ponder`, `infinite`, and optional
`rootMoves`. `go` times are parsed as milliseconds and stored as seconds;
count parameters must be positive, and unknown tokens are ignored.
`parsePosition` accepts `startpos` or `fen` with 4-6 FEN fields, applies
`moves`, rejects null moves, and returns a board with its move stack and
Zobrist hash.

## Design decisions and invariants

- **No `ref`, no inheritance.** `Board` is a value object. Copying a board
  copies the position; the move stack and Zobrist cache travel with it.
- **Two layers.** `BaseBoard` handles placement and attacks; `Board` adds
  turn/castling/EP/counters/history/rules. Everything that a move changes is in
  the private `Position` of a `Board`, which contains a `BaseBoard`. `Board`
  passes the reading functions of `BaseBoard` on to it.
- **The state of a `Board` is private.** Every function that sets up a position
  ends with `finishSetup`, so the hash is always correct.
- **Enums use explicit numeric values.** `Color.Black = 0`, `Color.White = 1`;
  `PieceType.Pawn = 1` through `King = 6`; `Square.A1 = 0` through `H8 = 63`;
  `FileIndex`/`RankIndex` are `0..7`. Python-chess's booleans differ (`WHITE =
  True`), so never assume raw ordinals match.
- **`Status` is a set.** `set[Status]`; empty is valid, so there is no
  `Valid` member.
- **Captures and quiet moves partition move generation.** Use `legalCaptures`
  and `legalQuietMoves` (or the pseudo-legal versions) instead of filtering
  `isCapture` over all moves. A piece that is not a pawn can make a quiet move
  to the en passant square, which the Nim 2 version misses.
- **`Bitboard` is an object.** It holds a single `uint64`, but cannot be mixed
  up with an integer. It is not a `distinct uint64`, because the compiler cannot
  prove contracts for distinct types. Its operators are templates, because
  functions made perft 2% to 5% slower.
- **Absence is `Option`.** Use `Option[T]` for values that may not exist.
- **Recoverable errors are `Result`.** Parsing user input (`fromBoardFen`,
  `parseUci`, `parseSan`, `fromEpd`, `pack`, `fromPacked`, ...) returns
  `Result[..., string]`. An argument that is simply out of range is a
  programmer error, so state it with `{.requires.}`.
- **Naming/style.** camelCase identifiers. Doc comments use single backticks.
  Use `{.inline.}` only where a benchmark shows that it helps. Do not explicitly
  mention python-chess in module documentation unless there are large deviations
  from it. Skip XBoard code.
- **Move representation.** Castling is the move of the king, such as `e1g1`.
- **Operator precedence.** In Nim, `==` binds tighter than `and`/`or`.
  Parenthesize bitboard comparisons, e.g.
  `(between(a, b) and mask) == square`.
- **`func` can only call a proc parameter without side effects.** Its type needs
  the `noSideEffect` pragma, as in `transform`.
- **Undo stack.** The stack holds every move with the whole position before it,
  so `pop` only copies it back.

## Zobrist hashing

- Keys are generated at compile time with **xoshiro256\*\*** seeded through
  SplitMix64 from a fixed seed, so hashes are reproducible. A compile-time
  reference vector guards the generator.
- The hash contains piece-square keys, side to move, one key per castling rook
  square, and the EP file **only if a pseudo-legal EP capture exists**.
- The hash is a private cached field. `putPiece`/`takePiece` XOR piece keys;
  `push` handles turn/EP/castling deltas; `pop` restores the snapshot.
  All setup mutators recompute with `computeZobrist` at the end.
- `computeZobrist` is the stateless oracle. The pinned start-position hash is
  `0x99F0FC22721D367D`.
- `==` and repetition use the exact transposition key (pieces, turn, clean
  castling rights, legal EP square), **not** the Zobrist hash. Do not wire the
  search hash into `std/hashes`.
- Polyglot uses its own 781-key table in `polyglot.nim`; `polyglotHash` is
  unrelated to `Board.zobrist` and is only for opening books.
- PGN trees use `ref PgnNode` nodes; `PgnGame` itself is a value object with
  headers and a root node. Nodes do not point back to the game, so operations
  that need the position take the game (`game.board(node)`).
- PGN headers are an `OrderedTable`; the writer emits the roster first, then
  other tags in insertion order. PGN parsing is deliberately tolerant and
  collects errors in `game.errors` instead of failing the whole input.

## Format details worth remembering

- `EnPassantMode.Legal` (default), `.PseudoLegal` and `.Always` control the en
  passant square in `fen`, `epd` and `pack`.
- `pack` and `fromPacked` use the binary FEN of Lichess in a `string`. The codes
  above 11 are `12` for a pawn that can be captured en passant, `13` and `14`
  for a rook that can castle, and `15` for the black king if it is black's turn.
  `fromPacked` also accepts the variants `2` and `3`, but `pack` only writes
  `0`.
- `parseSan` reads a move from its end, because only the target square is always
  there. It accepts both `O-O` and `0-0` for castling, and `--`, `Z0`, `0000`
  and `@@@@` for a null move.

## Testing and validation

- `nimble test` runs all 20 test files. All currently pass.
- Perft coverage: startpos d5, Kiwipete d4, positions 3-6, plus mirrored.
  Benchmark counts and throughput are in `bench/perft.nim` (about 8.2-8.5
  Mnps on the development machine).
- Zobrist tests pin the start hash and recursively assert
  `zobrist == computeZobrist` after every push and pop over perft positions.
- Differential testing against python-chess has been the main safety net.
  The generators/harnesses lived in `/tmp/opencode` and
  `/tmp/opencode/boardtest/` (ephemeral) and covered: perft, Zobrist walks,
  status/material/mate (6k positions), repetition/outcome (47k plies), FEN
  modes (5k), UCI moves (265k), SAN/LAN (31k moves), EPD (1,757),
  pack/unpack (916), Polyglot (2,584 cases over `performance.bin` and
  `lasker-trap.bin`), and PGN (18 reference games compared structurally and
  against the default exporter). Recreate them if behavior needs
  re-verification.
- `bench/dangerous_perft` and `bench/normal_perft` are untracked binaries,
  not source.

## Engine helpers and exploratory demo

- The `engine/` modules are a port of python-chess's `chess.engine` helpers,
  not a search engine themselves.
- The `examples/` directory is exploratory. `examples/uci_engine.nim` is a
  minimal demonstration of using the library: material evaluation, negamax
  alpha-beta, iterative deepening, `go depth`/`go movetime`, and a synchronous
  search. It is not a production engine and does **not** implement `stop`
  mid-search, a transposition table, quiescence, move ordering, pondering, or
  full UCI option handling.
- For a real Lichess bot, the standard route is the `lichess-bot` bridge in
  front of a proper UCI engine.

## Current status and gaps

Done:

- Core board rules, move generation, perft, Zobrist.
- Game end/status, FEN/Shredder/X-FEN, EPD operations, SAN/LAN, board-level
  UCI helpers, binary pack/unpack.
- Chess960 setup and notation.
- Polyglot hashing and opening book reading.
- PGN reading/writing with headers, variations, comments, NAGs, clock/eval/
  emt annotations, and time controls.
- Engine protocol helpers and a demo UCI engine.

Not done / planned:

- Syzygy tablebases.
- A strong engine (search/eval/TT/time management) and asynchronous UCI.

Known caveats:

- `isRepetition` compares every second position since the last capture or pawn
  move, which takes about 2 ns each. `canClaimThreefoldRepetition` tries every
  legal move, so it takes 1 to 3 microseconds. Do not call it in a search.
- PGN has no visitor/`accept` infrastructure, exporter classes, arrows
  (`[%csl]`/`[%cal]`), or streaming `readHeaders`/`skipGame`. `readGame`
  parses the input string and returns its first game.
- Only standard and Chess960 boards are understood when a PGN header names a
  variant; other variants are preserved as headers but not dispatched.

## Working conventions for agents

- **Review before editing.** Propose each edit (code and tests), wait for
  approval, then apply. The owner wants to inspect changes first.
- Prototype in a scratch copy (e.g. `/tmp/opencode/boardtest`), sync from the
  repo before editing, then copy approved files back. `nimble test` must pass
  after every application.
- Never delete or overwrite untracked/user-created artifacts without asking.
  Check `git status` for the current untracked files; they include benchmark
  binaries, compiled examples, generated docs, and the owner's scratch files.
- The repository owner decides what to commit. Do not stage or commit files
  unless explicitly asked.
- When changing dependency declarations, regenerate `nimble.lock`.
- Prefer differential tests against `python-chess` for
  behavioral changes, especially movegen, status, repetition, SAN, EPD,
  packing, Polyglot hashing/books, and PGN parsing/export.
