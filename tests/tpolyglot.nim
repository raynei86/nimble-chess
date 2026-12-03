import std/[options, os, random, unittest]
import nimblechess
import nimblechess/polyglot

proc addEntry(data: var string, key: uint64, rawMove: uint16,
              weight: uint16, learn: uint32 = 0) =
  for shift in countdown(56, 0, 8):
    data.add(char(int((key shr shift) and 0xFF)))
  data.add(char(int((rawMove shr 8) and 0xFF)))
  data.add(char(int(rawMove and 0xFF)))
  data.add(char(int((weight shr 8) and 0xFF)))
  data.add(char(int(weight and 0xFF)))
  for shift in countdown(24, 0, 8):
    data.add(char(int((learn shr shift) and 0xFF)))

func encodeMove(fromSquare, toSquare: Square,
                promotion = 0, drop = 0): uint16 =
  var to = toSquare
  var promo = promotion
  if drop != 0:
    to = fromSquare
    promo = drop
  uint16(ord(to)) or (uint16(ord(fromSquare)) shl 6) or
    (uint16(promo) shl 12)

suite "Polyglot":
  test "hash vectors":
    var board = initBoard()
    check polyglotHash(board) == 0x463B96181691FC9C'u64

    for (san, expected) in [
      ("e4", 0x823C9B50FD114196'u64),
      ("d5", 0x0756B94461C50FB0'u64),
      ("e5", 0x662FAFB965DB29D4'u64),
      ("f5", 0x22A48B5A8E47FF78'u64),
      ("Ke2", 0x652A607CA3F242C1'u64),
      ("Kf7", 0x00FDD303C946BDD9'u64),
    ]:
      discard board.pushSan(san).get
      check polyglotHash(board) == expected

    var second = initBoard()
    for san in ["a4", "b5", "h4", "b4", "c4"]:
      discard second.pushSan(san).get
    check polyglotHash(second) == 0x3C8123EA7B067637'u64
    discard second.pushSan("bxc3").get
    discard second.pushSan("Ra3").get
    check polyglotHash(second) == 0x5C3F9B829B279560'u64

  test "book parsing":
    let board = initBoard()
    let key = polyglotHash(board)

    var data: string
    data.addEntry(key, encodeMove(Square.E2, Square.E4), 5, 11)
    data.addEntry(key, encodeMove(Square.D2, Square.D4), 10, 22)
    data.addEntry(key, encodeMove(Square.D2, Square.D5), 100, 33)

    let parsed = parsePolyglotBook(data)
    check parsed.isOk
    let book = parsed.get
    check book.len == 3
    check book[0].weight == 5
    check book[0].learn == 11
    check book[0].move == Move.fromUci("e2e4").get
    check book[1].move == Move.fromUci("d2d4").get

    # The illegal d2d5 entry is filtered in a board context.
    let legal = book.findAll(board)
    check legal.len == 2
    check legal[0].move == Move.fromUci("e2e4").get
    check legal[1].move == Move.fromUci("d2d4").get

    # Raw lookups do not filter by legality.
    check book.findAll(key).len == 3
    check book.find(key).get.weight == 100

    # The highest-weight legal entry wins.
    let best = book.find(board)
    check best.isSome
    check best.get.move == Move.fromUci("d2d4").get
    check best.get.weight == 10

    check book.findAll(board, minimumWeight = 10).len == 1
    check book.find(board, minimumWeight = 10).get.weight == 10

    let excluded = book.find(board,
      excludeMoves = [Move.fromUci("d2d4").get])
    check excluded.get.move == Move.fromUci("e2e4").get

  test "castling notation":
    let standard = Board.fromFen(
      "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").get
    var data: string
    data.addEntry(polyglotHash(standard),
      encodeMove(Square.E1, Square.H1), 1)
    let book = parsePolyglotBook(data).get

    let standardEntry = book.find(standard)
    check standardEntry.isSome
    check standardEntry.get.move == Move.fromUci("e1g1").get

    let chess960 = Board.fromFen(
      "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", chess960 = true).get
    let chess960Entry = book.find(chess960)
    check chess960Entry.isSome
    check chess960Entry.get.move == Move.fromUci("e1h1").get

  test "promotion and drops":
    let board = Board.fromFen("7k/4P3/8/8/8/8/8/4K3 w - - 0 1").get
    var data: string
    data.addEntry(polyglotHash(board),
      encodeMove(Square.E7, Square.E8, promotion = 4), 1)
    let book = parsePolyglotBook(data).get
    let entry = book.find(board)
    check entry.isSome
    check entry.get.move == Move.fromUci("e7e8q").get

    # Raw drop decoding: from == to and the piece is in the promotion field.
    var dropData: string
    dropData.addEntry(0'u64, encodeMove(Square.E4, Square.E4, drop = 2), 1)
    let dropBook = parsePolyglotBook(dropData).get
    check dropBook[0].move.drop == some(PieceType.Bishop)

  test "ends and errors":
    let empty = parsePolyglotBook("")
    check empty.isOk
    check empty.get.len == 0
    check empty.get.find(initBoard()).isNone

    check parsePolyglotBook("abc").isErr

    let board = initBoard()
    var data: string
    data.addEntry(polyglotHash(board), encodeMove(Square.E2, Square.E4), 1)

    let path = getTempDir() / "nimblechess_polyglot_test.bin"
    writeFile(path, data)
    let opened = openPolyglotBook(path)
    removeFile(path)
    check opened.isOk
    check opened.get.len == 1

    check openPolyglotBook(path).isErr

  test "random choice":
    let board = initBoard()
    let key = polyglotHash(board)
    var data: string
    data.addEntry(key, encodeMove(Square.E2, Square.E4), 5)
    data.addEntry(key, encodeMove(Square.D2, Square.D4), 10)
    let book = parsePolyglotBook(data).get

    var rng = initRand(12345)
    var e4 = 0
    var d4 = 0
    for _ in 0 ..< 400:
      let chosen = book.choice(board, rng)
      check chosen.isSome
      if chosen.get.move == Move.fromUci("e2e4").get: inc e4
      elif chosen.get.move == Move.fromUci("d2d4").get: inc d4

    check e4 > 0
    check d4 > 0

    var weightedD4 = 0
    for _ in 0 ..< 400:
      let chosen = book.weightedChoice(board, rng)
      check chosen.isSome
      if chosen.get.move == Move.fromUci("d2d4").get: inc weightedD4
    check weightedD4 > 200
