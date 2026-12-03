import std/[options, unittest]
import nimblechess

func checkZobristWalk(board: var Board, depth: int) =
  ## Recursively checks the incremental hash against the stateless
  ## computation after every push and pop.
  if depth == 0:
    return
  for move in board.generateLegalMoves():
    board.push(move)
    doAssert board.zobrist == computeZobrist(board), $move
    checkZobristWalk(board, depth - 1)
    discard board.pop()
    doAssert board.zobrist == computeZobrist(board), $move

suite "Zobrist":
  test "determinism":
    check initBoard().zobrist == 0x99F0FC22721D367D'u64
    check computeZobrist(initBoard()) == initBoard().zobrist
    check initEmptyBoard().zobrist == 0'u64

  test "push and pop":
    var board = initBoard()
    let start = board.zobrist
    for move in board.generateLegalMoves():
      board.push(move)
      check board.zobrist != start
      check board.zobrist == computeZobrist(board)
      discard board.pop()
      check board.zobrist == start

  test "transposition":
    var board = initBoard()
    let start = board.zobrist
    for uci in ["g1f3", "g8f6", "f3g1", "f6g8"]:
      board.push(Move.fromUci(uci).get)
    check board.zobrist == start

  test "en passant contribution":
    # No pseudo-legal capturer: the en passant square does not contribute.
    var board = initBoard()
    board.push(Move.fromUci("e2e4").get)
    check board.epSquare == some(Square.E3)
    var withoutEp = board
    withoutEp.epSquare = none(Square)
    check board.zobrist == computeZobrist(withoutEp)

    # With a capturer, the en passant file contributes.
    let capture = Board.fromFen(
      "rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3").get
    check capture.zobrist == computeZobrist(capture)
    var noEp = capture
    noEp.epSquare = none(Square)
    check capture.zobrist != computeZobrist(noEp)

  test "null move":
    var board = initBoard()
    let start = board.zobrist
    board.push(Move.null)
    check board.zobrist == (start xor zobristTurnKey)
    check board.zobrist == computeZobrist(board)
    discard board.pop()
    check board.zobrist == start

  test "special moves":
    # Castling.
    var board = Board.fromFen("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").get
    board.push(Move.fromUci("e1g1").get)
    check board.zobrist == computeZobrist(board)
    board.push(Move.fromUci("e8c8").get)
    check board.zobrist == computeZobrist(board)
    discard board.pop()
    discard board.pop()
    check board.zobrist == computeZobrist(board)

    # Promotion.
    var promotion = Board.fromFen("4k3/P7/8/8/8/8/8/4K3 w - - 0 1").get
    promotion.push(Move.fromUci("a7a8q").get)
    check promotion.zobrist == computeZobrist(promotion)

    # En passant capture.
    var enPassant = Board.fromFen(
      "rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3").get
    enPassant.push(Move.fromUci("e5d6").get)
    check enPassant.zobrist == computeZobrist(enPassant)

    # Capture.
    var capture = Board.fromFen(
      "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").get
    capture.push(Move.fromUci("a1a8").get)
    check capture.zobrist == computeZobrist(capture)

  test "setup mutators":
    var board = initBoard()

    check board.setFen(
      "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8").isOk
    check board.zobrist == computeZobrist(board)

    check board.setBoardFen("8/8/8/8/8/8/8/8").isOk
    check board.zobrist == computeZobrist(board)

    board.setPieceAt(Square.E4, Piece.fromSymbol("Q").get)
    check board.zobrist == computeZobrist(board)

    discard board.removePieceAt(Square.E4)
    check board.zobrist == computeZobrist(board)

    board.setPieceMap([
      (Square.E1, Piece(pieceType: PieceType.King, color: Color.White)),
      (Square.E8, Piece(pieceType: PieceType.King, color: Color.Black)),
    ])
    check board.zobrist == computeZobrist(board)

    board.setChess960Pos(123)
    check board.zobrist == computeZobrist(board)

    board.reset()
    check board.zobrist == computeZobrist(board)

    board.clear()
    check board.zobrist == computeZobrist(board)

    let fromFen = Board.fromFen(startingFen).get
    check fromFen.zobrist == computeZobrist(fromFen)

    let from960 = Board.fromChess960Pos(42).get
    check from960.zobrist == computeZobrist(from960)

  test "transforms":
    let board = Board.fromFen(
      "r1bq1r2/pp2n3/4N2k/3pPppP/1b1n2Q1/2N5/PP3PP1/R1B1K2R w KQ g6 0 15").get

    let mirrored = board.mirror()
    check mirrored.zobrist == computeZobrist(mirrored)

    let transformed = board.transform(flipVertical)
    check transformed.zobrist == computeZobrist(transformed)

  test "walk":
    const positions = [
      ("startpos", "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 3),
      ("kiwipete", "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 2),
      ("pos3", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - -", 3),
      ("pos4", "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 2),
      ("pos5", "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 2),
    ]

    for (_, fen, depth) in positions:
      var board = Board.fromFen(fen).get
      checkZobristWalk(board, depth)
