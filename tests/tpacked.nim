import std/strutils
import nimblechess/[board, fen, notation, packed]
import ./[minitest, positions]

const
  # Positions with their packed bytes in hexadecimal.
  examples = [
    (startingFen, "ffff00000000ffff2d844ad200000000111111113e955be3"),
    ("8/8/8/8/8/8/8/8 w - - 0 1", ""),
    ("8/8/8/8/8/8/8/8 b - - 0 1", "00000000000000000001"),
    ("8/8/8/8/8/8/8/8 b - - 100 432", "000000000000000064df06"),
    ("4k3/8/8/8/3pP3/8/6N1/7K b - e3 0 1", "10000000180040802ac10f"),
    ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
     "917d731812a4ff91ad0d004400201801203531111119e5eb"),
    ("4k3/8/8/8/8/8/8/4K2R w K - 7 1", "1000000000000090da0b07"),
    ("4k3/8/8/8/8/8/8/4K3 w - - 0 2", "1000000000000010ba0002"),
    ("4k3/8/8/8/8/8/8/4K3 b - - 1 1", "1000000000000010fa01"),
    ("8/8/8/8/8/8/8/4K3 b - - 1 1", "00000000000000100a0101"),
  ]

func hex(data: string): string =
  result = ""
  for c in data:
    result.add(toHex(BiggestInt(ord(c)), 2).toLowerAscii)

func fromHex(hex: string): string =
  const digits = "0123456789abcdef"
  result = ""
  for i in 0 ..< hex.len div 2:
    let value = 16 * digits.find(hex[2 * i]) + digits.find(hex[2 * i + 1])
    result.add(char(value and 0xFF))

func errorOf(packed: Result[string, string]): string =
  case packed
  of Ok(data): "no error for " & data.hex
  of Err(message): message

func errorOf(hex: string): string =
  case Board.fromPacked(hex.fromHex)
  of Ok(board): "no error for " & board.fen
  of Err(message): message

proc unpacked(hex: string): Board =
  valueOf(Board.fromPacked(hex.fromHex))

