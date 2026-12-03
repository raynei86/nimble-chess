## A minimal UCI engine built with nimblechess.
##
## Compile and run with:
##
##   nim c -r --outdir:build examples/uci_engine.nim
##
## The engine supports the usual handshake, position setup, `go depth`,
## `go movetime`, and `quit`. Search is synchronous, so `stop` cannot
## interrupt a running search. A `movetime` limit is checked between
## iterative-deepening iterations.

import std/[monotimes, options, strutils, times]
import nimblechess
import nimblechess/engine/uci

const
  mateScore = 1_000_000
  pieceValues: array[PieceType, int] = [100, 320, 330, 500, 900, 0]

proc send(line: string) =
  ## Writes a line to the GUI and flushes it immediately.
  stdout.writeLine(line)
  stdout.flushFile()

proc warn(line: string) =
  ## Writes a diagnostic line to stderr, keeping stdout clean for UCI.
  stderr.writeLine(line)
  stderr.flushFile()

func evaluate(board: Board): int =
  ## A very simple material evaluation from the side to move's point of view.
  var score = 0
  for color in [Color.White, Color.Black]:
    let sign = if color == Color.White: 1 else: -1
    for pieceType in PieceType:
      score += sign * pieceValues[pieceType] *
        board.pieces(pieceType, color).len

  if board.turn == Color.White: score else: -score

func formatScore(score: int): string =
  ## Formats a search score as a UCI score token.
  if score >= mateScore - 10_000:
    "mate " & $((mateScore - score + 1) div 2)
  elif score <= -mateScore + 10_000:
    "mate -" & $((mateScore + score + 1) div 2)
  else:
    "cp " & $score

proc negamax(board: var Board, depth, alpha, beta, ply: int): int =
  ## A small alpha-beta search. Scores are relative to the side to move.
  if board.isInsufficientMaterial or board.isFiftyMoves:
    return 0
  if depth <= 0:
    return evaluate(board)

  var moves: seq[Move]
  for move in board.generateLegalMoves():
    moves.add(move)

  if moves.len == 0:
    if board.isCheckmate:
      return -mateScore + ply
    return 0

  var best = -mateScore * 2
  var a = alpha
  for move in moves:
    board.push(move)
    let score = -negamax(board, depth - 1, -beta, -a, ply + 1)
    discard board.pop()

    if score > best:
      best = score
    if score > a:
      a = score
    if a >= beta:
      break

  best

proc searchRoot(board: Board, depth: int): tuple[move: Option[Move], score: int] =
  ## Searches all legal root moves and returns the best one.
  var work = board
  var moves: seq[Move]
  for move in work.generateLegalMoves():
    moves.add(move)

  if moves.len == 0:
    return (none(Move), 0)

  var best = -mateScore * 2
  var alpha = -mateScore * 2
  let beta = mateScore * 2

  for move in moves:
    work.push(move)
    let score = -negamax(work, depth - 1, -beta, -alpha, 1)
    discard work.pop()

    if score > best:
      best = score
      result.move = some(move)
    if score > alpha:
      alpha = score

  result.score = best

proc chooseMove(board: Board, depth, movetime: int):
    tuple[move: Option[Move], score, completedDepth: int] =
  ## Runs iterative deepening, honouring a depth or millisecond limit.
  let start = getMonoTime()
  let maxDepth =
    if depth > 0: depth
    elif movetime > 0: 32
    else: 4

  var bestMove = none(Move)
  var bestScore = 0
  var completedDepth = 0

  for currentDepth in 1 .. maxDepth:
    if movetime > 0 and completedDepth > 0 and
        (getMonoTime() - start).inMilliseconds >= movetime:
      break

    let current = searchRoot(board, currentDepth)
    if current.move.isSome:
      bestMove = current.move
      bestScore = current.score
      completedDepth = currentDepth

    if movetime > 0 and
        (getMonoTime() - start).inMilliseconds >= movetime:
      break

  (bestMove, bestScore, completedDepth)

proc applyMoves(board: var Board, moves: string) =
  ## Applies the moves following a `position ... moves` keyword.
  var rest = moves
  while rest.len > 0:
    let (token, after) = nextToken(rest)
    rest = after
    if token.len == 0:
      break

    let pushed = board.pushUci(token)
    if pushed.isErr:
      warn("invalid move " & token & ": " & pushed.error)
      break

proc setPosition(board: var Board, args: string) =
  ## Handles `position startpos` and `position fen ...` commands.
  var rest = args
  let (kind, afterKind) = nextToken(rest)
  rest = afterKind

  if kind == "startpos":
    board = initBoard()
  elif kind == "fen":
    var fenParts: seq[string]
    for _ in 0 ..< 6:
      let (token, after) = nextToken(rest)
      if token.len == 0:
        break
      fenParts.add(token)
      rest = after

    let parsed = Board.fromFen(fenParts.join(" "))
    if parsed.isErr:
      warn("invalid fen: " & parsed.error)
      return
    board = parsed.get
  else:
    return

  let (movesKeyword, afterMoves) = nextToken(rest)
  if movesKeyword == "moves":
    applyMoves(board, afterMoves)

proc parseGo(args: string): tuple[depth, movetime: int] =
  ## Extracts `depth` and `movetime` from a `go` command.
  var rest = args
  while rest.len > 0:
    let (token, after) = nextToken(rest)
    rest = after

    if token == "depth" or token == "movetime":
      let (value, afterValue) = nextToken(rest)
      rest = afterValue
      try:
        let number = parseInt(value)
        if token == "depth":
          result.depth = max(1, number)
        else:
          result.movetime = max(1, number)
      except ValueError:
        discard

proc main() =
  var board = initBoard()
  var line: string

  while stdin.readLine(line):
    let (command, args) = nextToken(line)

    case command
    of "uci":
      send("id name NimbleDemo")
      send("id author nimblechess contributors")
      send("uciok")
    of "isready":
      send("readyok")
    of "ucinewgame":
      board = initBoard()
    of "position":
      setPosition(board, args)
    of "go":
      let limit = parseGo(args)
      let result = chooseMove(board, limit.depth, limit.movetime)

      if result.move.isSome:
        let move = result.move.get
        send("info depth " & $result.completedDepth & " score " &
          formatScore(result.score) & " pv " & move.uci)
        send("bestmove " & move.uci)
      else:
        send("bestmove 0000")
    of "stop", "ponderhit", "setoption", "debug":
      discard
    of "quit":
      break
    else:
      discard

when isMainModule:
  main()
