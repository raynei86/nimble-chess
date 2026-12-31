import std/[options, sequtils]
import nimblechess/[board, zobrist]
import ./minitest

const
  whiteKing = Piece(pieceType: King, color: White)
  whiteRook = Piece(pieceType: Rook, color: White)
  whitePawn = Piece(pieceType: Pawn, color: White)
  blackPawn = Piece(pieceType: Pawn, color: Black)

proc boardWith(fen: string): Board =
  ## Creates a board with white to move and all castling rights.
  result = Board()
  result.base = valueOf(BaseBoard.fromBoardFen(fen))
  result.castlingRights = allCastlingRights

suite "Board":
  test "starting position":
    let board = initBoard()
    check board.base == initBaseBoard()
    check board.turn == White
    check board.castlingRights == allCastlingRights
    check board.epSquare.isNone
    check board.halfmoveClock == 0
    check board.fullmoveNumber == 1
    check board.ply == 0

  test "empty board":
    let board = Board()
    check board.base == BaseBoard()
    check board.turn == White
    check board.castlingRights == {}
    check board.epSquare.isNone
    check board.halfmoveClock == 0
    check board.fullmoveNumber == 1
    check board.ply == 0

  test "game state":
    var board = initBoard()
    board.turn = Black
    board.castlingRights = {WhiteKingside, BlackQueenside}
    board.epSquare = some(Square.E3)
    board.halfmoveClock = 3
    board.fullmoveNumber = 12
    check board.turn == Black
    check board.castlingRights == {WhiteKingside, BlackQueenside}
    check board.epSquare == some(Square.E3)
    check board.halfmoveClock == 3
    check board.fullmoveNumber == 12
    check board.ply == 23
    check board.base == initBaseBoard()

    board.turn = White
    check board.ply == 22

  test "creating a position":
    var board = boardWith("r3k3/8/8/8/3Pp3/8/8/4K2R")
    board.turn = Black
    board.castlingRights = {WhiteKingside, BlackQueenside}
    board.epSquare = some(Square.D3)
    board.halfmoveClock = 12
    board.fullmoveNumber = 34

    let copy = initBoard(board.base, Black, {WhiteKingside, BlackQueenside},
                         some(Square.D3), halfmoveClock = 12,
                         fullmoveNumber = 34)
    check copy == board
    check copy.castlingRights == board.castlingRights
    check copy.epSquare == board.epSquare
    check copy.zobrist == board.zobrist

    check initBoard(BaseBoard()) == Board()
    check initBoard(initBaseBoard()).castlingRights == {}

  test "changing the pieces":
    var board = initBoard()
    check board.removePieceAt(Square.E2) == some(whitePawn)
    check board.removePieceAt(Square.E2).isNone
    board.setPieceAt(Square.E4, whitePawn)
    check board.boardFen == "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR"
    board.setPieceAt(Square.E8, whiteKing)
    check board.boardFen == "rnbqKbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR"
    check board.castlingRights == allCastlingRights

    board.setPieceMap([(Square.A1, whiteRook), (Square.H7, blackPawn)])
    check board.boardFen == "8/7p/8/8/8/8/8/R7"

    board.base = initBaseBoard()
    check board.base == initBaseBoard()

  test "boards are copied":
    var board = initBoard()
    let copy = board
    board.removePieceAt(Square.E2)
    board.turn = Black
    check copy.base == initBaseBoard()
    check copy.turn == White

  test "reading the pieces":
    # The board has pins, attacks through other pieces and a missing king.
    for fen in ["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R",
                "4r3/8/b7/1P2N3/8/3n4/4K2q/8"]:
      let board = boardWith(fen)
      let base = board.base
      check board.byType == base.byType
      check board.byColor == base.byColor
      check board.occupied == base.occupied
      check board.pawns == base.pawns
      check board.knights == base.knights
      check board.bishops == base.bishops
      check board.rooks == base.rooks
      check board.queens == base.queens
      check board.kings == base.kings
      check board.pieceCount == base.pieceCount
      check toSeq(board.pieceMap) == toSeq(base.pieceMap)
      check toSeq(board.pieceMap(bbRank5)) == toSeq(base.pieceMap(bbRank5))
      check board.boardFen == fen
      check $board == $base
      check board.unicode == base.unicode
      check board.unicode(invertColor = true) ==
        base.unicode(invertColor = true)
      check board.unicode(borders = true, emptySquare = ".",
        orientation = Black) == base.unicode(borders = true, emptySquare = ".",
        orientation = Black)

      for square in Square:
        check board.pieceTypeAt(square) == base.pieceTypeAt(square)
        check board.colorAt(square) == base.colorAt(square)
        check board.pieceAt(square) == base.pieceAt(square)
        check board.attacks(square) == base.attacks(square)

      for color in Color:
        check board.king(color) == base.king(color)
        for pieceType in PieceType:
          check board.pieces(pieceType, color) == base.pieces(pieceType, color)
        for square in Square:
          check board.attackers(color, square) == base.attackers(color, square)
          check board.attackers(color, square, bbEmpty) ==
            base.attackers(color, square, bbEmpty)
          check board.isAttackedBy(color, square) ==
            base.isAttackedBy(color, square)
          check board.isAttackedBy(color, square, bbEmpty) ==
            base.isAttackedBy(color, square, bbEmpty)
          check board.pin(color, square) == base.pin(color, square)
          check board.isPinned(color, square) == base.isPinned(color, square)

