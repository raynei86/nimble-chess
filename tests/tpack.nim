import std/[options, strutils, unittest]
import nimblechess

suite "Pack":
  test "vectors":
    const cases = [
      ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
        "ffff00000000ffff2d844ad200000000111111113e955be3", false),
      ("8/8/8/8/8/8/8/8 w - - 0 1", "", false),
      ("8/8/8/8/8/8/8/8 b - - 0 1", "00000000000000000001", false),
      ("8/8/8/8/8/8/8/8 b - - 100 432", "000000000000000064df06", false),
      ("4k3/8/8/8/3pP3/8/6N1/7K b - e3 0 1",
        "10000000180040802ac10f", false),
      ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
        "917d731812a4ff91ad0d004400201801203531111119e5eb", false),
      ("4rrk1/pbbp2p1/1ppnp3/3n1pqp/3N1PQP/1PPNP3/PBBP2P1/4RRK1 w Ff - 0 3",
        "704f1ee8e81e4f70d60a44000002020813191113511571be0004", true),
    ]

    for (fen, hex, c960) in cases:
      let board = Board.fromFen(fen, chess960 = c960).get
      check board.pack.get.toHex.toLowerAscii == hex

      let unpacked = Board.fromPacked(parseHexStr(hex), chess960 = c960)
      check unpacked.isOk
      check unpacked.get == board
      check unpacked.get.fen == board.fen
      check unpacked.get.zobrist == computeZobrist(unpacked.get)

  test "en passant modes":
    var board = initBoard()
    check board.pushSan("e4").isOk

    # The en passant square is only packed if requested.
    let legal = Board.fromPacked(board.pack.get).get
    check legal.epSquare.isNone
    let fen = Board.fromPacked(
      board.pack(enPassant = EnPassantMode.Fen).get).get
    check fen.epSquare == some(Square.E3)
    let xfen = Board.fromPacked(
      board.pack(enPassant = EnPassantMode.Xfen).get).get
    check xfen.epSquare.isNone

  test "lichess binary fen":
    let withVariant = Board.fromPacked(
      parseHexStr("8901080000810091ad0d10e1f7000703"), chess960 = true)
    check withVariant.isOk
    check withVariant.get.fen ==
      "r2r3k/p7/3p4/8/8/P6P/8/R3K2R b KQq - 0 4"

    let withoutVariant = Board.fromPacked(
      parseHexStr("8901080000810091ad0d10e1f7000702"), chess960 = true)
    check withoutVariant.isOk
    check withoutVariant.get.fen ==
      "r2r3k/p7/3p4/8/8/P6P/8/R3K2R b KQq - 0 4"

  test "ignore counters":
    let board = Board.fromFen("4k3/8/8/8/3pP3/8/6N1/7K b - e3 5 42").get
    check board.pack(ignoreCounters = true).get.toHex.toLowerAscii ==
      "10000000180040802ac10f"

    let empty = Board.fromFen("8/8/8/8/8/8/8/8 b - - 100 432").get
    check empty.pack(ignoreCounters = true).get.toHex.toLowerAscii ==
      "00000000000000000001"

    var negative = initBoard()
    negative.halfmoveClock = -1
    check negative.pack(ignoreCounters = true).isOk
    check negative.pack.isErr

  test "round trip":
    var board = initBoard()
    check board.pushSan("e4").isOk
    check board.pushSan("c5").isOk
    check board.pushSan("Nf3").isOk
    board.halfmoveClock = 3
    board.fullmoveNumber = 12

    let packed = board.pack(enPassant = EnPassantMode.Fen)
    check packed.isOk
    let unpacked = Board.fromPacked(packed.get).get
    check unpacked == board
    check unpacked.epSquare.isNone
    check unpacked.halfmoveClock == 3
    check unpacked.fullmoveNumber == 12

    # The chess960 flag is preserved by unpack, not by the data.
    let chess960 = Board.fromFen(
      "rkbqrbnn/pppppppp/8/8/8/8/PPPPPPPP/RKBQRBNN w - - 0 1",
      chess960 = true).get
    var target = initEmptyBoard(chess960 = true)
    check target.unpack(chess960.pack.get).isOk
    check target.chess960
    check target == chess960

  test "clears move stack":
    var board = initBoard()
    check board.pushSan("e4").isOk
    check board.unpack(initBoard().pack.get).isOk
    check board.moveStack.len == 0
    check board == initBoard()

  test "errors":
    check Board.fromPacked(repeat('\0', 70)).isErr
    check Board.fromPacked(
      parseHexStr("0000000000000000000001")).isErr
    check Board.fromPacked(
      parseHexStr("0000000000000000ffffffff7f")).isErr

    # En passant square without a pushed pawn.
    var badEp = initBoard()
    badEp.epSquare = some(Square.E3)
    check badEp.pack(enPassant = EnPassantMode.Fen).isErr

    # Move counters out of range.
    var badCounters = initBoard()
    badCounters.fullmoveNumber = 0
    check badCounters.pack.isErr
    badCounters.fullmoveNumber = 1
    badCounters.halfmoveClock = 0x1_0000_0000
    check badCounters.pack.isErr
