import std/[options, sequtils, unittest]
import nimblechess

suite "BaseBoard":
  test "default position":
    let board = initBaseBoard()
    check board.pieceAt(Square.B1) == Piece.fromSymbol("N")
    check board.pieceAt(Square.E8) == Piece.fromSymbol("k")
    check board.boardFen() == startingBoardFen
    check board.pieceCount() == 32
    check board.king(Color.White) == some(Square.E1)
    check board.king(Color.Black) == some(Square.E8)
    check board.colorAt(Square.A2) == some(Color.White)
    check board.colorAt(Square.A7) == some(Color.Black)
    check board.colorAt(Square.E4).isNone
    check board.pieces(PieceType.King, Color.White).len == 1
    check Square.E1 in board.pieces(PieceType.King, Color.White)
    check board.piecesMask(PieceType.Pawn, Color.Black) == bbRank7
    check board.attacks(Square.B1).mask ==
      (bbSquares[Square.A3] or bbSquares[Square.C3] or bbSquares[Square.D2])

  test "empty board":
    let board = BaseBoard()
    check board.pieceCount() == 0
    check board.boardFen() == "8/8/8/8/8/8/8/8"
    check board.pieceAt(Square.E4).isNone
    check board.king(Color.White).isNone

    var other = initBaseBoard()
    other.clearBoard()
    check other == board

  test "value semantics":
    var board = initBaseBoard()
    let copy = board
    board.setPieceAt(Square.E4, Piece.fromSymbol("P").get)
    check copy.pieceAt(Square.E4).isNone
    check board.pieceAt(Square.E4) == Piece.fromSymbol("P")

  test "remove and set piece":
    var board = initBaseBoard()
    let removed = board.removePieceAt(Square.D1)
    check removed == Piece.fromSymbol("Q")
    check board.pieceAt(Square.D1).isNone
    check board.pieceCount() == 31

    check board.removePieceAt(Square.D1).isNone

    board.setPieceAt(Square.D4, Piece.fromSymbol("q").get)
    check board.pieceAt(Square.D4) == Piece.fromSymbol("q")
    check board.occupiedCo[Color.Black] == (bbRank7 or bbRank8 or bbSquares[Square.D4])

  test "board fen roundtrip":
    for fen in [
      startingBoardFen,
      "8/8/8/8/8/8/8/8",
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR",
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R",
      "7k/1p1qn1b1/pB1p1n2/3Pp3/4Pp1p/2QN1B2/PP4PP/6K1",
    ]:
      let board = BaseBoard.fromBoardFen(fen)
      check board.isOk
      check board.get.boardFen() == fen

  test "board fen with promoted pieces":
    let fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR~"
    let board = BaseBoard.fromBoardFen(fen)
    check board.isOk
    check board.get.boardFen() == "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR"
    check board.get.boardFen(promoted = true) == fen
    check board.get.promoted == bbSquares[Square.H1]

  test "invalid board fens":
    for fen in [
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
      "8/8/8/8/8/8/8/8/8",
      "rnbqkbnr/pppppppp/88/8/8/8/PPPPPPPP/RNBQKBNR",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNx",
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBN",
      "~rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR",
    ]:
      check BaseBoard.fromBoardFen(fen).isErr

    var board = initBaseBoard()
    check board.setBoardFen("8/8/8/8/8/8/8/8").isOk
    check board.boardFen() == "8/8/8/8/8/8/8/8"

  test "piece map":
    let board = initBaseBoard()
    var other = BaseBoard()
    other.setPieceMap(toSeq(board.pieceMap))
    check other == board
    other.setPieceMap([])
    check other != board
    check other.pieceCount() == 0

  test "attackers":
    let board = BaseBoard.fromBoardFen("8/8/8/4k3/8/8/8/4R3").get

    check board.isAttackedBy(Color.White, Square.E5)
    check not board.isAttackedBy(Color.White, Square.E8)
    check not board.isAttackedBy(Color.Black, Square.E5)
    check board.attackers(Color.White, Square.E5).len == 1
    check Square.E1 in board.attackers(Color.White, Square.E5)

    # X-ray attacks through the king.
    let xray = board.occupied xor bbSquares[Square.E5]
    check board.isAttackedBy(Color.White, Square.E8, xray)
    check Square.E1 in board.attackers(Color.White, Square.E8, xray)

  test "pins":
    let board = BaseBoard.fromBoardFen(
      "rnb1k2r/ppp2ppp/5n2/3q4/1b1P4/2N5/PP3PPP/R1BQKBNR").get
    check board.isPinned(Color.White, Square.C3)
    check board.pin(Color.White, Square.C3).mask == 0x0000_0001_0204_0810'u64
    check not board.isPinned(Color.Black, Square.F6)

  test "chess960 positions":
    var board = BaseBoard()

    board.setChess960Pos(0)
    check board.boardFen() == "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR"
    check board.chess960Pos() == some(0)

    board.setChess960Pos(631)
    check board.boardFen() == "rnbkqrnb/pppppppp/8/8/8/8/PPPPPPPP/RNBKQRNB"
    check board.chess960Pos() == some(631)

    board.setChess960Pos(518)
    check board.boardFen() == startingBoardFen
    check board.chess960Pos() == some(518)

    board.setChess960Pos(959)
    check board.boardFen() == "rkrnnqbb/pppppppp/8/8/8/8/PPPPPPPP/RKRNNQBB"
    check board.chess960Pos() == some(959)

    check BaseBoard.fromChess960Pos(960).isErr
    check BaseBoard.fromChess960Pos(-1).isErr

  test "chess960 roundtrip":
    for scharnagl in 0..959:
      let board = BaseBoard.fromChess960Pos(scharnagl).get
      check board.chess960Pos() == some(scharnagl)

  test "chess960 pos of other boards":
    let board = initBaseBoard()
    check board.chess960Pos() == some(518)
    var other = board
    check other.removePieceAt(Square.A2) == Piece.fromSymbol("P")
    check other.chess960Pos().isNone

  test "string conversion":
    let board = BaseBoard.fromBoardFen(
      "7k/1p1qn1b1/pB1p1n2/3Pp3/4Pp1p/2QN1B2/PP4PP/6K1").get

    check $board == """. . . . . . . k
. p . q n . b .
p B . p . n . .
. . . P p . . .
. . . . P p . p
. . Q N . B . .
P P . . . . P P
. . . . . . K ."""

    check board.unicode(emptySquare = "·") == """· · · · · · · ♚
· ♟ · ♛ ♞ · ♝ ·
♟ ♗ · ♟ · ♞ · ·
· · · ♙ ♟ · · ·
· · · · ♙ ♟ · ♟
· · ♕ ♘ · ♗ · ·
♙ ♙ · · · · ♙ ♙
· · · · · · ♔ ·"""

    check board.unicode(invertColor = true, borders = true,
        emptySquare = "·") == """  -----------------
8 |·|·|·|·|·|·|·|♔|
  -----------------
7 |·|♙|·|♕|♘|·|♗|·|
  -----------------
6 |♙|♝|·|♙|·|♘|·|·|
  -----------------
5 |·|·|·|♟|♙|·|·|·|
  -----------------
4 |·|·|·|·|♟|♙|·|♙|
  -----------------
3 |·|·|♛|♞|·|♝|·|·|
  -----------------
2 |♟|♟|·|·|·|·|♟|♟|
  -----------------
1 |·|·|·|·|·|·|♚|·|
  -----------------
   a b c d e f g h"""

  test "transforms":
    let board = BaseBoard.fromBoardFen(
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR").get
    let flipped = board.transform(flipVertical)
    check flipped.boardFen() == "RNBQKBNR/PPPPPPPP/8/8/8/8/pppppppp/rnbqkbnr"

    var applied = board
    applied.applyTransform(flipVertical)
    check applied == flipped

  test "mirror":
    let board = initBaseBoard()
    check board.mirror() == board

    var applied = board
    applied.applyMirror()
    check applied == board

    let mirrored = BaseBoard.fromBoardFen(
      "r1bq1r2/pp2n3/4N2k/3pPppP/1b1n2Q1/2N5/PP3PP1/R1B1K2R").get.mirror()
    check mirrored.boardFen() == "r1b1k2r/pp3pp1/2n5/1B1N2q1/3PpPPp/4n2K/PP2N3/R1BQ1R2"
