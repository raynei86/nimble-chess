import std/[options, sequtils]
import nimblechess/board
import ./[minitest, positions]

const
  startFen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
  castlingFen = "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 1 1"
  kiwipeteFen =
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"
  epFen = "rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3"

proc perft(board: var Board, depth: int): int =
  ## Counts the sequences of legal moves with a length.
  if depth == 0:
    return 1
  result = 0
  for move in board.legalMoves:
    board.push(move)
    result += board.perft(depth - 1)
    board.pop()

proc legalUcis(board: Board): seq[string] =
  result = @[]
  for move in board.legalMoves:
    result.add(move.uci)

suite "Making moves":
  test "push and pop":
    var board = initBoard()
    let e4 = move("e2e4")
    board.push(e4)
    check board == position(
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")
    check board.epSquare == some(Square.E3)
    check board.peek == e4
    check board.moveCount == 1

    let nf6 = move("g8f6")
    board.push(nf6)
    check board == position(
      "rnbqkb1r/pppppppp/5n2/8/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 1 2")
    check board.epSquare.isNone
    check toSeq(board.moveStack) == @[e4, nf6]

    check board.pop() == nf6
    check board.pop() == e4
    check board == position(startFen)
    check board.zobrist == initBoard().zobrist
    check board.moveCount == 0

  test "the move stack":
    let start = position(castlingFen)
    var board = start
    board.push(move("e1e2"))
    board.push(move("e8e7"))
    let copy = board
    check board.root == start
    check board.root.moveCount == 0
    check start.root == start
    check board.withoutStack == board
    check board.withoutStack.moveCount == 0
    check board.moveCount == 2

    board.clearStack()
    check board.moveCount == 0
    check board == copy
    check copy.moveCount == 2

  test "changing the position clears the move stack":
    var pushed = initBoard()
    pushed.push(move("e2e4"))

    template checkCleared(change: untyped) =
      block:
        var board {.inject.} = pushed
        change
        check board.moveCount == 0

    checkCleared: board.turn = White
    checkCleared: board.castlingRights = {}
    checkCleared: board.epSquare = none[Square]()
    checkCleared: board.halfmoveClock = 5
    checkCleared: board.fullmoveNumber = 5
    checkCleared: board.base = initBaseBoard()
    checkCleared: board.removePieceAt(Square.A1)
    checkCleared: board.setPieceAt(Square.A3, Piece(pieceType: Pawn,
      color: White))
    checkCleared: board.setPieceMap([])
    check pushed.mirror.moveCount == 0
    check pushed.transform(flipVertical).moveCount == 0

  test "null move":
    var board = initBoard()
    board.push(Move.null)
    check board == position(
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 1 1")
    check board.hasCastlingRights(White)
    check board.pop() == Move.null
    check board == initBoard()

    # It gives up the chance to capture en passant.
    var enPassant = position(epFen)
    enPassant.push(Move.null)
    check enPassant.epSquare.isNone

  test "castling":
    var board = position(castlingFen)
    board.push(move("e1g1"))
    board.push(move("e8c8"))
    check board == position("2kr3r/8/8/8/8/8/8/R4RK1 w - - 3 2")
    board.pop()
    board.pop()
    check board == position(castlingFen)

    board.push(move("e1c1"))
    board.push(move("e8g8"))
    check board == position("r4rk1/8/8/8/8/8/8/2KR3R w - - 3 2")

  test "losing castling rights":
    for (uci, lost) in [
      ("e1e2", {WhiteKingside, WhiteQueenside}),
      ("e1g1", {WhiteKingside, WhiteQueenside}),
      ("a1b1", {WhiteQueenside}),
      ("h1g1", {WhiteKingside}),
      ("a1a8", {WhiteQueenside, BlackQueenside}),
      ("h1h8", {WhiteKingside, BlackKingside}),
    ]:
      var board = position(castlingFen)
      check board.isIrreversible(move(uci))
      board.push(move(uci))
      check board.castlingRights == allCastlingRights - lost
      board.pop()
      check board.castlingRights == allCastlingRights

  test "impossible castling rights stay impossible":
    # The king and the rook return to their squares after the first move.
    var board = position("4k3/8/8/8/8/8/8/3K3R w KQkq - 0 1")
    check board.castlingRights == allCastlingRights
    for uci in ["d1e1", "e8d8", "h1h2", "d8e8", "h2h1", "e8d8"]:
      board.push(move(uci))
      check board.castlingRights == {}
      check board.zobrist == board.computeZobrist
    check toSeq(board.castlingMoves).len == 0

    for i in 0 ..< 6:
      board.pop()
    check board.castlingRights == allCastlingRights

  test "en passant":
    var board = position(epFen)
    board.push(move("e5d6"))
    check board == position(
      "rnbqkbnr/ppp1pppp/3P4/8/8/8/PPPP1PPP/RNBQKBNR b KQkq - 0 3")

    var black = position("4k3/8/8/8/3pP3/8/8/4K3 b - e3 0 1")
    black.push(move("d4e3"))
    check black == position("4k3/8/8/8/8/4p3/8/4K3 w - - 0 2")

    # Another piece that moves to the same square does not capture the pawn.
    var knight = position("4k3/8/8/8/4P1n1/8/8/4K3 b - e3 0 1")
    knight.push(move("g4e3"))
    check knight == position("4k3/8/8/8/4P3/4n3/8/4K3 w - - 1 2")

  test "promotion":
    var board = position("n3k3/1P6/8/8/8/8/8/4K3 w - - 5 1")
    board.push(move("b7a8r"))
    check board == position("R3k3/8/8/8/8/8/8/4K3 b - - 0 1")
    board.pop()
    board.push(move("b7b8n"))
    check board == position("nN2k3/8/8/8/8/8/8/4K3 b - - 0 1")

  test "copies are independent":
    var board = initBoard()
    let copy = board
    board.push(move("e2e4"))
    check copy == initBoard()
    check copy.moveCount == 0

suite "Move information":
  test "captures":
    let board = position(
      "r1bqkb1r/p3np2/2n1p2p/1p4pP/2pP4/4PQ1N/1P2BPP1/RNB1K2R w KQkq g6 0 11")
    for (uci, isCapture, isEnPassant, isZeroing, isIrreversible) in [
      ("h5g6", true, true, true, true),
      ("f3f7", true, false, true, true),
      ("b2b3", false, false, true, true),
      ("e2d3", false, false, false, true),
    ]:
      check board.isCapture(move(uci)) == isCapture
      check board.isEnPassant(move(uci)) == isEnPassant
      check board.isZeroing(move(uci)) == isZeroing
      check board.isIrreversible(move(uci)) == isIrreversible

  test "a pawn that advances does not capture en passant":
    # The en passant square is impossible here.
    let board = position("4k3/8/8/4P3/8/8/8/4K3 w - e6 0 1")
    check not board.isEnPassant(move("e5e6"))
    check not board.isCapture(move("e5e6"))

  test "irreversible moves":
    let board = position(castlingFen)
    check board.isIrreversible(move("e1e2"))
    check board.isIrreversible(move("h1h2"))
    check board.isIrreversible(move("a1a8"))
    let noRights = position("r3k2r/8/8/8/8/8/8/R3K2R w - - 0 1")
    check not noRights.isIrreversible(move("e1e2"))
    check not noRights.isIrreversible(move("h1h2"))
    check noRights.isIrreversible(move("a1a8"))

  test "the null move changes nothing on a1":
    let board = position("r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1")
    check not board.isCapture(Move.null)
    check not board.isZeroing(Move.null)
    check not board.isIrreversible(Move.null)
    check not board.isPseudoLegal(Move.null)
    check not board.isLegal(Move.null)

  test "castling":
    let board = position(castlingFen)
    for (uci, kingside, queenside) in [
      ("e1g1", true, false),
      ("e1c1", false, true),
      ("e1f1", false, false),
      ("e1d2", false, false),
      ("h1f1", false, false),
      ("a1c1", false, false),
    ]:
      check board.isCastling(move(uci)) == (kingside or queenside)
      check board.isKingsideCastling(move(uci)) == kingside
      check board.isQueensideCastling(move(uci)) == queenside
      check not board.isCapture(move(uci))

  test "check":
    let check1 = position("4k3/8/8/8/8/8/4r3/4K2R w K - 0 1")
    check check1.checkers == bbE2
    check check1.isCheck
    check not check1.wasIntoCheck

    let double = position("4r1k1/8/8/8/1b6/8/8/4K3 w - - 0 1")
    check double.checkers == (bbE8 or bbB4)

    let illegal = position("4r1k1/8/8/8/8/8/8/4K3 b - - 0 1")
    check not illegal.isCheck
    check illegal.wasIntoCheck

    let quiet = position("4k3/8/8/8/8/8/4p3/4R2K w - - 0 1")
    check quiet.givesCheck(move("e1e2"))
    check not quiet.givesCheck(move("h1h2"))

  test "find move":
    let board = position("4k3/1P6/8/8/8/8/3P4/4K2R w K - 0 1")
    check board.findMove(Square.D2, Square.D4) == some(move("d2d4"))
    check board.findMove(Square.B7, Square.B8) == some(move("b7b8q"))
    check board.findMove(Square.B7, Square.B8, some(Knight)) ==
      some(move("b7b8n"))
    check board.findMove(Square.E1, Square.G1) == some(move("e1g1"))
    check board.findMove(Square.D2, Square.D8).isNone
    check board.findMove(Square.E1, Square.A1).isNone
    check board.findMove(Square.E1, Square.H1).isNone

suite "Legal moves":
  test "starting position":
    check initBoard().legalUcis.len == 20
    check toSeq(initBoard().pseudoLegalMoves).len == 20
    check Board().legalUcis.len == 0

  test "legal and illegal moves":
    let board = position("3k4/6P1/7P/8/K7/8/8/4R3 w - - 0 1")
    for (uci, isLegal) in [
      ("e1g1", true),
      ("g7g8r", true),
      ("g7g8", false),
      ("g7g8p", false),
      ("g7g8k", false),
      ("h6h7n", false),
      ("a5b5q", false),
      ("a4a6", false),
      ("d8d7", false),
    ]:
      check board.isLegal(move(uci)) == isLegal
      check board.isPseudoLegal(move(uci)) == isLegal

  test "the king may not move into check":
    let board = position("4k3/8/8/8/8/8/r7/4K3 w - - 0 1")
    check board.isPseudoLegal(move("e1e2"))
    check not board.isLegal(move("e1e2"))
    check board.legalUcis == @["e1f1", "e1d1"]

    # The king does not protect the squares behind it.
    let behind = position("4k3/8/8/8/8/8/8/r3K3 w - - 0 1")
    check not behind.isLegal(move("e1f1"))
    check behind.isLegal(move("e1e2"))

  test "pinned pieces":
    let board = position("4r1k1/8/8/b7/8/2P5/4R3/4K3 w - - 0 1")
    check board.isLegal(move("e2e8"))
    check not board.isLegal(move("e2d2"))
    check not board.isLegal(move("c3c4"))

  test "answers to a check":
    let board = position("4k3/8/8/8/4r3/8/3P4/3QK1N1 w - - 0 1")
    check board.isLegal(move("g1e2"))
    check board.isLegal(move("d1e2"))
    check not board.isLegal(move("d2d3"))
    check not board.isLegal(move("d1c2"))

    # Only the king can answer a double check.
    let double = position("4r1k1/8/8/8/1b6/P7/8/R3K1N1 w Q - 0 1")
    check double.checkers.len == 2
    check double.isPseudoLegal(move("a3b4"))
    check double.legalUcis == @["e1f2", "e1f1", "e1d1"]

    # A pinned piece cannot answer the check of another piece.
    let pinned = position("4k3/8/8/8/1b6/2N5/4r3/4K3 w - - 0 1")
    check pinned.isPseudoLegal(move("c3e2"))
    check pinned.legalUcis == @["e1e2", "e1f1", "e1d1"]

  test "castling through pieces and attacks":
    proc castles(fen: string): seq[string] =
      result = @[]
      let board = position(fen)
      for move in board.castlingMoves:
        check board.isLegal(move)
        result.add(move.uci)

    check castles(castlingFen) == @["e1g1", "e1c1"]
    check castles("r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1") == @["e8g8", "e8c8"]
    check castles("4k3/8/8/8/8/8/8/RN2K1NR w KQ - 0 1").len == 0
    check castles("4kr2/8/8/8/8/8/8/R3K2R w KQ - 0 1") == @["e1c1"]
    check castles("4k1r1/8/8/8/8/8/8/R3K2R w KQ - 0 1") == @["e1c1"]
    check castles("3rk3/8/8/8/8/8/8/R3K2R w KQ - 0 1") == @["e1g1"]
    check castles("2r1k3/8/8/8/8/8/8/R3K2R w KQ - 0 1") == @["e1g1"]
    check castles("4r1k1/8/8/8/8/8/8/R3K2R w KQ - 0 1").len == 0
    # The rook may pass an attacked square.
    check castles("1r2k3/8/8/8/8/8/8/R3K2R w KQ - 0 1") == @["e1g1", "e1c1"]

  test "en passant":
    var board = position(
      "rnbqkbnr/pppppp2/7p/6pP/8/8/PPPPPPP1/RNBQKBNR w KQkq g6 0 3")
    check board.isLegal(move("h5g6"))
    check board.hasLegalEnPassant
    check toSeq(board.legalEnPassant) == @[move("h5g6")]
    board.push(move("g1f3"))
    check not board.isLegal(move("h5g6"))
    check not board.hasPseudoLegalEnPassant

  test "en passant can expose the king":
    for (fen, uci) in [
      # Both pawns leave the rank of the king.
      ("8/8/8/r2Pp2K/8/8/4k3/8 w - e6 0 1", "d5e6"),
      # The captured pawn covered a diagonal.
      ("8/8/8/5k2/4Pp2/8/2B5/4K3 b - e3 0 1", "f4e3"),
      # The capturing pawn is pinned on a file.
      ("8/5K2/8/3k4/3pP3/8/8/3R4 b - e3 0 1", "d4e3"),
    ]:
      let board = position(fen)
      check board.isPseudoLegal(move(uci))
      check not board.isLegal(move(uci))
      check board.hasPseudoLegalEnPassant
      check not board.hasLegalEnPassant

    # A pinned pawn may capture along the line of the pin.
    let pinned = position("8/2b5/8/3pP3/5K2/8/8/4k3 w - d6 0 1")
    check pinned.isLegal(move("e5d6"))
    check not pinned.isLegal(move("e5e6"))

    # Every move is only generated once, even if a rook stands where the
    # captured pawn should be.
    let impossible = position("8/4K3/8/3Pr3/8/8/8/4k3 w - e6 0 1")
    check toSeq(impossible.legalMoves(bbD5)) == @[move("d5e6")]

    # Capturing the pawn that gives check is legal.
    let checker = position("8/8/8/2k5/3Pp3/8/8/4K3 b - d3 0 1")
    check checker.isLegal(move("e4d3"))

  test "masks":
    let board = position(kiwipeteFen)
    let fromMask = bbE1 or bbE5 or bbD5 or bbG2
    let toMask = bbG1 or bbC1 or bbD7 or bbE6 or bbG4 or bbH3
    var expected: seq[Move] = @[]
    for move in board.legalMoves:
      if move.fromSquare in fromMask and move.toSquare in toMask:
        expected.add(move)
    check expected.len == 7
    check toSeq(board.legalMoves(fromMask, toMask)) == expected
    check toSeq(board.castlingMoves(bbAll, bbG1)) == @[move("e1g1")]
    check toSeq(board.castlingMoves(bbA1, bbAll)).len == 0

  test "a loop can push moves":
    var board = initBoard()
    let moves = toSeq(board.legalMoves)
    var seen: seq[Move] = @[]
    for move in board.legalMoves:
      seen.add(move)
      board.push(Move.null)
      board.setPieceAt(Square.E4, Piece(pieceType: Queen, color: Black))
    check seen == moves

  test "pseudo-legal moves":
    let samples = [move("a2a4"), move("c1e3"), move("g8f6"), move("d7d8q"),
                   move("e5e4")]
    for fen in [
      startFen,
      kiwipeteFen,
      "rnbqkbnr/pp1ppppp/2p5/8/6P1/2P5/PP1PPP1P/RNBQKBNR b KQkq - 0 1",
      "rn2kbnr/p1q1ppp1/1ppp3p/8/4B1b1/2P4P/PPQPPP2/RNB1K1NR w KQkq - 0 1",
      "rn3b1r/1kq1p3/2pQ1npp/Pp6/4b3/2PPP2P/P4P2/RNB1KB2 w Q - 0 1",
      "rnbqk1nr/p2p3p/1p5b/2pPppp1/8/P7/1PPQPPPP/RNB1KBNR w KQkq c6 0 1",
      "1n4kr/2B4p/2nb2b1/ppp5/P1PpP3/3P4/5K2/1N1R4 b - c3 0 1",
      "r2n3r/1bNk2pp/6P1/pP3p2/3pPqnP/1P1P1p1R/2P3B1/Q1B1bKN1 b - e3 0 1",
    ]:
      let board = position(fen)
      let generated = toSeq(board.pseudoLegalMoves)
      for move in generated:
        check board.isPseudoLegal(move)
      for move in samples:
        check board.isPseudoLegal(move) == (move in generated)

  test "captures and quiet moves":
    for fen in [
      startFen,
      castlingFen,
      kiwipeteFen,
      epFen,
      "4k3/P7/8/8/8/8/8/4K3 w - - 0 1",
      "n3k3/P7/8/8/8/8/8/4K3 w - - 0 1",
      "4k3/8/8/8/8/8/4r3/4K3 w - - 0 1",
      "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3",
      # A piece that is not a pawn moves to the en passant square.
      "4k3/8/8/8/4P1n1/8/8/4K3 b - e3 0 1",
      "4k3/8/8/8/3pP1n1/8/8/4K3 b - e3 0 1",
    ]:
      let board = position(fen)
      let legal = toSeq(board.legalMoves)
      let captures = toSeq(board.legalCaptures)
      let quietMoves = toSeq(board.legalQuietMoves)
      check captures.len + quietMoves.len == legal.len
      for move in legal:
        check (move in captures) == board.isCapture(move)
        check (move in quietMoves) == not board.isCapture(move)

      let pseudoLegal = toSeq(board.pseudoLegalMoves)
      let pseudoCaptures = toSeq(board.pseudoLegalCaptures)
      let pseudoQuietMoves = toSeq(board.pseudoLegalQuietMoves)
      check pseudoCaptures.len + pseudoQuietMoves.len == pseudoLegal.len
      for move in pseudoLegal:
        check (move in pseudoCaptures) == board.isCapture(move)
        check (move in pseudoQuietMoves) == not board.isCapture(move)

  test "legal moves do not leave the king in check":
    for fen in [
      kiwipeteFen,
      "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
      "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
      "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3",
      "4k3/8/8/2b5/3P4/4K3/8/8 w - - 0 1",
      "4r1k1/8/8/8/1b6/P7/8/R3K1N1 w Q - 0 1",
    ]:
      var board = position(fen)
      let legal = toSeq(board.legalMoves)
      for move in toSeq(board.pseudoLegalMoves):
        board.push(move)
        check board.wasIntoCheck == (move notin legal)
        board.pop()

  test "several kings":
    for fen in [
      "7r/8/8/8/8/8/8/K6K w - - 0 1",
      "r7/8/8/8/8/8/8/K6K w - - 0 1",
      "r6r/8/8/8/8/8/8/K6K w - - 0 1",
    ]:
      let board = position(fen)
      check board.isCheck
      let legal = toSeq(board.legalMoves)
      for move in board.pseudoLegalMoves:
        check board.isLegal(move) == (move in legal)
        var pushed = board
        pushed.push(move)
        check pushed.wasIntoCheck == (move notin legal)

    # A piece can be pinned to one of the kings.
    var board = position("8/6b1/8/8/K2R3r/8/8/K7 w - - 0 1")
    check toSeq(board.legalMoves(bbD4)).len == 0
    board.removePieceAt(Square.G7)
    check toSeq(board.legalMoves(bbD4)).len == 6

suite "Comparing boards":
  test "equal positions":
    var a = initBoard()
    var b = initBoard()
    check a == b
    a.push(move("d2d4"))
    b.push(move("d2d3"))
    check a != b

    # The move stacks may differ.
    a.clearStack()
    b.pop()
    b.push(move("d2d4"))
    check a == b

  test "every part of the state counts":
    check position("4k3/8/8/8/8/8/8/4K3 w - - 0 1") !=
      position("4k3/8/8/8/8/8/8/4K3 b - - 0 1")

    let board = position(epFen)
    var other = board
    other.castlingRights = {WhiteKingside}
    check other != board
    other = board
    other.epSquare = none[Square]()
    check other != board
    other = board
    other.halfmoveClock = 1
    check other != board
    other = board
    other.fullmoveNumber = 4
    check other != board
    other = board
    other.removePieceAt(Square.A2)
    check other != board

  test "rights that cannot be used do not count":
    var board = position("4k3/8/8/8/4P3/8/8/4K3 b - - 0 1")
    let other = board
    board.epSquare = some(Square.E3)
    board.castlingRights = {WhiteKingside}
    check board == other

  test "mirror":
    let board = position(
      "r1bq1r2/pp2n3/4N2k/3pPppP/1b1n2Q1/2N5/PP3PP1/R1B1K2R w KQ g6 0 15")
    check board.mirror == position(
      "r1b1k2r/pp3pp1/2n5/1B1N2q1/3PpPPp/4n2K/PP2N3/R1BQ1R2 b kq g3 0 15")
    check board.mirror.mirror == board

suite "Perft":
  for (name, fen, expected) in [
    ("starting position", startFen, @[1, 20, 400, 8902, 197281]),
    ("kiwipete", kiwipeteFen, @[1, 48, 2039, 97862]),
    ("position 3", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
     @[1, 14, 191, 2812, 43238]),
    ("position 4",
     "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
     @[1, 6, 264, 9467]),
    ("position 4 mirrored",
     "r2q1rk1/pP1p2pp/Q4n2/bbp1p3/Np6/1B3NBn/pPPP1PPP/R3K2R b KQ - 0 1",
     @[1, 6, 264, 9467]),
    ("position 5",
     "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
     @[1, 44, 1486, 62379]),
    ("position 6",
     "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 1",
     @[1, 46, 2079, 89890]),
  ]:
    test name:
      var board = position(fen)
      for depth in 0 ..< expected.len:
        check board.perft(depth) == expected[depth]
      check board == position(fen)