suite "Castling rights":
  test "possible rights":
    let none: set[CastlingRight] = {}
    for (fen, rights) in [
      ("r3k2r/8/8/8/8/8/8/R3K2R", allCastlingRights),
      ("4k3/8/8/8/8/8/8/4K3", none),
      # A missing rook, or one of the wrong color.
      ("r3k3/8/8/8/8/8/8/4K2R", {WhiteKingside, BlackQueenside}),
      ("R3k2r/8/8/8/8/8/8/R3K2r", {WhiteQueenside, BlackKingside}),
      ("r3k1r1/8/8/8/8/8/8/1R2K2R", {WhiteKingside, BlackQueenside}),
      # A king that has moved, is missing or is not alone.
      ("r3k2r/8/8/8/8/8/8/R2K3R", {BlackKingside, BlackQueenside}),
      ("r4k1r/8/8/8/8/8/8/R3K2R", {WhiteKingside, WhiteQueenside}),
      ("r6r/8/8/8/8/8/8/R3K2R", {WhiteKingside, WhiteQueenside}),
      ("r3k2r/8/8/8/8/8/K7/R3K2R", {BlackKingside, BlackQueenside}),
      ("r3K2r/8/8/8/8/8/8/R3k2R", none),
    ]:
      let board = boardWith(fen)
      check board.castlingRights == allCastlingRights
      check board.cleanCastlingRights == rights
      check board.hasKingsideCastlingRights(White) == (WhiteKingside in rights)
      check board.hasQueensideCastlingRights(White) ==
        (WhiteQueenside in rights)
      check board.hasKingsideCastlingRights(Black) == (BlackKingside in rights)
      check board.hasQueensideCastlingRights(Black) ==
        (BlackQueenside in rights)
      check board.hasCastlingRights(White) ==
        (WhiteKingside in rights or WhiteQueenside in rights)
      check board.hasCastlingRights(Black) ==
        (BlackKingside in rights or BlackQueenside in rights)

  test "only rights that were set":
    var board = initBoard()
    for right in CastlingRight:
      board.castlingRights = {right}
      check board.cleanCastlingRights == {right}
    board.castlingRights = {}
    check board.cleanCastlingRights == {}

