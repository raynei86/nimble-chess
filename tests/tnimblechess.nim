import std/tables
import nimblechess
import ./minitest

# These variables have the names of our modules. They have to be at the top
# level, because this is what an exported module would prevent.
var board = initBoard()
let
  move = Move.fromUci("e2e4").get
  piece = Piece(color: White, pieceType: Pawn)
  bitboard = bbSquares[Square.E2]
  baseboard = initBaseBoard()
  fen = board.fen
  epd = board.epd
  packed = valueOf(board.pack)
  status = board.status
  outcome = board.outcome
  zobrist = board.zobrist
  notation = board.san(move)
  options = 1
  result = board.result

proc playTwoMoves(fen: string): Result[Board, string] =
  var board = ? Board.fromFen(fen)
  discard ? board.pushSan("e4")
  discard ? board.pushUci("e7e5")
  return ok(board)

func findPiece(board: Board, piece: Piece): Option[Square] =
  for (square, other) in board.pieceMap:
    if other == piece:
      return some(square)
  none[Square]()

suite "Entry point":
  test "variables with the names of modules":
    check board == initBoard()
    check move.uci == "e2e4"
    check piece.symbol == 'P'
    check bitboard.len == 1
    check baseboard == board.base
    check fen == startingFen
    check epd & " 0 1" == fen
    check valueOf(Board.fromPacked(packed)) == board
    check status == {}
    check outcome.isNone
    check zobrist == board.computeZobrist
    check notation == "e4"
    check options == 1
    check result == "*"

  test "playing":
    board.push(move)
    check board.moveCount == 1
    check board.peek == move
    var replies = 0
    for reply in board.legalMoves(bbSquares[Square.E7]):
      inc replies
    check replies == 2
    check board.pop == move
    check board == initBoard()

    board.turn = Black
    board.castlingRights = {WhiteKingside}
    check board.castlingRights != allCastlingRights
    check board.fen(EnPassantMode.Always) ==
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b K - 0 1"

    board = valueOf(Board.fromFen("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"))
    check board.outcome.get.termination == Termination.Stalemate
    check Status.EmptyBoard in Board().status

  test "options and results":
    check valueOf(playTwoMoves(startingFen)).moveCount == 2
    case playTwoMoves("x")
    of Ok(board): check board.fen == "an error"
    of Err(message): check message.len > 0
    check initBoard().findPiece(piece) == some(Square.H2)
    check Board().findPiece(piece) == none[Square]()

  test "bitboards":
    let corner = bbFileA and bbRank1
    check corner == bbA1
    check Square.A1 in corner
    check (corner or bbH8).len == 2
    check (not corner).len == 63
    check (corner shl 1) == bbB1
    var squares = bbEmpty
    for square in bbFiles[FileC] and bbBackranks:
      squares.incl(square)
    check squares == Bitboard.fromSquares([Square.C1, Square.C8])
    check distance(Square.A1, square(FileH, Rank8)) == 7
    check between(Square.A1, Square.A3) == bbA2
    check bbKnightAttacks[Square.A1].len == 2

  test "transforming a board":
    let start = initBoard()
    check start.transform(flipVertical) != start
    check start.transform(flipHorizontal) != start
    check start.transform(flipDiagonal) != start
    check start.transform(flipAntiDiagonal) != start
    check start.transform(rotate90) != start
    check start.transform(rotate180) != start
    check start.transform(rotate270) != start
    check start.transform(shiftUp).pieceCount == 24
    check start.transform(shift2Down).pieceCount == 16
    check start.transform(shiftLeft).pieceCount == 28

  test "keys of tables":
    var moves = initTable[Move, int]()
    moves[move] = 1
    check moves.getOrDefault(move, 0) == 1
    var pieces = initTable[Piece, int]()
    pieces[piece] = 2
    check pieces.getOrDefault(piece, 0) == 2
    var squares = initTable[Square, int]()
    squares[Square.E4] = 3
    check squares.getOrDefault(Square.E4, 0) == 3

  test "text":
    check $move == "e2e4"
    check $piece == "P"
    check $Board() == $BaseBoard()

  test "notation":
    let start = initBoard()
    check start.lan(move) == "e2-e4"
    check valueOf(start.parseSan("e4")) == move
    check valueOf(start.parseUci("e2e4")) == move
    check valueOf(start.variationSan([move])) == "1. e4"
    check valueOf(BaseBoard.fromBoardFen(startingBoardFen)) == baseboard

    let operations = {"bm": epdValue(move), "id": epdValue("x"),
                      "n": epdValue(1), "x": epdValue(0.5), "y": epdValue()}
    let parsed = valueOf(Board.fromEpd(start.epd(operations)))
    check parsed.operations.value("id") == some(epdValue("x"))
    var kinds = ""
    for (opcode, value) in parsed.operations:
      case value
      of EpdMoves(moves): kinds.add("moves ")
      of EpdText(text): kinds.add("text ")
      of EpdInteger(number): kinds.add("integer ")
      of EpdDecimal(number): kinds.add("decimal ")
      of EpdEmpty: kinds.add("empty")
    check kinds == "moves text integer decimal empty"
