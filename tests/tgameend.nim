import std/[options, strutils, unittest]
import nimblechess

proc pushUcis(board: var Board, ucis: openArray[string]) =
  for uci in ucis:
    board.push(Move.fromUci(uci).get)

suite "Game end":
  test "checkmate":
    var board = initBoard()
    board.pushUcis(["e2e4", "e7e5", "d1f3", "b8c6", "f1c4", "a8b8"])

    check not board.isCheck
    check not board.isCheckmate
    check not board.isGameOver
    check not board.isStalemate
    check board.outcome.isNone

    board.push(Move.fromUci("f3f7").get)

    check board.isCheck
    check board.isCheckmate
    check board.isGameOver
    check board.isGameOver(claimDraw = true)
    check not board.isStalemate
    check board.fen ==
      "1rbqkbnr/pppp1Qpp/2n5/4p3/2B1P3/8/PPPP1PPP/RNB1K1NR b KQk - 0 4"

    let outcome = board.outcome
    check outcome.isSome
    check outcome.get.termination == Termination.Checkmate
    check outcome.get.winner == some(Color.White)
    check board.result() == "1-0"

  test "stalemate":
    let board = Board.fromFen("7K/7P/7k/8/6q1/8/8/8 w - - 0 1").get
    check board.isStalemate
    check not board.isCheck
    check not board.isCheckmate
    check board.isGameOver
    check board.result() == "1/2-1/2"

    let outcome = board.outcome
    check outcome.isSome
    check outcome.get.termination == Termination.Stalemate
    check outcome.get.winner.isNone

  test "insufficient material":
    const cases = [
      ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        false, false),
      ("k1K1B1B1/8/8/8/8/8/8/8 w - - 7 32", true, true),
      ("kbK1B1B1/8/8/8/8/8/8/8 w - - 7 32", false, false),
      ("8/5k2/8/8/8/8/3K4/8 w - - 0 1", true, true),
      ("8/3k4/8/8/2N5/8/3K4/8 b - - 0 1", true, true),
      ("8/4rk2/8/8/8/8/3K4/8 w - - 0 1", true, false),
      ("8/4qk2/8/8/8/8/3K4/8 w - - 0 1", true, false),
      ("8/4bk2/8/8/8/8/3KB3/8 w - - 0 1", false, false),
      ("8/8/3Q4/2bK4/B7/8/1k6/8 w - - 1 68", false, false),
      ("8/5k2/8/8/8/4B3/3K1B2/8 w - - 0 1", true, true),
      ("5K2/8/8/1B6/8/k7/6b1/8 w - - 0 39", true, true),
      ("8/8/8/4k3/5b2/3K4/8/2B5 w - - 0 33", true, true),
    ]

    for (fen, white, black) in cases:
      let board = Board.fromFen(fen).get
      check board.hasInsufficientMaterial(Color.White) == white
      check board.hasInsufficientMaterial(Color.Black) == black
      check board.isInsufficientMaterial() == (white and black)

  test "result":
    # Undetermined.
    check initBoard().result(claimDraw = true) == "*"

    # White checkmated.
    let checkmated = Board.fromFen(
      "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3").get
    check checkmated.result(claimDraw = true) == "0-1"

  test "threefold repetition":
    var board = initBoard()

    # Go back and forth with the knights to reach the starting position for
    # a second time.
    check not board.canClaimThreefoldRepetition
    check not board.isRepetition
    board.pushUcis(["g1f3", "g8f6", "f3g1", "f6g8"])

    # Once more.
    check not board.canClaimThreefoldRepetition
    check not board.isRepetition
    board.pushUcis(["g1f3", "g8f6", "f3g1"])

    # Now black can go back to the starting position, reaching it a third
    # time.
    check board.canClaimThreefoldRepetition
    check not board.isRepetition
    board.push(Move.fromUci("f6g8").get)

    # They indeed do it. Also, white can now claim.
    check board.canClaimThreefoldRepetition
    check board.isRepetition

    # But not after a different move.
    board.push(Move.fromUci("e2e4").get)
    check not board.canClaimThreefoldRepetition
    check not board.isRepetition

    # Undo moves and check if everything works backwards.
    discard board.pop() # e4
    check board.canClaimThreefoldRepetition
    discard board.pop() # Ng8
    check board.canClaimThreefoldRepetition
    while board.moveStack.len > 0:
      discard board.pop()
      check not board.canClaimThreefoldRepetition

  test "fivefold repetition":
    const fen = "rnbq1rk1/ppp3pp/3bpn2/3p1p2/2PP4/2NBPN2/PP3PPP/R1BQK2R w KQ - 3 7"
    const cycle = ["d3e2", "f6e4", "e2d3", "e4f6"]

    var board = Board.fromFen(fen).get

    # Repeat the position up to the fourth time.
    for i in 0..2:
      for uci in cycle:
        board.push(Move.fromUci(uci).get)
        check not board.isFivefoldRepetition
      check board.fen.split()[0] == fen.split()[0]
      check not board.isGameOver

    # Repeat it once more. Now it is a fivefold repetition.
    for i, uci in cycle:
      board.push(Move.fromUci(uci).get)
      if i < cycle.len - 1:
        check not board.isFivefoldRepetition
    check board.fen.split()[0] == fen.split()[0]
    check board.isFivefoldRepetition
    check board.isGameOver

    # It is also a threefold repetition.
    check board.canClaimThreefoldRepetition

    # Now no longer.
    board.pushUcis(["d1c2", "d8d7"])
    check not board.canClaimThreefoldRepetition
    check not board.isFivefoldRepetition
    board.pushUcis(["c2d2", "d7e7"])
    check not board.canClaimThreefoldRepetition
    check not board.isFivefoldRepetition

    # Give the possibility to repeat.
    board.pushUcis(["d2d1"])
    check not board.isFivefoldRepetition
    check not board.isGameOver
    check board.canClaimThreefoldRepetition
    check board.isGameOver(claimDraw = true)

    # Do, in fact, repeat.
    check not board.isFivefoldRepetition
    board.push(Move.fromUci("e7d8").get)

    # This is a threefold repetition, and also a fivefold repetition since
    # it no longer has to occur on consecutive moves.
    check board.canClaimThreefoldRepetition
    check board.isFivefoldRepetition
    check board.fen.split()[0] == fen.split()[0]

  test "trivial repetition":
    check initBoard().isRepetition(1)

  test "fifty moves":
    # Test positions from Jan Timman vs. Christopher Lutz (1995).
    var board = initBoard()
    check not board.isFiftyMoves
    check not board.canClaimFiftyMoves

    board = Board.fromFen("8/5R2/8/r2KB3/6k1/8/8/8 w - - 19 79").get
    check not board.isFiftyMoves
    check not board.canClaimFiftyMoves

    board = Board.fromFen("8/8/6r1/4B3/8/4K2k/5R2/8 b - - 68 103").get
    check not board.isFiftyMoves
    check not board.canClaimFiftyMoves

    board = Board.fromFen("6R1/7k/8/8/1r3B2/5K2/8/8 w - - 99 119").get
    check not board.isFiftyMoves
    check board.canClaimFiftyMoves

    board = Board.fromFen("8/7k/8/6R1/1r3B2/5K2/8/8 b - - 100 119").get
    check board.isFiftyMoves
    check board.canClaimFiftyMoves

    board = Board.fromFen("8/7k/8/1r3KR1/5B2/8/8/8 w - - 105 122").get
    check board.isFiftyMoves
    check board.canClaimFiftyMoves

    # Once checkmated, it is too late to claim.
    board = Board.fromFen("k7/8/NKB5/8/8/8/8/8 b - - 105 176").get
    check not board.isFiftyMoves
    check not board.canClaimFiftyMoves

    # A stalemate is a draw, but you can not and do not need to claim it by
    # the fifty-move rule.
    board = Board.fromFen("k7/3N4/1K6/1B6/8/8/8/8 b - - 99 1").get
    check board.isStalemate
    check board.isGameOver
    check not board.isFiftyMoves
    check not board.canClaimFiftyMoves
    check not board.canClaimDraw

    # Claiming ahead of a move that would itself give checkmate is valid
    # (FIDE 9.3): the move is only declared, not played.
    board = Board.fromFen("6rk/6pp/7N/5p2/6p1/8/2q5/K7 w - - 99 60").get
    check not board.isGameOver
    check board.canClaimFiftyMoves
    check board.canClaimDraw

    var mate = board
    mate.push(Move.fromUci("h6f7").get)
    check mate.isCheckmate

  test "seventyfive moves":
    var board = initBoard()
    board.halfmoveClock = 150
    check board.isSeventyfiveMoves
    board.halfmoveClock = 149
    check not board.isSeventyfiveMoves

    let outcome = initBoard().outcome
    check outcome.isNone

