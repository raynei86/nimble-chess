import nimblechess/board
import ./[minitest, positions]

proc pushAll(board: var Board, ucis: openArray[string]) =
  for uci in ucis:
    board.push(move(uci))

# This does not compile if `board.nim` exports the modules with these names.
let outcome = initBoard().outcome
let status = initBoard().status

suite "Game end":
  test "checkmate":
    var board = initBoard()
    board.pushAll(["e2e4", "e7e5", "d1f3", "b8c6", "f1c4", "a8b8"])
    check not board.isCheckmate
    check not board.isStalemate
    check not board.isGameOver
    check board.outcome.isNone

    board.push(move("f3f7"))
    check board.isCheckmate
    check not board.isStalemate
    check board.isGameOver
    check board.isGameOver(claimDraw = true)
    check board.result == "1-0"

    let outcome = board.outcome.get
    check outcome.termination == Termination.Checkmate
    check outcome.winner == some(White)

  test "checkmate by black":
    let board = position(
      "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3")
    check board.outcome.get.winner == some(Black)
    check board.result == "0-1"
    check board.result(claimDraw = true) == "0-1"

  test "stalemate":
    let board = position("7K/7P/7k/8/6q1/8/8/8 w - - 0 1")
    check board.isStalemate
    check not board.isCheckmate
    check board.isGameOver
    check board.result == "1/2-1/2"

    let outcome = board.outcome.get
    check outcome.termination == Termination.Stalemate
    check outcome.winner.isNone

  test "check is not the end":
    let board = position("4k3/8/8/8/8/8/4r3/4K3 w - - 0 1")
    check board.isCheck
    check not board.isCheckmate
    check not board.isStalemate

  test "undecided game":
    check outcome.isNone
    check initBoard().result == "*"
    check initBoard().result(claimDraw = true) == "*"

  test "insufficient material":
    # The position, and whether white and black cannot win.
    let cases = [
      ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        false, false),
      ("k1K1B1B1/8/8/8/8/8/8/8 w - - 7 32", true, true),
      ("kbK1B1B1/8/8/8/8/8/8/8 w - - 7 32", false, false),
      ("8/5k2/8/8/8/8/3K4/8 w - - 0 1", true, true),
      ("8/3k4/8/8/2N5/8/3K4/8 b - - 0 1", true, true),
      ("8/3k4/8/8/2NN4/8/3K4/8 b - - 0 1", false, true),
      ("8/3kq3/8/8/2N5/8/3K4/8 b - - 0 1", true, false),
      ("8/3kp3/8/8/2N5/8/3K4/8 b - - 0 1", false, false),
      ("8/3kn3/8/8/2N5/8/3K4/8 b - - 0 1", false, false),
      ("8/4rk2/8/8/8/8/3K4/8 w - - 0 1", true, false),
      ("8/4qk2/8/8/8/8/3K4/8 w - - 0 1", true, false),
      ("8/4pk2/8/8/8/8/3K4/8 w - - 0 1", true, false),
      ("8/4bk2/8/8/8/8/3KB3/8 w - - 0 1", false, false),
      ("8/4pk2/8/8/8/8/3KB3/8 w - - 0 1", false, false),
      ("8/4nk2/8/8/8/8/3KB3/8 w - - 0 1", false, false),
      ("8/8/3Q4/2bK4/B7/8/1k6/8 w - - 1 68", false, false),
      ("8/5k2/8/8/8/4B3/3K1B2/8 w - - 0 1", true, true),
      ("5K2/8/8/1B6/8/k7/6b1/8 w - - 0 39", true, true),
      ("8/8/8/4k3/5b2/3K4/8/2B5 w - - 0 33", true, true),
    ]
    for (fen, white, black) in cases:
      let board = position(fen)
      check board.hasInsufficientMaterial(White) == white
      check board.hasInsufficientMaterial(Black) == black
      check board.isInsufficientMaterial == (white and black)

    let outcome = position("8/5k2/8/8/8/8/3K4/8 w - - 0 1").outcome.get
    check outcome.termination == Termination.InsufficientMaterial
    check outcome.winner.isNone

  test "fifty moves":
    # Positions from Jan Timman vs. Christopher Lutz (1995).
    let cases = [
      ("8/5R2/8/r2KB3/6k1/8/8/8 w - - 19 79", false, false),
      ("8/8/6r1/4B3/8/4K2k/5R2/8 b - - 68 103", false, false),
      ("6R1/7k/8/8/1r3B2/5K2/8/8 w - - 98 119", false, false),
      ("6R1/7k/8/8/1r3B2/5K2/8/8 w - - 99 119", false, true),
      ("8/7k/8/6R1/1r3B2/5K2/8/8 b - - 100 119", true, true),
      ("8/7k/8/1r3KR1/5B2/8/8/8 w - - 105 122", true, true),
      # A checkmate or a stalemate ends the game first.
      ("k7/8/NKB5/8/8/8/8/8 b - - 105 176", false, false),
      ("k7/3N4/1K6/1B6/8/8/8/8 b - - 99 1", false, false),
      ("k7/3N4/1K6/1B6/8/8/8/8 b - - 100 1", false, false),
      # The next move may give checkmate, because it does not have to be made.
      ("6rk/6pp/7N/5p2/6p1/8/2q5/K7 w - - 99 60", false, true),
      # Every legal move is a pawn move or a capture.
      ("7k/8/8/8/8/6q1/P7/7K w - - 99 60", false, false),
      ("k7/8/8/8/8/2n5/1r6/K7 w - - 99 60", false, false),
    ]
    for (fen, isFiftyMoves, canClaim) in cases:
      let board = position(fen)
      check board.isFiftyMoves == isFiftyMoves
      check board.canClaimFiftyMoves == canClaim
      check board.canClaimDraw == canClaim

    let board = position("8/7k/8/6R1/1r3B2/5K2/8/8 b - - 100 119")
    check not board.isGameOver
    check board.isGameOver(claimDraw = true)
    check board.outcome(claimDraw = true).get.termination ==
      Termination.FiftyMoves
    check board.result(claimDraw = true) == "1/2-1/2"

  test "seventy-five moves":
    var board = initBoard()
    board.halfmoveClock = 149
    check not board.isSeventyfiveMoves
    check not board.isGameOver

    board.halfmoveClock = 150
    check board.isSeventyfiveMoves
    check board.outcome.get.termination == Termination.SeventyfiveMoves
    check board.outcome.get.winner.isNone

    # A checkmate counts, even if it is the last of the moves.
    let checkmate = position("k7/8/NKB5/8/8/8/8/8 b - - 150 176")
    check not checkmate.isSeventyfiveMoves
    check checkmate.outcome.get.termination == Termination.Checkmate

