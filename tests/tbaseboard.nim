import std/sequtils
import nimblechess/baseboard
import ./minitest

const
  whitePawn = Piece(pieceType: Pawn, color: White)
  whiteBishop = Piece(pieceType: Bishop, color: White)
  whiteKnight = Piece(pieceType: Knight, color: White)
  whiteRook = Piece(pieceType: Rook, color: White)
  whiteQueen = Piece(pieceType: Queen, color: White)
  whiteKing = Piece(pieceType: King, color: White)
  blackPawn = Piece(pieceType: Pawn, color: Black)
  blackBishop = Piece(pieceType: Bishop, color: Black)
  blackKnight = Piece(pieceType: Knight, color: Black)
  blackRook = Piece(pieceType: Rook, color: Black)
  blackQueen = Piece(pieceType: Queen, color: Black)
  blackKing = Piece(pieceType: King, color: Black)

func boardWith(pieces: openArray[(Square, Piece)]): BaseBoard =
  result = BaseBoard()
  result.setPieceMap(pieces)

suite "BaseBoard":
  test "starting position":
    let board = initBaseBoard()
    check board.pieceCount == 32
    check board.pieceAt(Square.B1) == some(whiteKnight)
    check board.pieceAt(Square.E8) == some(blackKing)
    check board.pieceAt(Square.E4).isNone
    check board.pieceTypeAt(Square.D8) == some(Queen)
    check board.pieceTypeAt(Square.D5).isNone
    check board.colorAt(Square.A2) == some(White)
    check board.colorAt(Square.A7) == some(Black)
    check board.colorAt(Square.E4).isNone
    check board.pieces(King, White) == bbE1
    check board.pieces(Pawn, Black) == bbRank7
    check board.rooks == bbCorners
    check $board == """r n b q k b n r
p p p p p p p p
. . . . . . . .
. . . . . . . .
. . . . . . . .
. . . . . . . .
P P P P P P P P
R N B Q K B N R"""

  test "empty board":
    let board = BaseBoard()
    check board.pieceCount == 0
    check board.pieceAt(Square.E4).isNone
    check board.king(White).isNone
    check board.attacks(Square.E4) == bbEmpty

  test "copies are independent":
    var board = initBaseBoard()
    let copy = board
    board.setPieceAt(Square.E4, whitePawn)
    check copy.pieceAt(Square.E4).isNone
    check board.pieceAt(Square.E4) == some(whitePawn)
    check board != copy

  test "remove and set pieces":
    var board = initBaseBoard()
    check board.removePieceAt(Square.D1) == some(whiteQueen)
    check board.removePieceAt(Square.D1).isNone
    check board.pieceAt(Square.D1).isNone
    check board.pieceCount == 31

    board.setPieceAt(Square.D4, blackQueen)
    check board.pieceAt(Square.D4) == some(blackQueen)
    check board.byColor[Black] == (bbRank7 or bbRank8 or bbD4)

    # Replaces a piece of another type and color.
    board.setPieceAt(Square.D4, whiteRook)
    check board.pieceAt(Square.D4) == some(whiteRook)
    check board.queens == bbD8
    check board.byColor[Black] == (bbRank7 or bbRank8)
    check board.pieceCount == 32

  test "king":
    var board = initBaseBoard()
    check board.king(White) == some(Square.E1)
    check board.king(Black) == some(Square.E8)
    board.setPieceAt(Square.E5, whiteKing)
    check board.king(White).isNone

  test "piece map":
    let board = boardWith([(Square.A1, whiteRook), (Square.H8, blackKing),
      (Square.C3, blackPawn)])
    check toSeq(board.pieceMap) == @[(Square.H8, blackKing),
      (Square.C3, blackPawn), (Square.A1, whiteRook)]
    check toSeq(board.pieceMap(board.byColor[White])) ==
      @[(Square.A1, whiteRook)]

    var other = initBaseBoard()
    other.setPieceMap(toSeq(board.pieceMap))
    check other == board
    other.setPieceMap([])
    check other == BaseBoard()

  test "attacks":
    let board = boardWith([(Square.D4, whiteQueen), (Square.D6, blackPawn),
      (Square.F4, whiteRook), (Square.B2, whiteBishop),
      (Square.G8, blackKnight), (Square.A7, whiteKing), (Square.H2, whitePawn)])
    check board.attacks(Square.D4) == Bitboard.fromSquares([Square.D5,
      Square.D6, Square.E4, Square.F4, Square.D3, Square.D2, Square.D1,
      Square.C4, Square.B4, Square.A4, Square.E5, Square.F6, Square.G7,
      Square.H8, Square.E3, Square.F2, Square.G1, Square.C3, Square.B2,
      Square.C5, Square.B6, Square.A7])
    check board.attacks(Square.F4) == ((bbFileF or bbRank4) and
      not (bbF4 or bbA4 or bbB4 or bbC4))
    check board.attacks(Square.B2) == (bbA1 or bbC1 or bbA3 or bbC3 or bbD4)
    check board.attacks(Square.G8) == (bbE7 or bbF6 or bbH6)
    check board.attacks(Square.A7) == (bbA8 or bbB8 or bbB7 or bbB6 or bbA6)
    check board.attacks(Square.H2) == bbG3
    check board.attacks(Square.D6) == (bbC5 or bbE5)

  test "attackers":
    let board = boardWith([(Square.E5, blackKing), (Square.E1, whiteRook),
      (Square.C3, whiteBishop), (Square.D3, whiteKnight),
      (Square.F4, whitePawn), (Square.D6, whitePawn), (Square.A5, blackQueen)])
    check board.attackers(White, Square.E5) == (bbE1 or bbC3 or bbD3 or bbF4)
    check board.attackers(Black, Square.D5) == (bbE5 or bbA5)
    check board.isAttackedBy(White, Square.E5)
    check not board.isAttackedBy(White, Square.E8)

    # Sliders attack through the king when the king is not a blocker.
    let withoutKing = board.occupied and not bbE5
    check board.isAttackedBy(White, Square.E8, withoutKing)
    check board.attackers(White, Square.E8, withoutKing) == bbE1
    check board.attackers(White, Square.F6) == bbEmpty
    check board.attackers(White, Square.F6, withoutKing) == bbC3

  test "pins":
    let board = boardWith([(Square.E1, whiteKing), (Square.C3, whiteKnight),
      (Square.A5, blackBishop), (Square.E4, whitePawn), (Square.E8, blackRook),
      (Square.G1, whiteRook), (Square.H1, blackQueen), (Square.H4, blackRook),
      (Square.A1, blackRook), (Square.B1, whiteKnight),
      (Square.C1, whiteBishop)])
    check board.pin(White, Square.C3) == ray(Square.E1, Square.A5)
    check board.pin(White, Square.E4) == bbFileE
    check board.pin(White, Square.G1) == bbRank1
    check board.isPinned(White, Square.C3)

    # An empty square counts as if a piece stood there.
    check board.pin(White, Square.D2) == bbAll
    check not board.isPinned(White, Square.E1)
    # Two pieces in a row are not pinned.
    check not board.isPinned(White, Square.B1)
    check not board.isPinned(White, Square.C1)
    # A rook does not pin along a diagonal.
    check not board.isPinned(White, Square.F2)
    # There is no black king.
    check not board.isPinned(Black, Square.E8)

  test "pins with several kings":
    let board = boardWith([(Square.A1, whiteKing), (Square.D4, whiteKing),
      (Square.B2, whiteRook), (Square.D2, whiteRook), (Square.D1, blackRook),
      (Square.H8, blackBishop), (Square.A3, whiteKnight),
      (Square.A8, blackRook)])
    check board.pin(White, Square.D2) == bbFileD
    check board.pin(White, Square.A3) == bbFileA
    check board.pin(White, Square.B2) == bbAll

  test "board fen":
    for fen in [
      startingBoardFen,
      "8/8/8/8/8/8/8/8",
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR",
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R",
      "7k/1p1qn1b1/pB1p1n2/3Pp3/4Pp1p/2QN1B2/PP4PP/6K1",
    ]:
      check valueOf(BaseBoard.fromBoardFen(fen)).boardFen == fen

    check initBaseBoard().boardFen == startingBoardFen
    check valueOf(BaseBoard.fromBoardFen(" 8/8/8/4k3/8/8/8/4R3\n")) ==
      boardWith([(Square.E5, blackKing), (Square.E1, whiteRook)])

  test "invalid board fens":
    for (fen, message) in [
      ("8/8/8/8/8/8/8/8 w - - 0 1",
        "expected position part of fen, got multiple parts: "),
      ("8/8/8/8/8/8/8", "expected 8 rows in position part of fen: "),
      ("8/8/8/8/8/8/8/8/8", "expected 8 rows in position part of fen: "),
      ("", "expected 8 rows in position part of fen: "),
      ("8/8/44/8/8/8/8/8", "two subsequent digits in position part of fen: "),
      ("7x/8/8/8/8/8/8/8", "invalid character in position part of fen: "),
      ("9/8/8/8/8/8/8/8", "invalid character in position part of fen: "),
      ("Q~7/8/8/8/8/8/8/8", "invalid character in position part of fen: "),
      ("7/8/8/8/8/8/8/8",
        "expected 8 columns per row in position part of fen: "),
      ("8/8/8/8/8/8/8/8Q",
        "expected 8 columns per row in position part of fen: "),
      ("8/8/8/pppppppppp/8/8/8/8",
        "expected 8 columns per row in position part of fen: "),
    ]:
      check BaseBoard.fromBoardFen(fen).error("no error") == message & fen

  test "unicode":
    let board = boardWith([(Square.A8, blackRook), (Square.G8, blackKing),
      (Square.B7, blackPawn), (Square.D4, whiteQueen), (Square.H1, whiteKing)])

    check board.unicode(emptySquare = "·") == """♜ · · · · · ♚ ·
· ♟ · · · · · ·
· · · · · · · ·
· · · · · · · ·
· · · ♕ · · · ·
· · · · · · · ·
· · · · · · · ·
· · · · · · · ♔"""

    check board.unicode(invertColor = true, borders = true,
        emptySquare = "·", orientation = Black) == """  -----------------
1 |♚|·|·|·|·|·|·|·|
  -----------------
2 |·|·|·|·|·|·|·|·|
  -----------------
3 |·|·|·|·|·|·|·|·|
  -----------------
4 |·|·|·|·|♛|·|·|·|
  -----------------
5 |·|·|·|·|·|·|·|·|
  -----------------
6 |·|·|·|·|·|·|·|·|
  -----------------
7 |·|·|·|·|·|·|♙|·|
  -----------------
8 |·|♔|·|·|·|·|·|♖|
  -----------------
   h g f e d c b a"""

  test "transform":
    let board = boardWith([(Square.A1, whiteRook), (Square.C7, blackPawn)])
    check board.transform(flipVertical) ==
      boardWith([(Square.A8, whiteRook), (Square.C2, blackPawn)])

  test "mirror":
    check initBaseBoard().mirror == initBaseBoard()

    let board = boardWith([(Square.A1, whiteRook), (Square.C7, blackPawn)])
    check board.mirror ==
      boardWith([(Square.A8, blackRook), (Square.C2, whitePawn)])
