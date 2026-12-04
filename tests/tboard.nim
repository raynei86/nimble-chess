import std/[options, sequtils, unittest]
import nimblechess

func perft(board: var Board, depth: int): uint64 =
  ## Counts legal move sequences of the given depth.
  if depth == 0:
    return 1
  var nodes: uint64 = 0
  # Inline iterators take the board by value, so it is safe to push and pop
  # moves while iterating over its moves.
  for move in board.generateLegalMoves():
    board.push(move)
    nodes += perft(board, depth - 1)
    discard board.pop()
  nodes

suite "Board":
  test "default position":
    let board = initBoard()
    check board.pieceAt(Square.B1) == Piece.fromSymbol("N")
    check board.fen == startingFen
    check board.boardFen == startingBoardFen
    check board.turn == Color.White
    check board.ply == 0
    check board.pieceCount == 32
    check board.halfmoveClock == 0
    check board.fullmoveNumber == 1
    check board.castlingRights == bbCorners
    check board.epSquare.isNone
    check board.moveStack.len == 0
    check len(toSeq(board.legalMoves)) == 20
    check len(toSeq(board.pseudoLegalMoves)) == 20

  test "empty board":
    var board = initBoard()
    board.clear()
    check board.fen == "8/8/8/8/8/8/8/8 w - - 0 1"
    check board.castlingRights == bbEmpty
    check board.pieceCount == 0
    check board.moveStack.len == 0

  test "reset and ply":
    var board = initBoard()
    for uci in ["d2d4", "d7d5", "g1f3"]:
      board.push(Move.fromUci(uci).get)
    check board.ply == 3
    check board.moveStack.len == 3
    check board.fen == "rnbqkbnr/ppp1pppp/8/3p4/3P4/5N2/PPP1PPPP/RNBQKB1R b KQkq - 1 2"
    board.clearStack()
    check board.ply == 3
    board.reset()
    check board.fen == startingFen
    check board.ply == 0

  test "move making":
    var board = initBoard()
    let move = Move.fromUci("e2e4").get
    board.push(move)
    check board.peek == move
    check board.moveStack.len == 1
    check board.epSquare == some(Square.E3)
    check board.fen == "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
    check board.pop == move
    check board.fen == startingFen

  test "value semantics":
    var board = initBoard()
    let copy = board
    board.push(Move.fromUci("e2e4").get)
    check copy.fen == startingFen
    check copy.moveStack.len == 0

  test "fen roundtrip":
    for fen in [
      startingFen,
      "8/8/8/8/8/8/8/8 w - - 0 1",
      "8/8/8/8/8/8/8/8 b - - 100 432",
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
      "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
      "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 1",
      "4k3/8/8/8/8/8/8/4K2R w K - 0 1",
      "k6K/8/8/pppppppp/8/8/8/QqQq4 w - - 0 1",
    ]:
      let board = Board.fromFen(fen)
      check board.isOk
      check board.get.fen == fen

    check Board.fromFen("8/8/8/8/8/8/8/8 b - - 0 0").get.fen ==
      "8/8/8/8/8/8/8/8 b - - 0 1"

  test "invalid fens":
    for fen in [
      "",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR x KQkq - 0 1",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQKQ - 0 1",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w - z3 0 1",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w - - -1 1",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w - - 0 -1",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w - - 0 1 extra",
    ]:
      check Board.fromFen(fen).isErr

  test "castling":
    var board = Board.fromFen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 1 1").get

    # White castles short.
    let short = Move.fromUci("e1g1").get
    check isLegal(board, short)
    check isCastling(board, short)
    check isKingsideCastling(board, short)
    board.push(short)
    check board.pieceAt(Square.G1) == Piece.fromSymbol("K")
    check board.pieceAt(Square.F1) == Piece.fromSymbol("R")

    # Black castles long.
    let long = Move.fromUci("e8c8").get
    check isLegal(board, long)
    check isQueensideCastling(board, long)
    board.push(long)
    check board.fen == "2kr3r/8/8/8/8/8/8/R4RK1 w - - 3 2"

    # Undo both castling moves.
    discard board.pop()
    discard board.pop()
    check board.fen == "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 1 1"

    # White castles long.
    board.push(Move.fromUci("e1c1").get)
    # Black castles short.
    board.push(Move.fromUci("e8g8").get)
    check board.fen == "r4rk1/8/8/8/8/8/8/2KR3R w - - 3 2"

    discard board.pop()
    discard board.pop()
    check board.fen == "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 1 1"

  test "castling rights":
    let board = initBoard()
    check board.hasCastlingRights(Color.White)
    check board.hasKingsideCastlingRights(Color.White)
    check board.hasQueensideCastlingRights(Color.Black)
    check board.castlingXfen == "KQkq"
    check board.castlingShredderFen == "HAha"
    check not board.hasChess960CastlingRights

    let board2 = Board.fromFen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").get
    check board2.cleanCastlingRights == bbCorners
    check board2.castlingXfen == "KQkq"

    var board3 = Board.fromFen("k6K/8/8/pppppppp/8/8/8/QqQq4").get
    check board3.cleanCastlingRights == bbEmpty
    check board3.fen == "k6K/8/8/pppppppp/8/8/8/QqQq4 w - - 0 1"

    var board4 = Board.fromFen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").get
    check board4.setCastlingFen("HAha").isOk
    check board4.castlingShredderFen == "HAha"
    check board4.castlingXfen == "KQkq"
    check not board4.hasChess960CastlingRights
    check Board.fromChess960Pos(909).get.hasChess960CastlingRights

  test "find move":
    let board = Board.fromFen("4k3/1P6/8/8/8/8/3P4/4K2R w K - 0 1").get

    check board.findMove(Square.D2, Square.D4) == some(Move.fromUci("d2d4").get)
    check board.findMove(Square.B7, Square.B8) == some(Move.fromUci("b7b8q").get)
    check board.findMove(Square.B7, Square.B8, some(PieceType.Knight)) ==
      some(Move.fromUci("b7b8n").get)
    check board.findMove(Square.D2, Square.D8).isNone
    check board.findMove(Square.E1, Square.A1).isNone

    check board.findMove(Square.E1, Square.G1) == some(Move.fromUci("e1g1").get)
    check board.findMove(Square.E1, Square.H1) == some(Move.fromUci("e1g1").get)

    var chess960 = board
    chess960.chess960 = true
    check chess960.findMove(Square.E1, Square.H1) == some(Move.fromUci("e1h1").get)

  test "move info":
    var board = Board.fromFen(
      "r1bqkb1r/p3np2/2n1p2p/1p4pP/2pP4/4PQ1N/1P2BPP1/RNB1K2R w KQkq g6 0 11").get
    let capture = Move.fromUci("h5g6").get
    check board.isPseudoLegal(capture)
    check isLegal(board, capture)
    check board.isCapture(capture)
    check board.isEnPassant(capture)
    check not isCastling(board, capture)
    check board.isZeroing(capture)
    check board.isIrreversible(capture)

    let castle = Move.fromUci("e1g1").get
    check isLegal(board, castle)
    check not board.isCapture(castle)
    check not board.isZeroing(castle)

  test "gives check":
    let board = initBoard()
    let b2 = Board.fromFen("4k3/8/8/8/8/8/4p3/4R2K w - - 0 1").get
    check b2.givesCheck(Move.fromUci("e1e2").get)
    check not b2.givesCheck(Move.fromUci("h1h2").get)
    check board.fen == startingFen

  test "pseudo legality samples":
    let sampleMoves = [
      Move(fromSquare: Square.A2, toSquare: Square.A4),
      Move(fromSquare: Square.C1, toSquare: Square.E3),
      Move(fromSquare: Square.G8, toSquare: Square.F6),
      Move(fromSquare: Square.D7, toSquare: Square.D8,
           promotion: some(PieceType.Queen)),
      Move(fromSquare: Square.E5, toSquare: Square.E4),
    ]
    let sampleFens = [
      startingFen,
      "rnbqkbnr/pp1ppppp/2p5/8/6P1/2P5/PP1PPP1P/RNBQKBNR b KQkq - 0 1",
      "rnb1kbnr/ppq1pppp/2pp4/8/6P1/2P5/PP1PPPBP/RNBQK1NR w KQkq - 0 1",
      "rn2kbnr/p1q1ppp1/1ppp3p/8/4B1b1/2P4P/PPQPPP2/RNB1K1NR w KQkq - 0 1",
      "rnkq1bnr/p3ppp1/1ppp3p/3B4/6b1/2PQ3P/PP1PPP2/RNB1K1NR w KQ - 0 1",
      "rn1q1bnr/3kppp1/2pp3p/pp6/1P2b3/2PQ1N1P/P2PPPB1/RNB1K2R w KQ - 0 1",
      "rnkq1bnr/4pp2/2pQ2pp/pp6/1P5N/2P4P/P2PPP2/RNB1KB1b w Q - 0 1",
      "rn3b1r/1kq1p3/2pQ1npp/Pp6/4b3/2PPP2P/P4P2/RNB1KB2 w Q - 0 1",
      "r4br1/8/k1p2npp/Ppn1p3/P7/2PPP1qP/4bPQ1/RNB1KB2 w Q - 0 1",
      "rnbqk1nr/p2p3p/1p5b/2pPppp1/8/P7/1PPQPPPP/RNB1KBNR w KQkq c6 0 1",
      "rnb1k2r/pp1p1p1p/1q1P4/2pnpPp1/6P1/2N5/PP1BP2P/R2QKBNR w KQkq e6 0 1",
      "1n4kr/2B4p/2nb2b1/ppp5/P1PpP3/3P4/5K2/1N1R4 b - c3 0 1",
      "r2n3r/1bNk2pp/6P1/pP3p2/3pPqnP/1P1P1p1R/2P3B1/Q1B1bKN1 b - e3 0 1",
    ]
    for fen in sampleFens:
      let board = Board.fromFen(fen).get
      for move in board.generatePseudoLegalMoves():
        check board.isPseudoLegal(move)
      for move in sampleMoves:
        var generated = false
        for candidate in board.generatePseudoLegalMoves():
          if candidate == move:
            generated = true
            break
        check board.isPseudoLegal(move) == generated

  test "en passant legality":
    var board = Board.fromFen(
      "rnbqkbnr/pppppp2/7p/6pP/8/8/PPPPPPP1/RNBQKBNR w KQkq g6 0 3").get
    let move = Move.fromUci("h5g6").get
    check isLegal(board, move)
    board.push(Move.fromUci("g1f3").get)
    check not isLegal(board, move)

    var other = Board.fromFen(
      "rnbqkbnr/pp1ppppp/8/8/2pP4/2P2N2/PP2PPPP/RNBQKB1R b KQkq d3 0 3").get
    let otherMove = Move.fromUci("c4d3").get
    check isLegal(other, otherMove)
    other.push(Move.fromUci("d8c7").get)
    check not isLegal(other, otherMove)

  test "skewered en passant":
    # Horizontal pin. Non-evasion.
    let horizontal = Board.fromFen("8/8/8/r2Pp2K/8/8/4k3/8 w - e6 0 1").get
    let hm = Move.fromUci("d5e6").get
    check horizontal.isPseudoLegal(hm)
    check not isLegal(horizontal, hm)

    # Diagonal attack uncovered. Evasion attempt.
    let evasion = Board.fromFen("8/8/8/5k2/4Pp2/8/2B5/4K3 b - e3 0 1").get
    let em = Move.fromUci("f4e3").get
    check evasion.isPseudoLegal(em)
    check not isLegal(evasion, em)

    # File pin.
    let filePinned = Board.fromFen("8/5K2/8/3k4/3pP3/8/8/3R4 b - e3 0 1").get
    let fm = Move.fromUci("d4e3").get
    check filePinned.isPseudoLegal(fm)
    check not isLegal(filePinned, fm)

  test "pins":
    let board = Board.fromFen(
      "rnb1k2r/ppp2ppp/5n2/3q4/1b1P4/2N5/PP3PPP/R1BQKBNR").get
    check board.isPinned(Color.White, Square.C3)
    check board.pin(Color.White, Square.C3).mask == 0x0000_0001_0204_0810'u64
    check not board.isPinned(Color.Black, Square.F6)

  test "null moves":
    var board = initBoard()
    let before = board.fen
    board.push(Move.null)
    check board.turn == Color.Black
    check board.moveStack == @[Move.null]
    check board.fen == "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 1 1"
    check board.pop == Move.null
    check board.fen == before

  test "stateful move generation":
    # The iterator snapshots the board, so pushing and popping during
    # iteration leaves the board consistent.
    let fen = "rnbqkbnr/2pp1ppp/8/4p3/2BPP3/P1N2N2/PB3PPP/2RQ1RK1 b kq - 1 10"
    var board = Board.fromFen(fen).get
    for move in board.pseudoLegalMoves:
      board.push(move)
      for inner in board.pseudoLegalMoves:
        board.push(inner)
        discard board.pop()
      discard board.pop()
    check board.fen == fen
    check board.pieceAt(Square.G1) == Piece.fromSymbol("K")
    check board.pieceAt(Square.C1) == Piece.fromSymbol("R")

  test "equality and mirror":
    check initBoard() == initBoard()
    var a = initBoard()
    var b = initBoard()
    a.push(Move.fromUci("d2d4").get)
    b.push(Move.fromUci("d2d3").get)
    check a != b

    let board = Board.fromFen(
      "r1bq1r2/pp2n3/4N2k/3pPppP/1b1n2Q1/2N5/PP3PP1/R1B1K2R w KQ g6 0 15").get
    let mirrored = Board.fromFen(
      "r1b1k2r/pp3pp1/2n5/1B1N2q1/3PpPPp/4n2K/PP2N3/R1BQ1R2 b kq g3 0 15").get
    check board.mirror() == mirrored
    var applied = board
    applied.applyMirror()
    check applied == mirrored

  test "chess960":
    let board = Board.fromChess960Pos(909).get
    check board.chess960
    check board.fen == "rkqbrnbn/pppppppp/8/8/8/8/PPPPPPPP/RKQBRNBN w KQkq - 0 1"

    for scharnagl in 0..959:
      let positioned = Board.fromChess960Pos(scharnagl).get
      check positioned.chess960Pos() == some(scharnagl)

  test "clear":
    var board = initBoard()
    for uci in ["e2e4", "e7e5"]:
      board.push(Move.fromUci(uci).get)
    board.clear()
    check board.turn == Color.White
    check board.fullmoveNumber == 1
    check board.halfmoveClock == 0
    check board.castlingRights == bbEmpty
    check board.epSquare.isNone
    check board.pieceAt(Square.E1).isNone
    check board.pieceCount == 0
    check board.moveStack.len == 0
    check board.fen == "8/8/8/8/8/8/8/8 w - - 0 1"

  test "is legal move":
    let fen = "3k4/6P1/7P/8/K7/8/8/4R3 w - - 0 1"
    let board = Board.fromFen(fen).get

    check board.isLegal(Move.fromUci("e1g1").get)
    check board.isLegal(Move.fromUci("g7g8r").get)
    check not board.isLegal(Move.fromUci("a5b5q").get)
    check not board.isLegal(Move.fromUci("h6h7n").get)

    # Missing promotion.
    check not board.isLegal(Move.fromUci("g7g8").get)

    # Promote to pawn or king.
    check not board.isLegal(Move.fromUci("g7g8p").get)
    check not board.isPseudoLegal(Move.fromUci("g7g8p").get)
    check not board.isLegal(Move.fromUci("g7g8k").get)
    check not board.isPseudoLegal(Move.fromUci("g7g8k").get)

    check board.fen == fen

  test "promoted comparison":
    var board = initBoard()
    check board.setFen("5R2/3P4/8/8/7r/7r/7k/K7 w - - 0 1").isOk
    check board.pushSan("d8=R").isOk
    let same = Board.fromFen(board.fen).get
    check board == same

  test "multiple kings":
    let kings = Board.fromFen("KKKK1kkk/8/8/8/8/8/8/8 w - - 0 1").get
    check kings.king(Color.White).isNone

    for fen in [
      "7r/8/8/8/8/8/8/K6K w - - 0 1",
      "r7/8/8/8/8/8/8/K6K w - - 0 1",
      "r6r/8/8/8/8/8/8/K6K w - - 0 1",
    ]:
      let board = Board.fromFen(fen).get
      check board.isCheck
      let legal = toSeq(board.generateLegalMoves())
      for move in board.generatePseudoLegalMoves():
        check board.isLegal(move) == (move in legal)
      var pushed = board
      for move in legal:
        pushed.push(move)
        var attacked = false
        for king in scanForward(pushed.kings and
            pushed.occupiedCo[opponent(pushed.turn)]):
          if pushed.isAttackedBy(pushed.turn, king):
            attacked = true
        check not attacked
        discard pushed.pop()

    # Pins to multiple kings.
    let pinned = Board.fromFen("8/6b1/8/8/K2R3r/8/8/K7 w - - 0 1").get
    check pinned.pinMask(Color.White, Square.D4) == bbD4
    check toSeq(pinned.generateLegalMoves(bbD4)).len == 0

    var removed = pinned
    discard removed.removePieceAt(Square.G7)
    check removed.pinMask(Color.White, Square.D4) == bbRank4
    check toSeq(removed.generateLegalMoves(bbD4)).len == 6

    # Checks to both kings cannot be answered at once.
    let checkmate = Board.fromFen("r6r/8/8/8/8/8/8/K6K w - - 0 1").get
    check checkmate.isCheckmate

  test "quiet and capture partition":
    let positions = [
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
      "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1",
      "rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3",
      "4k3/P7/8/8/8/8/8/4K3 w - - 0 1",
      "n3k3/P7/8/8/8/8/8/4K3 w - - 0 1",
      "4k3/8/8/8/8/8/4r3/4K3 w - - 0 1",
      "rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3",
      "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    ]

    for fen in positions:
      let board = Board.fromFen(fen).get
      let legal = toSeq(board.generateLegalMoves())
      let captures = toSeq(board.generateLegalCaptures())
      let quiets = toSeq(board.generateLegalQuietMoves())

      check captures.len + quiets.len == legal.len
      for move in captures:
        check board.isCapture(move)
        check move notin quiets
      for move in quiets:
        check not board.isCapture(move)
        check move notin captures
      for move in legal:
        check (move in captures) xor (move in quiets)

      let pseudo = toSeq(board.generatePseudoLegalMoves())
      let pseudoCaptures = toSeq(board.generatePseudoLegalCaptures())
      let pseudoQuiets = toSeq(board.generatePseudoLegalQuietMoves())

      check pseudoCaptures.len + pseudoQuiets.len == pseudo.len
      for move in pseudoCaptures:
        check board.isCapture(move)
        check move notin pseudoQuiets
      for move in pseudoQuiets:
        check not board.isCapture(move)
        check move notin pseudoCaptures
      for move in pseudo:
        check (move in pseudoCaptures) xor (move in pseudoQuiets)

    # Castling is a quiet move.
    let castle = Board.fromFen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").get
    let castleQuiets = toSeq(castle.generateLegalQuietMoves())
    check Move.fromUci("e1g1").get in castleQuiets
    check Move.fromUci("e1c1").get in castleQuiets

    # En passant is a capture, not a quiet move.
    let ep = Board.fromFen(
      "rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3").get
    check Move.fromUci("e5d6").get in toSeq(ep.generateLegalCaptures())
    check Move.fromUci("e5d6").get notin toSeq(ep.generateLegalQuietMoves())

suite "Perft":
  const positions = @[
    ("startpos", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
     @[1'u64, 20, 400, 8902, 197281]),
    ("kiwipete", "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
     @[1'u64, 48, 2039, 97862]),
    ("pos3", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - -",
     @[1'u64, 14, 191, 2812, 43238]),
    ("pos4", "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
     @[1'u64, 6, 264, 9467]),
    ("pos4 mirrored", "r2q1rk1/pP1p2pp/Q4n2/bbp1p3/Np6/1B3NBn/pPPP1PPP/R3K2R b KQ - 0 1",
     @[1'u64, 6, 264, 9467]),
    ("pos5", "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
     @[1'u64, 44, 1486, 62379]),
    ("pos6", "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - -",
     @[1'u64, 46, 2079, 89890]),
  ]

  for (name, fen, expected) in positions:
    test name:
      var board = Board.fromFen(fen).get
      let before = board.fen
      for depth in 0..high(expected):
        check perft(board, depth) == expected[depth]
      check board.fen == before