suite "Zobrist hash":
  # Stored hashes become useless if this value changes.
  test "fixed values":
    check initBoard().zobrist == 0x99F0_FC22_721D_367D'u64
    check Board().zobrist == 0'u64

  test "every change updates the hash":
    var board = initBoard()
    var hashes = @[board.zobrist]

    template checkChanged() =
      check board.zobrist == board.computeZobrist
      check board.zobrist notin hashes
      hashes.add(board.zobrist)

    board.turn = Black
    checkChanged()
    board.castlingRights = {WhiteKingside, BlackQueenside}
    checkChanged()
    board.removePieceAt(Square.E2)
    checkChanged()
    board.setPieceAt(Square.E4, whitePawn)
    checkChanged()
    board.setPieceAt(Square.D4, blackPawn)
    checkChanged()
    board.epSquare = some(Square.E3)
    checkChanged()
    board.setPieceMap([(Square.A1, whiteRook)])
    checkChanged()
    board.base = BaseBoard()
    checkChanged()

  test "the hash depends on the position only":
    var board = initBoard()
    board.turn = Black
    board.castlingRights = {}
    board.removePieceAt(Square.A1)
    board.halfmoveClock = 7
    board.fullmoveNumber = 9
    check board.zobrist != initBoard().zobrist

    board.setPieceAt(Square.A1, whiteRook)
    board.castlingRights = allCastlingRights
    board.turn = White
    check board.zobrist == initBoard().zobrist

  test "castling rights count as they were set":
    var board = Board()
    for (right, square) in [
      (WhiteKingside, Square.H1),
      (WhiteQueenside, Square.A1),
      (BlackKingside, Square.H8),
      (BlackQueenside, Square.A8),
    ]:
      board.castlingRights = {right}
      check board.cleanCastlingRights == {}
      check board.zobrist == zobristKeys.castling[square]

  test "en passant square":
    proc hashChange(fen: string, turn: Color, epSquare: Square): uint64 =
      var board = boardWith(fen)
      board.turn = turn
      let before = board.zobrist
      board.epSquare = some(epSquare)
      before xor board.zobrist

    # Only a square that a pawn of the color to move attacks counts.
    check hashChange("8/8/8/3pP3/8/8/8/8", White, Square.D6) ==
      zobristKeys.epFile[FileD]
    check hashChange("8/8/8/8/3pP3/8/8/8", Black, Square.E3) ==
      zobristKeys.epFile[FileE]
    check hashChange("8/8/8/3pN3/8/8/8/8", White, Square.D6) == 0'u64
    check hashChange("8/8/8/3p1P2/8/8/8/8", White, Square.D6) == 0'u64
    check hashChange("8/8/8/3pp3/8/8/8/8", White, Square.D6) == 0'u64
    check hashChange("8/8/3n4/3pP3/8/8/8/8", White, Square.D6) == 0'u64

suite "Board transformations":
  test "mirror":
    var board = boardWith(
      "r1bq1r2/pp2n3/4N2k/3pPppP/1b1n2Q1/2N5/PP3PP1/R1B1K2R")
    board.castlingRights = {WhiteKingside, WhiteQueenside}
    board.epSquare = some(Square.G6)
    board.halfmoveClock = 4
    board.fullmoveNumber = 15

    let mirrored = board.mirror
    check mirrored.boardFen ==
      "r1b1k2r/pp3pp1/2n5/1B1N2q1/3PpPPp/4n2K/PP2N3/R1BQ1R2"
    check mirrored.turn == Black
    check mirrored.castlingRights == {BlackKingside, BlackQueenside}
    check mirrored.epSquare == some(Square.G3)
    check mirrored.halfmoveClock == 4
    check mirrored.fullmoveNumber == 15
    check mirrored.zobrist == mirrored.computeZobrist

    check mirrored.mirror.base == board.base
    check mirrored.mirror.turn == White
    check mirrored.mirror.zobrist == board.zobrist

  test "transform":
    var board = boardWith("r3k2r/8/8/8/3pP3/8/8/R3K2R")
    board.turn = Black
    board.castlingRights = {WhiteKingside, BlackQueenside}
    board.epSquare = some(Square.E3)

    let vertical = board.transform(flipVertical)
    check vertical.boardFen == "R3K2R/8/8/3pP3/8/8/8/r3k2r"
    check vertical.turn == Black
    check vertical.castlingRights == {WhiteQueenside, BlackKingside}
    check vertical.epSquare == some(Square.E6)
    check vertical.zobrist == vertical.computeZobrist

    let horizontal = board.transform(flipHorizontal)
    check horizontal.boardFen == "r2k3r/8/8/8/3Pp3/8/8/R2K3R"
    check horizontal.castlingRights == {WhiteQueenside, BlackKingside}
    check horizontal.epSquare == some(Square.D3)

    # Squares that leave the board disappear.
    let shifted = board.transform(shiftDown)
    check shifted.castlingRights == {}
    check shifted.epSquare == some(Square.E2)
    check shifted.transform(shiftDown).transform(shiftDown).epSquare.isNone