suite "Writing packed positions":
  test "examples":
    for (fen, bytes) in examples:
      check valueOf(position(fen).pack).hex == bytes

  test "en passant square":
    let board = position(
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1")
    check valueOf(Board.fromPacked(valueOf(board.pack))).epSquare.isNone
    check valueOf(Board.fromPacked(valueOf(
      board.pack(EnPassantMode.PseudoLegal)))).epSquare.isNone
    check valueOf(Board.fromPacked(valueOf(
      board.pack(EnPassantMode.Always)))).epSquare == some(Square.E3)

  test "ignoring the move counters":
    check valueOf(position("4k3/8/8/8/3pP3/8/6N1/7K b - e3 5 42")
      .pack(ignoreCounters = true)).hex == "10000000180040802ac10f"
    check valueOf(position("8/8/8/8/8/8/8/8 b - - 100 432")
      .pack(ignoreCounters = true)).hex == "00000000000000000001"

  test "impossible castling rights":
    var board = position("4k3/8/8/8/8/8/8/3K3R w - - 0 1")
    board.castlingRights = {WhiteKingside, BlackQueenside}
    check valueOf(board.pack) ==
      valueOf(position("4k3/8/8/8/8/8/8/3K3R w - - 0 1").pack)

  test "errors":
    var board = initBoard()
    # There is no pawn on e4, on d5, or on the first and last ranks.
    for square in [Square.E3, Square.D6, Square.E1, Square.D8, Square.A4]:
      board.epSquare = some(square)
      check errorOf(board.pack(EnPassantMode.Always)) ==
        "no pawn for en passant square " & square.name
      check board.pack.isOk
    # The pawn has the wrong color.
    board = position("4k3/8/8/3P4/4p3/8/8/4K3 w - - 0 1")
    for square in [Square.E3, Square.D6]:
      board.epSquare = some(square)
      check board.pack(EnPassantMode.Always).isErr

    board = initBoard()
    board.halfmoveClock = 0x1_0000_0000
    check errorOf(board.pack) == "half-move clock too large: 4294967296"
    check board.pack(ignoreCounters = true).isOk
    board.halfmoveClock = 0
    board.fullmoveNumber = 0x1_0000_0000
    check errorOf(board.pack) == "fullmove number too large: 4294967296"
    check board.pack(ignoreCounters = true).isOk

suite "Reading packed positions":
  test "examples":
    for (fen, bytes) in examples:
      let board = unpacked(bytes)
      check board.fen == fen
      check board == position(fen)
      check board.zobrist == board.computeZobrist

  test "every position of a game":
    const moves = "e4 c5 e5 d5 exd6 Nf6 dxe7 Nc6 exd8=Q+ Kxd8 Nf3 Bg4 Be2 a5 " &
      "O-O a4 b4"
    var board = initBoard()
    for san in moves.splitWhitespace:
      discard valueOf(board.pushSan(san))
      check valueOf(Board.fromPacked(valueOf(board.pack))) == board
      let copy = valueOf(Board.fromPacked(valueOf(
        board.pack(EnPassantMode.Always))))
      check copy == board
      check copy.epSquare == board.epSquare
      check copy.moveCount == 0

  test "large move counters":
    for (halfmoveClock, fullmoveNumber) in [
      (127, 64), (128, 65), (16383, 8192), (16384, 8193), (300, 1),
      (0xFFFF_FFFF, 0xFFFF_FFFF),
    ]:
      var board = initBoard()
      board.halfmoveClock = halfmoveClock
      board.fullmoveNumber = fullmoveNumber
      let copy = valueOf(Board.fromPacked(valueOf(board.pack)))
      check copy.halfmoveClock == halfmoveClock
      check copy.fullmoveNumber == fullmoveNumber

    # A number ends after five bytes, even if it says that there are more.
    check unpacked("0000000000000000808080808001").turn == Black

  test "variants with the standard rules":
    # Lichess uses 2 for Chess960 and 3 for games from a position.
    for variant in ["", "00", "02", "03"]:
      check unpacked("8901080000810091ad0d10e1f70007" & variant).fen ==
        "r2r3k/p7/3p4/8/8/P6P/8/R3K2R b KQ - 0 4"

  test "zeros at the end":
    check unpacked(examples[0][1] & "000000").fen == startingFen
    check unpacked(repeat("00", 100)) == Board()

  test "errors":
    check errorOf(examples[0][1] & "000001") ==
      "unsupported variant in packed position: 1"
    check errorOf(examples[0][1] & "00000001") ==
      "unexpected data after packed position"
    check errorOf("0000000000000000ffffffff7f") ==
      "half-move clock too large in packed position: 34359738367"
    check errorOf("000000000000000000ffffffff7f") ==
      "fullmove number too large in packed position: 17179869184"

    # Castling needs a rook of the right color in its corner.
    check unpacked("00000000000000800d").castlingRights == {WhiteKingside}
    check unpacked("01000000000000000e").castlingRights == {BlackQueenside}
    for (bytes, square) in [("00000000000000200d", "f1"),
        ("00000000000000800e", "h1"), ("01000000000000000d", "a8")]:
      check errorOf(bytes) == "invalid castling rook in packed position: " &
        square

    # Only a pawn on the fourth or fifth rank can just have moved two squares.
    check unpacked("00000000100000000c").epSquare == some(Square.E3)
    check unpacked("00000010000000000c").epSquare == some(Square.E6)
    for (bytes, square) in [("00000000000010000c", "e2"),
        ("00000000001000000c", "e3"), ("10000000000000000c", "e8")]:
      check errorOf(bytes) == "invalid en passant pawn in packed position: " &
        square
    check errorOf("0000000018000000cc") ==
      "invalid en passant pawn in packed position: e4"