suite "Status":
  test "status":
    var board = initBoard()
    check board.status == {}
    check board.isValid

    discard board.removePieceAt(Square.H1)
    check Status.InvalidCastlingRights in board.status

    discard board.removePieceAt(Square.E8)
    check Status.MissingKing in board.status

    # The en passant square should be set even if no capture is actually
    # possible.
    board = initBoard()
    board.pushUcis(["e2e4"])
    check board.epSquare == some(Square.E3)
    check board.status == {}

    # But there must indeed be a pawn there.
    discard board.removePieceAt(Square.E4)
    check board.status == {Status.InvalidEpSquare}

    # King must be between the two rooks.
    board = Board.fromFen("2rrk3/8/8/8/8/8/3PPPPP/2RK4 w cd - 0 1").get
    check board.status == {Status.InvalidCastlingRights}

    # Generally valid position, but not valid standard chess position due
    # to non-standard castling rights. Chess960 start position #0.
    board = Board.fromFen(
      "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1",
      chess960 = true).get
    check board.status == {}
    board = Board.fromFen(
      "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1").get
    check board.status == {Status.InvalidCastlingRights}

    # Opposite check.
    board = Board.fromFen("4k3/8/8/8/8/8/4Q3/4K3 w - - 0 1").get
    check board.status == {Status.OppositeCheck}

    # Empty board.
    board = initEmptyBoard()
    check board.status == {Status.EmptyBoard, Status.MissingKing}

    # Too many kings.
    board = Board.fromFen(
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBKKBNR w kq - 0 1").get
    check board.status == {Status.TooManyKings, Status.TooMuchMaterial}

    # Triple check.
    board = Board.fromFen("4k3/5P2/3N4/8/8/8/4R3/4K3 b - - 0 1").get
    check board.status == {Status.ImpossibleCheck}

    # Impossible checker alignment.
    board = Board.fromFen("3R4/8/q4k2/2B5/1NK5/3b4/8/8 w - - 0 1").get
    check board.status == {Status.ImpossibleCheck}
    board = Board.fromFen("2Nq4/2K5/1b6/8/7R/3k4/7P/8 w - - 0 1").get
    check board.status == {Status.ImpossibleCheck}
    board = Board.fromFen("5R2/2P5/8/4k3/8/3rK2r/8/8 w - - 0 1").get
    check board.status == {Status.ImpossibleCheck}
    board = Board.fromFen("8/8/8/1k6/3Pp3/8/8/4KQ2 b - d3 0 1").get
    check board.status == {Status.ImpossibleCheck}

    # Checkers aligned with the opponent king are fine.
    board = Board.fromFen("8/8/5k2/p1q5/PP1rp1P1/3P1N2/2RK1r2/5nN1 w - - 0 3").get
    check board.status == {}

    # Multiple stepping checkers.
    board = Board.fromFen("8/8/N7/2k5/N7/8/8/3K4 b - - 0 1").get
    check board.status == {Status.ImpossibleCheck}

    # Too much material.
    board = Board.fromFen("4k3/8/8/8/8/8/PPPPPPPP/QQQ1K3 w - - 0 1").get
    check board.status == {Status.TooMuchMaterial}
    board = Board.fromFen("4k3/8/8/8/8/8/PPPPPPPP/B1B1KB2 w - - 0 1").get
    check board.status == {Status.TooMuchMaterial}
    board = Board.fromFen("4k3/8/8/8/8/8/PPPPPPP1/QQ2K3 w - - 0 1").get
    check board.status == {}

    # Two kings of the same color, the other missing.
    board = Board.fromFen("8/8/8/8/8/8/8/K6K w - - 0 1").get
    check board.status == {Status.MissingKing, Status.TooManyKings}

    # No castling rights with multiple kings.
    board = Board.fromFen("4k3/8/8/8/8/8/8/R3K1KR w K - 0 1").get
    check board.status == {Status.TooManyKings, Status.InvalidCastlingRights}

    # Castling right without rook.
    board = Board.fromFen("4k3/8/8/8/8/8/8/4K3 w Q - 0 1").get
    check board.castlingRights == bbA1
    check board.status == {Status.InvalidCastlingRights}

  test "impossible en passant":
    # Not a pawn there.
    var board = Board.fromFen("1b1b4/8/b1P5/2kP4/8/2b4K/8/8 w - c6 0 1").get
    check Status.InvalidEpSquare in board.status

    # Sixth rank square not empty.
    board = Board.fromFen("5K2/8/2pp2Pp/2PP4/P5Pp/2pP1Ppp/P6p/7k b - g3 0 1").get
    check Status.InvalidEpSquare in board.status

    # Seventh rank square not empty.
    board = Board.fromFen("8/7k/8/7p/8/8/8/K7 w - h6 0 1").get
    check Status.InvalidEpSquare in board.status
