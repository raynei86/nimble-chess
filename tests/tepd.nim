import nimblechess/[board, epd, fen]
import ./[minitest, positions]

const
  emptyEpd = "4k3/8/8/8/8/8/8/4K3 w - -"
  bratkoEpd = "1k1r4/pp1b1R2/3q2pp/4p3/2B5/4Q3/PPP2B2/2K5 b - -"

func errorOf(epd: string): string =
  case Board.fromEpd(epd)
  of Ok(parsed): "no error for " & parsed.board.fen
  of Err(message): message

proc operation(epd, opcode: string): EpdValue =
  ## Gets the operand of an operation, or ends the program if it is missing.
  valueOf(Board.fromEpd(epd)).operations.value(opcode).get

proc rewritten(epd: string): string =
  ## Reads an EPD and writes it again.
  let parsed = valueOf(Board.fromEpd(epd))
  parsed.board.epd(parsed.operations)

suite "Operands":
  test "matching":
    case epdValue("BK.01")
    of EpdText(text): check text == "BK.01"
    else: check false
    case epdValue(-3)
    of EpdInteger(number): check number == -3
    else: check false
    case epdValue(0.5)
    of EpdDecimal(number): check number == 0.5
    else: check false
    case epdValue(move("e2e4"))
    of EpdMoves(moves): check moves == @[move("e2e4")]
    else: check false

  test "comparing":
    check epdValue() == epdValue()
    check epdValue(1) == epdValue(1)
    check epdValue(1) != epdValue(2)
    check epdValue(1) != epdValue(1.0)
    check epdValue(1.5) == epdValue(1.5)
    check epdValue(1.5) != epdValue(2.5)
    check epdValue("1") == epdValue("1")
    check epdValue("1") != epdValue("2")
    check epdValue("1") != epdValue(1)
    check epdValue("") != epdValue()
    check epdValue(move("e2e4")) == epdValue([move("e2e4")])
    check epdValue(move("e2e4")) != epdValue(move("d2d4"))
    check epdValue([move("e2e4")]) != epdValue([move("e2e4"), move("d2d4")])

suite "Writing EPD":
  test "every kind of operand":
    let board = position(emptyEpd)
    check board.epd == emptyEpd
    check board.epd([]) == emptyEpd
    check board.epd({"noop": epdValue()}) == emptyEpd & " noop;"
    check board.epd({"ce": epdValue(-31)}) == emptyEpd & " ce -31;"
    check board.epd({"pi": epdValue(3.14)}) == emptyEpd & " pi 3.14;"
    check board.epd({"x": epdValue(2.0)}) == emptyEpd & " x 2.0;"
    check board.epd({"id": epdValue("a; b")}) == emptyEpd & " id \"a; b\";"
    check board.epd({"sm": epdValue(Move.null)}) == emptyEpd & " sm --;"

  test "several operations":
    check position(bratkoEpd).epd({
      "bm": epdValue(move("d6d1")),
      "id": epdValue("BK.01"),
    }) == bratkoEpd & " bm Qd1+; id \"BK.01\";"

  test "special characters":
    check position(emptyEpd).epd({"id": epdValue("a\"b\\c\td\ne\rf")}) ==
      emptyEpd & """ id "a\"b\\c\td\ne\rf";"""

  test "several moves":
    # The moves of a variation follow each other.
    let variation = position("k7/8/8/8/8/8/4PPPP/4K1NR w K - 0 1")
    check variation.epd({"pv": epdValue([
      move("g1f3"), move("a8a7"), move("e1g1")])}) ==
      "k7/8/8/8/8/8/4PPPP/4K1NR w K - pv Nf3 Ka7 O-O;"
    check initBoard().epd({"pv": epdValue([
      move("e2e4"), move("d7d5"), move("e4d5")])}) ==
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - pv e4 d5 exd5;"

    # The best moves and the moves to avoid are sorted, but others are not.
    let kings = position("8/8/8/4k3/8/1K6/8/8 b - - 0 1")
    let moves = [move("e5e6"), move("e5e4"), move("e5d6")]
    check kings.epd({
      "bm": epdValue(moves), "am": epdValue(moves), "xy": epdValue(moves),
    }) == "8/8/8/4k3/8/1K6/8/8 b - - " &
      "bm Kd6 Ke4 Ke6; am Kd6 Ke4 Ke6; xy Ke6 Ke4 Kd6;"

  test "en passant square":
    let board = position("4k3/8/8/8/4P3/8/8/4K3 b - e3 0 1")
    check board.epd == "4k3/8/8/8/4P3/8/8/4K3 b - -"
    check board.epd(EnPassantMode.Always) == "4k3/8/8/8/4P3/8/8/4K3 b - e3"
    check board.epd({"noop": epdValue()}, EnPassantMode.Always) ==
      "4k3/8/8/8/4P3/8/8/4K3 b - e3 noop;"