suite "Repetition":
  test "threefold repetition":
    var board = initBoard()
    check board.isRepetition(1)
    check not board.isRepetition(2)
    check not board.canClaimThreefoldRepetition

    board.pushAll(["g1f3", "g8f6", "f3g1", "f6g8"])
    check board.isRepetition(2)
    check not board.isRepetition
    check not board.canClaimThreefoldRepetition

    # Black can reach the starting position for the third time.
    board.pushAll(["g1f3", "g8f6", "f3g1"])
    check not board.isRepetition
    check board.canClaimThreefoldRepetition
    check board.canClaimDraw
    check not board.isGameOver
    check board.outcome(claimDraw = true).get.termination ==
      Termination.ThreefoldRepetition

    board.push(move("f6g8"))
    check board.isRepetition
    check not board.isRepetition(4)
    check board.canClaimThreefoldRepetition

    board.push(move("e2e4"))
    check not board.isRepetition(2)
    check not board.canClaimThreefoldRepetition

    # Taking back the moves takes back the repetitions.
    board.pop()
    check board.canClaimThreefoldRepetition
    board.pop()
    check board.canClaimThreefoldRepetition
    while board.moveCount > 0:
      board.pop()
      check not board.canClaimThreefoldRepetition

  test "claiming the current position":
    # Every return to the starting position was different, so no next move can
    # repeat a position for the third time.
    var board = initBoard()
    board.pushAll(["g1f3", "g8f6", "f3g1", "f6g8"])
    board.pushAll(["b1c3", "b8c6", "c3b1", "c6b8"])
    check board.isRepetition
    check board.canClaimThreefoldRepetition
    board.push(move("g1f3"))
    check not board.canClaimThreefoldRepetition

  test "fivefold repetition":
    let cycle = ["d3e2", "f6e4", "e2d3", "e4f6"]
    var board = position(
      "rnbq1rk1/ppp3pp/3bpn2/3p1p2/2PP4/2NBPN2/PP3PPP/R1BQK2R w KQ - 3 7")
    for i in 2..4:
      board.pushAll(cycle)
      check board.isRepetition(i)
      check not board.isFivefoldRepetition
      check not board.isGameOver

    board.pushAll(cycle)
    check board.isFivefoldRepetition
    check board.canClaimThreefoldRepetition
    check board.outcome.get.termination == Termination.FivefoldRepetition
    check board.outcome.get.winner.isNone

    # Queen moves in between do not matter, only that the position is the same.
    board.pushAll(["d1c2", "d8d7", "c2d2", "d7e7"])
    check not board.isRepetition(2)
    check not board.canClaimThreefoldRepetition
    board.push(move("d2d1"))
    check not board.isGameOver
    check board.canClaimThreefoldRepetition
    board.push(move("e7d8"))
    check board.isFivefoldRepetition

  test "lost castling rights make a new position":
    var board = position("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
    let cycle = ["h1g1", "h8g8", "g1h1", "g8h8"]
    board.pushAll(cycle)
    check not board.isRepetition(2)
    board.pushAll(cycle)
    check board.isRepetition(2)
    check not board.isRepetition(3)

  test "impossible castling rights do not make a new position":
    var board = position("4k3/8/8/8/8/8/8/R3K3 w KQkq - 0 1")
    board.castlingRights = {WhiteKingside, BlackKingside}
    board.pushAll(["a1a2", "e8e7", "a2a1", "e7e8"])
    check board.isRepetition(2)

  test "a lost en passant capture makes a new position":
    let cycle = ["e1e2", "e8e7", "e2e1", "e7e8"]
    var board = position("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")
    check board.hasLegalEnPassant
    board.pushAll(cycle)
    check not board.isRepetition(2)
    board.pushAll(cycle)
    check board.isRepetition(2)
    check not board.isRepetition(3)

  test "an illegal en passant capture does not make a new position":
    # The pawn is pinned by the rook, so it could never capture.
    var board = position("3k4/8/8/K2pP2r/8/8/8/8 w - d6 0 1")
    check board.hasPseudoLegalEnPassant
    check not board.hasLegalEnPassant
    board.pushAll(["a5a4", "d8d7", "a4a5", "d7d8"])
    check board.isRepetition(2)

  test "same pieces with the other color to move":
    var board = position("4k3/8/8/8/8/8/8/R3K3 w - - 0 1")
    board.pushAll(["a1a2", "e8e7", "a2a3", "e7e8", "a3a1"])
    check not board.isRepetition(2)

  test "null moves":
    var board = initBoard()
    board.push(Move())
    check not board.isRepetition(2)
    board.push(Move())
    check board.isRepetition(2)

  test "changing the position forgets the repetitions":
    var board = initBoard()
    board.pushAll(["g1f3", "g8f6", "f3g1", "f6g8"])
    board.turn = White
    check not board.isRepetition(2)
    board.halfmoveClock = 100
    check not board.isRepetition(2)

suite "Status":
  test "valid positions":
    check status == {}
    check initBoard().isValid
    for fen in [
      # Two checkers with only the other king between them.
      "8/8/5k2/p1q5/PP1rp1P1/3P1N2/2RK1r2/5nN1 w - - 0 3",
      # Two queens and seven pawns.
      "4k3/8/8/8/8/8/PPPPPPP1/QQ2K3 w - - 0 1",
      # The pawn gives check after moving two squares.
      "8/8/8/2k5/3Pp3/8/8/4K3 b - d3 0 1",
      # The pawn uncovered the check by moving two squares.
      "8/8/8/8/3P4/8/k6R/4K3 b - d3 0 1",
    ]:
      check position(fen).status == {}

  test "castling rights":
    var board = initBoard()
    board.removePieceAt(Square.H1)
    check board.status == {Status.InvalidCastlingRights}
    check not board.isValid

    check position("4k3/8/8/8/8/8/8/4K3 w Q - 0 1").status ==
      {Status.InvalidCastlingRights}
    check position("4k3/8/8/8/8/8/8/R3K1KR w K - 0 1").status ==
      {Status.TooManyKings, Status.InvalidCastlingRights}

  test "kings":
    check Board().status == {Status.EmptyBoard, Status.MissingKing}
    check position("4k3/8/8/8/8/8/8/8 w - - 0 1").status ==
      {Status.MissingKing}
    check position("8/8/8/8/8/8/8/K6K w - - 0 1").status ==
      {Status.MissingKing, Status.TooManyKings}
    check position(
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBKKBNR w kq - 0 1").status ==
      {Status.TooManyKings, Status.TooMuchMaterial}

  test "material":
    for fen in [
      "4k3/8/8/8/8/8/PPPPPPPP/QQQ1K3 w - - 0 1",
      "4k3/8/8/8/8/8/PPPPPPPP/B1B1KB2 w - - 0 1",
      "4k3/8/8/8/8/8/PPPPPPPP/3BKB2 w - - 0 1",
      "4k3/8/8/8/8/8/PPPPPPPP/1NNNK3 w - - 0 1",
      "4k3/8/8/8/8/8/PPPPPPPP/RRR1K3 w - - 0 1",
      "4k3/8/8/8/8/P7/PPPPPPPP/4K3 w - - 0 1",
      "rrr1k3/pppppppp/8/8/8/8/8/4K3 w - - 0 1",
    ]:
      check position(fen).status == {Status.TooMuchMaterial}
    check position("4k3/8/8/8/8/8/8/P3K3 w - - 0 1").status ==
      {Status.PawnsOnBackrank}
    check position("p3k3/8/8/8/8/8/8/4K3 w - - 0 1").status ==
      {Status.PawnsOnBackrank}

  test "en passant square":
    # It is set after every double pawn push, even if no pawn can capture.
    var board = initBoard()
    board.push(move("e2e4"))
    check board.epSquare == some(Square.E3)
    check board.status == {}
    board.push(move("e7e5"))
    check board.status == {}

    board.removePieceAt(Square.E5)
    check board.status == {Status.InvalidEpSquare}

    for fen in [
      # The pawn has the wrong color.
      "4k3/8/8/8/4p3/8/8/4K3 b - e3 0 1",
      # The square is on the wrong rank for the color to move.
      "4k3/8/8/4p3/8/8/8/4K3 w - e3 0 1",
      "4k3/8/8/8/4P3/8/8/4K3 b - e6 0 1",
      # Something is on the square.
      "4k3/8/8/8/4P3/4N3/8/4K3 b - e3 0 1",
      # Something is on the square that the pawn came from.
      "4k3/8/8/8/4P3/8/4N3/4K3 b - e3 0 1",
      "8/7k/8/7p/8/8/8/K7 w - h6 0 1",
    ]:
      check position(fen).status == {Status.InvalidEpSquare}

  test "checks":
    check position("4k3/8/8/8/8/8/4Q3/4K3 w - - 0 1").status ==
      {Status.OppositeCheck}
    for fen in [
      # Three checkers.
      "4k3/5P2/3N4/8/8/8/4R3/4K3 b - - 0 1",
      "4R3/8/8/4k3/2N5/8/8/B3K3 b - - 0 1",
      # Two checkers on one line with the king.
      "3R4/8/q4k2/2B5/1NK5/3b4/8/8 w - - 0 1",
      "2Nq4/2K5/1b6/8/7R/3k4/7P/8 w - - 0 1",
      "5R2/2P5/8/4k3/8/3rK2r/8/8 w - - 0 1",
      # Two knights.
      "8/8/N7/2k5/N7/8/8/3K4 b - - 0 1",
      # A checker that the last pawn move cannot have uncovered.
      "8/8/8/1k6/3Pp3/8/8/4KQ2 b - d3 0 1",
      # The pawn uncovered this check, but the rook gave check before that.
      "8/8/8/8/R2P1k2/8/8/2B1K3 b - d3 0 1",
      # The last move was a pawn push, but there are two checkers.
      "8/8/8/2k5/3Pp3/8/8/2R1K3 b - d3 0 1",
    ]:
      check position(fen).status == {Status.ImpossibleCheck}
