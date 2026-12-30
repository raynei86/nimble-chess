import std/[options, sequtils, tables, unittest]
import nimblechess

proc uciMove(uci: string): Move =
  Move.fromUci(uci).get

proc asPairs(ops: EpdOperations): seq[(string, EpdValue)] =
  toSeq(ops.pairs)

suite "EPD":
  test "output":
    # A move and a string.
    let board = Board.fromFen(
      "1k1r4/pp1b1R2/3q2pp/4p3/2B5/4Q3/PPP2B2/2K5 b - - 0 1").get
    check board.epd([
      ("bm", epdValue(uciMove("d6d1"))),
      ("id", epdValue("BK.01")),
    ]) == "1k1r4/pp1b1R2/3q2pp/4p3/2B5/4Q3/PPP2B2/2K5 b - - " &
      "bm Qd1+; id \"BK.01\";"

    # A noop and a number.
    let empty = Board.fromFen("4k3/8/8/8/8/8/8/4K3 w - - 0 1").get
    check empty.epd([("noop", epdValue())]) ==
      "4k3/8/8/8/8/8/8/4K3 w - - noop;"
    check empty.epd([("pi", epdValue(3.14))]) ==
      "4k3/8/8/8/8/8/8/4K3 w - - pi 3.14;"

    # A variation.
    let variation = Board.fromFen(
      "k7/8/8/8/8/8/4PPPP/4K1NR w K - 0 1").get
    check variation.epd([("pv", epdValue([
      uciMove("g1f3"), uciMove("a8a7"), uciMove("e1h1"),
    ]))]) == "k7/8/8/8/8/8/4PPPP/4K1NR w K - pv Nf3 Ka7 O-O;"

    # A set of moves is sorted by notation.
    let moves = Board.fromFen("8/8/8/4k3/8/1K6/8/8 b - - 0 1").get
    check moves.epd([("bm", epdValue([
      uciMove("e5e6"), uciMove("e5e4"),
    ]))]) == "8/8/8/4k3/8/1K6/8/8 b - - bm Ke4 Ke6;"

    # Opcodes that are also names of formatting options.
    check empty.epd([
      ("shredder", epdValue()),
      ("promoted", epdValue("x")),
    ], shredder = true) ==
      "4k3/8/8/8/8/8/8/4K3 w - - shredder; promoted \"x\";"

  test "parse":
    var board = initBoard()
    let parsed = board.setEpd(
      "r2qnrnk/p2b2b1/1p1p2pp/2pPpp2/1PP1P3/PRNBB3/3QNPPP/5RK1 w - " &
      "- bm f4; id \"BK.24\";")
    check parsed.isOk
    check board.fen ==
      "r2qnrnk/p2b2b1/1p1p2pp/2pPpp2/1PP1P3/PRNBB3/3QNPPP/5RK1 w - - 0 1"
    check parsed.get["bm"].kind == EpdValueKind.MoveList
    check parsed.get["bm"].moves == @[uciMove("f2f4")]
    check parsed.get["id"].text == "BK.24"

    # Half-move counter and full-move number operations.
    let counters = board.setEpd("4k3/8/8/8/8/8/8/4K3 b - - fmvn 17; hmvc 13")
    check counters.isOk
    check board.fen == "4k3/8/8/8/8/8/8/4K3 b - - 13 17"
    check counters.get["fmvn"].integer == 17
    check counters.get["hmvc"].integer == 13

    # Parsed SANs use the context of the position.
    let context = board.setEpd("4k3/8/8/2N5/8/8/8/4K3 w - - test Ne4")
    check context.isOk
    check context.get["test"].move == uciMove("c5e4")

    # A set of moves.
    let bestMoves = board.setEpd("4k3/8/3QK3/8/8/8/8/8 w - - bm Qe7# Qb8#;")
    check bestMoves.isOk
    check bestMoves.get["bm"].moves.len == 2
    check uciMove("d6b8") in bestMoves.get["bm"].moves
    check uciMove("d6e7") in bestMoves.get["bm"].moves

    # A stack of moves for a variation.
    let pv = board.setEpd("6k1/1p6/6K1/8/8/8/8/7Q w - - pv Qh7+ Kf8 Qf7#;")
    check pv.isOk
    check pv.get["pv"].moves == @[
      uciMove("h1h7"), uciMove("g8f8"), uciMove("h7f7"),
    ]

    # Semicolons inside strings.
    let semicolon = board.setEpd(
      "r2qk2r/ppp1b1pp/2n1p3/3pP1n1/3P2b1/2PB1NN1/PP4PP/R1BQK2R w KQkq - " &
      "bm Nxg5; c0 \"ERET.095; Queen sacrifice\";")
    check semicolon.isOk
    check semicolon.get["bm"].moves == @[uciMove("f3g5")]
    check semicolon.get["c0"].text == "ERET.095; Queen sacrifice"

    # String escaping.
    let escaped = board.setEpd(
      """4k3/8/8/8/8/8/8/4K3 w - - a "foo\"bar";; ; b "foo\\\\";""")
    check escaped.isOk
    check escaped.get["a"].text == """foo"bar"""
    check escaped.get["b"].text == "foo\\\\"

    # Unmatched trailing quote.
    let unmatched = board.setEpd(
      "1k1r4/pp1b1R2/3q2pp/4p3/2B5/4Q3/PPP2B2/2K5 b - - bm Qd1+; id \"")
    check unmatched.isOk
    check unmatched.get["bm"].moves == @[uciMove("d6d1")]
    check unmatched.get["id"].text == ""
    check board.epd(asPairs(unmatched.get)) ==
      "1k1r4/pp1b1R2/3q2pp/4p3/2B5/4Q3/PPP2B2/2K5 b - - " &
      "bm Qd1+; id \"\";"

    # Null moves.
    let nulls = board.setEpd(
      "4k3/8/8/8/8/8/8/4K3 w - - bm --; pv -- Kd8; sm --; n -1;")
    check nulls.isOk
    check nulls.get["bm"].moves == @[Move.null]
    check nulls.get["pv"].moves == @[Move.null, uciMove("e8d8")]
    check nulls.get["sm"].move.isNull
    check nulls.get["n"].integer == -1

    # Invalid opcodes.
    check Board.fromEpd("4k3/8/8/8/8/8/8/4K3 w - - ,;").isErr
    var standard = initBoard()
    check standard.setEpd(startingFen).isErr

    # Too many dashes.
    let eret = Board.fromEpd(
      "r1bqk1r1/1p1p1n2/p1n2pN1/2p1b2Q/2P1Pp2/1PN5/PB4PP/R4RK1 w q - - " &
      "bm Rxf4; id \"ERET 001 - Entlastung\";")
    check eret.isOk
    check eret.get[1]["id"].text == "ERET 001 - Entlastung"
    check eret.get[1]["bm"].moves == @[uciMove("f1f4")]

  test "round trip":
    let board = Board.fromFen("4k3/8/8/8/8/8/8/4K3 w - - 0 1").get
    let epd = board.epd([
      ("bm", epdValue([Move.null])),
      ("pv", epdValue([Move.null, uciMove("e8d8")])),
      ("sm", epdValue(Move.null)),
      ("n", epdValue(-1)),
    ])
    check epd == "4k3/8/8/8/8/8/8/4K3 w - - bm --; pv -- Kd8; sm --; n -1;"

    let parsed = Board.fromEpd(epd)
    check parsed.isOk
    let (parsedBoard, operations) = parsed.get
    check parsedBoard.fen == board.fen
    check operations["bm"].moves == @[Move.null]
    check operations["pv"].moves == @[Move.null, uciMove("e8d8")]
    check operations["sm"].move.isNull
    check operations["n"].integer == -1
    check parsedBoard.epd(asPairs(operations)) == epd

    # A string operand round-trips.
    let stringEpd = """4k3/8/8/8/8/8/8/4K3 w - - en_passant "x";"""
    let stringParsed = Board.fromEpd(stringEpd)
    check stringParsed.isOk
    check stringParsed.get[1]["en_passant"].text == "x"
    check stringParsed.get[0].epd(asPairs(stringParsed.get[1])) == stringEpd

  test "numeric":
    var board = initBoard()
    let parsed = board.setEpd(
      "8/2K5/8/8/8/8/3p4/1k2N3 b - - wdl_table 2; wdl 2; dtz 1;")
    check parsed.isOk
    check parsed.get["wdl_table"].integer == 2
    check parsed.get["wdl"].integer == 2
    check parsed.get["dtz"].integer == 1
    check board.fen == "8/2K5/8/8/8/8/3p4/1k2N3 b - - 0 1"

    let negative = board.setEpd(
      "8/1K6/4q3/8/8/6p1/8/2k5 w - - wdl_table -2; wdl -2; dtz -2;")
    check negative.isOk
    check negative.get["wdl_table"].integer == -2
    check negative.get["dtz"].integer == -2

  test "oversized integer operand":
    check Board.fromEpd(
      "4k3/8/8/8/8/8/8/4K3 w - - ce 99999999999999999999;").isErr