suite "Reading EPD":
  test "position":
    let parsed = valueOf(Board.fromEpd(
      "r2qnrnk/p2b2b1/1p1p2pp/2pPpp2/1PP1P3/PRNBB3/3QNPPP/5RK1 w - - " &
      "bm f4; id \"BK.24\";"))
    check parsed.board.fen ==
      "r2qnrnk/p2b2b1/1p1p2pp/2pPpp2/1PP1P3/PRNBB3/3QNPPP/5RK1 w - - 0 1"
    check parsed.operations == @[
      ("bm", epdValue(move("f2f4"))), ("id", epdValue("BK.24"))]
    check parsed.operations.value("bm") == some(epdValue(move("f2f4")))
    check parsed.operations.value("am").isNone

  test "no operations":
    for epd in [emptyEpd, "4k3/8/8/8/8/8/8/4K3", emptyEpd & ";",
                "  " & emptyEpd & " ; ; ", emptyEpd & " - -;"]:
      let parsed = valueOf(Board.fromEpd(epd))
      check parsed.board.fen == emptyEpd & " 0 1"
      check parsed.operations.len == 0

  test "move counters":
    let parsed = valueOf(Board.fromEpd(
      "4k3/8/8/8/8/8/8/4K3 b - - fmvn 17; hmvc 13"))
    check parsed.board.fen == "4k3/8/8/8/8/8/8/4K3 b - - 13 17"
    check parsed.operations.value("fmvn") == some(epdValue(17))
    check parsed.operations.value("hmvc") == some(epdValue(13))
    check valueOf(Board.fromEpd(emptyEpd & " fmvn 0;")).board.fen ==
      emptyEpd & " 0 1"

  test "numbers":
    let epd = emptyEpd & " a -2; b +3; c 4.5 ; d -.5; e 1e3; f 007; i .5; " &
      "g 9223372036854775807; h -9223372036854775808;"
    check operation(epd, "a") == epdValue(-2)
    check operation(epd, "b") == epdValue(3)
    check operation(epd, "c") == epdValue(4.5)
    check operation(epd, "d") == epdValue(-0.5)
    check operation(epd, "e") == epdValue(1000.0)
    check operation(epd, "f") == epdValue(7)
    check operation(epd, "i") == epdValue(0.5)
    check operation(epd, "g") == epdValue(high(int))
    check operation(epd, "h") == epdValue(low(int))

  test "moves":
    let queen = "4k3/8/3QK3/8/8/8/8/8 w - - bm Qe7# Qb8#;"
    check operation(queen, "bm") == epdValue([move("d6e7"), move("d6b8")])
    check operation("6k1/1p6/6K1/8/8/8/8/7Q w - - pv Qh7+ Kf8 Qf7#;", "pv") ==
      epdValue([move("h1h7"), move("g8f8"), move("h7f7")])
    check operation("4k3/8/8/2N5/8/8/8/4K3 w - - test Ne4", "test") ==
      epdValue(move("c5e4"))
    check operation("4k3/8/8/2N5/8/8/8/4K3 w - - xy Ne4  Nd3 ;", "xy") ==
      epdValue([move("c5e4"), move("c5d3")])

    let nulls = emptyEpd & " bm --; pv -- Kd8; sm --;"
    check operation(nulls, "bm") == epdValue(Move.null)
    check operation(nulls, "pv") == epdValue([Move.null, move("e8d8")])
    check operation(nulls, "sm") == epdValue(Move.null)

  test "operations without an operand":
    let epd = emptyEpd & " noop; bm; am ; pv"
    check operation(epd, "noop") == epdValue()
    # These always have moves.
    for opcode in ["bm", "am", "pv"]:
      check operation(epd, opcode) == epdValue(newSeq[Move](0))

  test "texts":
    let epd = emptyEpd &
      """ a "x; y"; b "say \"hi\""; c "back\\slash"; d "a\tb\nc\rd\q"; e "";"""
    check operation(epd, "a") == epdValue("x; y")
    check operation(epd, "b") == epdValue("say \"hi\"")
    check operation(epd, "c") == epdValue("back\\slash")
    check operation(epd, "d") == epdValue("a\tb\nc\rdq")
    check operation(epd, "e") == epdValue("")
    # The end of the line also ends a text.
    check operation(emptyEpd & " bm Kd1; id \"", "id") == epdValue("")
    check operation(emptyEpd & " id \"abc", "id") == epdValue("abc")
    check operation(emptyEpd & " id \"abc\\", "id") == epdValue("abc")

  test "separators":
    let parsed = valueOf(Board.fromEpd(
      "4k3/8/8/8/8/8/8/4K3  w\t- -  - - a 1;; ; b\t2;c 3;d \"x\" e 4;"))
    check parsed.operations == @[("a", epdValue(1)), ("b", epdValue(2)),
      ("c", epdValue(3)), ("d", epdValue("x")), ("e", epdValue(4))]

  test "repeated operations":
    # The last one replaces the others.
    check valueOf(Board.fromEpd(emptyEpd & " a 1; b 2; a 3;")).operations ==
      @[("a", epdValue(3)), ("b", epdValue(2))]

  test "reading and writing":
    for epd in [
      emptyEpd & " bm --; pv -- Kd8; sm --; n -1;",
      emptyEpd & " en_passant \"x\"; noop; a 0.25; b -7; c 1e+20;",
      bratkoEpd & " bm Qd1+; id \"BK.01\";",
      emptyEpd & """ id "a\"b\\c\td\ne\rf";""",
    ]:
      check rewritten(epd) == epd

  test "errors":
    check errorOf("") == "empty fen"
    check errorOf("4k3/8/8/8/8/8/8/4K3 x - - id \"a\";") ==
      "expected 'w' or 'b' for turn part of fen: 4k3/8/8/8/8/8/8/4K3 x - -"
    for opcode in [",", "1", "_a", "\"a\"", "a\"b"]:
      check errorOf(emptyEpd & " " & opcode & ";") ==
        "invalid epd opcode: " & opcode
    check errorOf(startingFen) == "invalid epd opcode: 0"
    for number in ["99999999999999999999", "1x", "1.2.3", "+", "1 2", "1e999",
                   "-9223372036854775809", "1_000", "1_0.5", "-5-"]:
      check errorOf(emptyEpd & " ce " & number & ";") ==
        "invalid number for epd operation ce: " & number
    check errorOf(emptyEpd & " bm Kd8;") ==
      "illegal san: Kd8 in " & emptyEpd & " 0 1"
    check errorOf(emptyEpd & " pv Kd1 Kd1;") ==
      "illegal san: Kd1 in 4k3/8/8/8/8/8/8/3K4 b - - 1 1"
    check errorOf(emptyEpd & " id abc;") == "invalid san: abc"
    for operation in ["hmvc -1", "fmvn -1", "hmvc 1.5", "fmvn", "hmvc \"3\""]:
      check errorOf(emptyEpd & " " & operation & ";") ==
        "expected a count for epd operation " & operation[0..3]
