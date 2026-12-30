import std/[options, sequtils, sets, strutils, unittest]
import nimblechess
import nimblechess/pgn

proc m(uci: string): Move =
  Move.fromUci(uci).get

suite "PGN":
  test "header escaping":
    const cases = [
      ("Plain", "Plain"),
      ("The \"Open\"", "The \\\"Open\\\""),
      ("C:\\chess", "C:\\\\chess"),
      ("quote \" and slash \\", "quote \\\" and slash \\\\"),
      ("ends in \\", "ends in \\\\"),
      ("right ] bracket", "right ] bracket"),
    ]
    for (value, encoded) in cases:
      var game = withoutTagRoster()
      game.headers["Event"] = value
      check game.toPgn == "[Event \"" & encoded & "\"]\n\n*"
      let parsed = readGame(game.toPgn).get
      check parsed.headers["Event"] == value

    var game = initGame()
    expect AssertionDefect:
      game.headers.setHeader("Event", "a\nb")
    expect AssertionDefect:
      game.headers.setHeader("~", "foo")
    game.headers["Event"] = "a\nb"
    expect AssertionDefect:
      discard game.toPgn

  test "exporter":
    var game = initGame()
    game.root.comments = @["Test game:"]
    game.headers["Result"] = "*"
    game.headers["VeryLongHeader"] =
      "This is a very long header, much wider than the 80 columns that " &
      "PGNs are formatted with by default"

    let e4 = game.root.addVariation(m("e2e4"))
    e4.comments = @["Scandinavian Defense:"]
    let e4d5 = e4.addVariation(m("d7d5"))
    let e4h5 = e4.addVariation(m("h7h5"))
    e4h5.nags.incl(NagMistake)
    e4h5.startingComments = @["This"]
    e4h5.comments = @["is nonsense"]
    let e4e5 = e4.addVariation(m("e7e5"))
    let qf3 = e4e5.addVariation(m("d1f3"))
    qf3.nags.incl(NagMistake)
    let e4c5 = e4.addVariation(m("c7c5"))
    e4c5.comments = @["Sicilian"]
    let exd5 = e4d5.addMainVariation(m("e4d5"))
    exd5.comments = @["Best", "and the end of this {example}"]

    check game.toPgn(PgnWriteOptions(headers: false, comments: false,
                                     variations: false)) ==
      "1. e4 d5 2. exd5 *"
    check game.toPgn(PgnWriteOptions(headers: false, comments: false)) ==
      "1. e4 d5 ( 1... h5 ) ( 1... e5 2. Qf3 ) ( 1... c5 ) 2. exd5 *"

    const expected = """[Event "?"]
[Site "?"]
[Date "????.??.??"]
[Round "?"]
[White "?"]
[Black "?"]
[Result "*"]
[VeryLongHeader "This is a very long header, much wider than the 80 columns that PGNs are formatted with by default"]

{ Test game: } 1. e4 { Scandinavian Defense: } 1... d5 ( { This } 1... h5 $2
{ is nonsense } ) ( 1... e5 2. Qf3 $2 ) ( 1... c5 { Sicilian } ) 2. exd5
{ Best } { and the end of this example } *"""
    check game.toPgn == expected

  test "setup":
    var game = initGame()
    check game.board(game.root).fen == startingFen
    check "FEN" notin game.headers
    check "SetUp" notin game.headers
    check "Variant" notin game.headers

    let fen = "rnbqkbnr/pp1ppp1p/6p1/8/3pP3/5N2/PPP2PPP/RNBQKB1R w KQkq - 0 4"
    check game.setup(fen).isOk
    check game.headers["FEN"] == fen
    check game.headers["SetUp"] == "1"
    check "Variant" notin game.headers

    check game.setup(startingFen).isOk
    check "FEN" notin game.headers
    check "SetUp" notin game.headers
    check "Variant" notin game.headers

    var chess960 = initGame()
    const c960Fen = "rkbqrnnb/pppppppp/8/8/8/8/PPPPPPPP/RKBQRNNB w KQkq - 0 1"
    check chess960.setup(c960Fen).isOk
    check chess960.headers["Variant"] == "Chess960"
    check chess960.board(chess960.root).chess960
    check chess960.board(chess960.root).fen == c960Fen

  test "promote and demote":
    var game = initGame()
    let a = game.root.addVariation(m("a2a3"))
    let b = game.root.addVariation(m("b2b3"))
    check a.isMainVariation
    check not b.isMainVariation
    check game[0] == a
    check game[1] == b

    game.root.promote(m("b2b3"))
    check b.isMainVariation
    check not a.isMainVariation
    check game[0] == b
    check game[1] == a

    game.root.demote(m("b2b3"))
    check a.isMainVariation

    let c = game.root.addMainVariation(m("c2c3"))
    check c.isMainVariation
    check game[0] == c
    check game[1] == a
    check game[2] == b

  test "read game":
    const text = """ [Event "TCEC"]
[Site "s"]
[White "W"]
[Black "B"]
[Result "1-0"]

1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 1-0
"""
    let game = readGame(text).get
    check game.headers["Event"] == "TCEC"
    check game.headers["Result"] == "1-0"
    check game.errors.len == 0
    check toSeq(game.mainlineMoves).mapIt(it.uci) ==
      @["e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6"]

    # Multiple games.
    const games = """[Event "A"]


[Event "B"]
"""
    let parsed = readGames(games)
    check parsed.len == 2
    check parsed[0].headers["Event"] == "A"
    check parsed[1].headers["Event"] == "B"

    check readGame(" \n\n   ").isNone

  test "headers and comments":
    const text = """[WhiteTeam "United States "B" Olympiad"]
[Site "a "b" c" ]
[Event "x "y"

1. e4 {A common opening} 1... e5 {A common response} {An uncommon comment}
"""
    let game = readGame(text).get
    check game.headers["WhiteTeam"] == "United States \"B\" Olympiad"
    check game.headers["Site"] == "a \"b\" c"
    check game.headers["Event"] == "x \"y"
    check game.errors.len == 0
    let e4 = game[0]
    check e4.comments == @["A common opening"]
    check e4[0].comments == @["A common response", "An uncommon comment"]

    # Escaped and non-escaped backslashes.
    let backslash = readGame("[Event \"C:\\chess\"]\n\n*").get
    check backslash.headers["Event"] == "C:\\chess"
    check """[Event "C:\\chess"]""" in backslash.toPgn

  test "promotion":
    const text = """[FEN "4k3/P7/8/8/8/8/8/4K3 w - - 0 1"]

1. a8Q+
"""
    let game = readGame(text).get
    check game.errors.len == 0
    check game.root.endNode.move.get == m("a7a8q")
    check game.board(game.root.endNode).fen ==
      "Q3k3/8/8/8/8/8/8/4K3 b - - 0 1"

  test "chess960 without fen":
    let game = readGame("[Variant \"Chess960\"]\n\n1. e4 *").get
    check game[0].move.get == m("e2e4")
    check game.board(game[0]).chess960

  test "variation stack":
    let extraClosing = readGame("1. e4 (1. d4))) !? *").get
    check extraClosing.errors.len == 0
    check extraClosing[0].move.get == m("e2e4")
    check extraClosing[1].move.get == m("d2d4")

    let extraOpening = readGame("((( 1. c4 *").get
    check extraOpening.errors.len == 0
    check extraOpening[0].move.get == m("c2c4")

    let illegalMainline = readGame("1. e4 Nf3 ) e5 *").get
    check illegalMainline.errors.len == 1
    check toSeq(illegalMainline.mainlineMoves).mapIt(it.uci) == @["e2e4"]
    check illegalMainline[0].variations.len == 0

    let illegalVariation =
      readGame("1. e4 (1. d4 Nf6 2. Nf6) e5 2. Nf3 *").get
    check illegalVariation.errors.len == 1
    check toSeq(illegalVariation.mainlineMoves).mapIt(it.uci) ==
      @["e2e4", "e7e5", "g1f3"]
    check illegalVariation[1].move.get == m("d2d4")
    check illegalVariation[1][0].move.get == m("g8f6")

    let resultAfterError = readGame("1. e4 Nf3 (1... e5 0-1) 2. Nf3 1-0").get
    check resultAfterError.errors.len == 1
    check resultAfterError.headers["Result"] == "1-0"
    check toSeq(resultAfterError.mainlineMoves).mapIt(it.uci) == @["e2e4"]

    let resultInVariation = readGame("1. e4 (1. d4 Nf3 1-0) e5 *").get
    check resultInVariation.errors.len == 1
    check resultInVariation.headers["Result"] == "*"
    check toSeq(resultInVariation.mainlineMoves).mapIt(it.uci) ==
      @["e2e4", "e7e5"]

  test "starting comments":
    let game = readGame(
      "{Start of game} 1. e4 ({Start of variation} 1. d4) 1... e5").get
    check game.root.comments == @["Start of game"]
    check game[0].startingComments.len == 0
    check game[0].comments.len == 0
    check game[1].startingComments == @["Start of variation"]
    check game[1].comments.len == 0

    let emptyVariation = readGame("1. e4 e5 ({lonely}) 2. Nf3 Nc6 *").get
    let e5 = emptyVariation[0][0]
    let nf3 = e5[0]
    check nf3.startingComments.len == 0
    check e5.comments == @["lonely"]

  test "nags":
    let game = readGame(
      "$18 { intro } 1. e4 ( { better is } $142 1. d4 $1 ) 1... e5 " &
      "( $143 1... c5 ) ( $10 ) *").get
    check 18 in game.root.nags
    check game.root.comments == @["intro"]
    let e4 = game[0]
    let d4 = game[1]
    check d4.startingComments == @["better is"]
    check 142 in d4.startingNags
    check NagGoodMove in d4.nags
    let e5 = e4[0]
    let c5 = e4[1]
    check 143 in c5.startingNags
    check 10 in e5.nags
    check game.toPgn(PgnWriteOptions(headers: false, columns: 0)) ==
      "$18 { intro } 1. e4 ( { better is } $142 1. d4 $1 ) 1... e5 " &
      "$10 ( $143 1... c5 ) *"

    let symbols = readGame("1. b4?! g6 2. Bb2 Nc6? 3. Bxh8!!").get
    let b4 = symbols[0]
    let g6 = b4[0]
    let bb2 = g6[0]
    let nc6 = bb2[0]
    let bxh8 = nc6[0]
    check NagDubiousMove in b4.nags
    check NagMistake in nc6.nags
    check NagBrilliantMove in bxh8.nags

  test "semicolon and empty":
    let game = readGame("1. e4 ; e5").get
    check game[0].move.get == m("e2e4")
    check game[0].isEnd

    check readGame(" \n\n   ").isNone
    let bom = readGame("\xEF\xBB\xBF[Event \"A\"]\n\n*").get
    check bom.headers["Event"] == "A"

  test "result":
    check readGame("1. d4 1-0").get.headers["Result"] == "1-0"
    check readGame("1. e4 *").get.headers["Result"] == "*"

  test "missing setup":
    const text = """[Event "Test position"]
[Site "Black to move "]
[FEN "rbb1N1k1/pp1n1ppp/8/2Pp4/3P4/4P3/P1Q2PPq/R1BR1K2 b - - 0 1"]

1... Nxc5
"""
    let game = readGame(text).get
    check "FEN" in game.headers
    check "SetUp" notin game.headers
    check game.board(game.root) ==
      Board.fromFen("rbb1N1k1/pp1n1ppp/8/2Pp4/3P4/4P3/P1Q2PPq/R1BR1K2 b - - 0 1").get

  test "game from board":
    var board = initBoard()
    check board.pushSan("e4").isOk
    check board.pushSan("e5").isOk
    check board.pushSan("Nf3").isOk
    let game = fromBoard(board)
    check game.headers["Result"] == "*"
    check toSeq(game.mainlineMoves).mapIt(it.uci) ==
      @["e2e4", "e7e5", "g1f3"]
    check game.board(game.root.endNode).fen == board.fen

  test "node turn":
    var game = initGame()
    check game.turn(game.root) == Color.White
    let e4 = game.root.addVariation(m("e2e4"))
    check game.turn(e4) == Color.Black
    let e5 = e4.addVariation(m("e7e5"))
    check game.turn(e5) == Color.White

    var custom = initGame()
    check custom.setup("4k3/8/8/8/8/8/8/4K3 b - - 7 6").isOk
    check custom.turn(custom.root) == Color.Black

  test "time control":
    for header in ["40/7200:20/3600:900+30", "300+2", "180+0.5",
                   "5400+30d", "1800", "-"]:
      let parsed = parseTimeControl(header)
      check parsed.isOk
      check toPgn(parsed.get) == header

    for header in ["300+a", "300+ad", "600:20/180", "abc", "40/abc",
                   "1/2/3", "300+1+2", "300+inf", "300+nand", "300+-2",
                   "-300", "3_00", "+300", "300+.5", "300:",
                   "40/300::60", " 300", "?300", "-1", "*60", "", "?",
                   "0/300", "040/300"]:
      check parseTimeControl(header).isErr

    var game = initGame()
    let tc = parseTimeControl("40/6000+30:900+30").get
    game.setTimeControl(some(tc))
    check game.headers["TimeControl"] == "40/6000+30:900+30"
    check game.timeControl.get.get == tc
    game.setTimeControl(none(TimeControl))
    check game.headers["TimeControl"] == "?"
    check game.timeControl.get.isNone
    game.setTimeControl(some(TimeControl()))
    check game.timeControl.get.get.parts.len == 0

  test "annotations":
    var game = initGame()
    game.root.comments = @["foo [%bar] baz"]
    check game.clock(game.root).isNone
    game.setClock(game.root, some(12345.0))
    check game.root.comments == @["foo [%bar] baz", "[%clk 3:25:45]"]
    check game.clock(game.root) == some(12345.0)

    check game.eval(game.root).isNone
    game.setEval(game.root, some(PovScore(relative: Cp(-80), turn: Color.White)))
    check game.root.comments[^1] == "[%eval -0.80]"
    check game.eval(game.root).get.relative == Cp(-80)
    check game.evalDepth(game.root).isNone

    game.setEval(game.root, some(PovScore(relative: Mate(1), turn: Color.White)),
                 some(5))
    check game.root.comments[^1] == "[%eval #1,5]"
    check game.eval(game.root).get.relative == Mate(1)
    check game.evalDepth(game.root) == some(5)

    game.setEmt(game.root, some(321.0))
    check game.root.comments[^1] == "[%emt 0:05:21]"
    check game.emt(game.root) == some(321.0)

    game.setEval(game.root, none(PovScore))
    game.setEmt(game.root, none(float))
    game.setClock(game.root, none(float))
    check game.root.comments == @["foo [%bar] baz"]

    var last = initGame()
    last.root.comments = @[
      "[%clk 0:01:00] [%eval 0.10] a",
      "b [%clk 0:02:00] [%eval -0.20,5] [%emt 0:00:01] [%emt 0:00:02]",
    ]
    check last.clock(last.root) == some(120.0)
    check last.eval(last.root).get.relative == Cp(-20)
    check last.evalDepth(last.root) == some(5)
    check last.emt(last.root) == some(2.0)
    last.setClock(last.root, some(5.0))
    last.setEval(last.root, some(PovScore(relative: Cp(30), turn: Color.White)))
    last.setEmt(last.root, none(float))
    check last.root.comments == @["a", "b [%clk 0:00:05] [%eval 0.30]"]

  test "float clock":
    var game = initGame()
    game.root.comments = @["[%clk 0:00:01.234]"]
    check game.clock(game.root) == some(1.234)
    game.setClock(game.root, some(6.54321))
    check game.root.comments == @["[%clk 0:00:06.543]"]
    game.setClock(game.root, some(-70.0))
    check game.root.comments == @["[%clk 0:00:00]"]
    game.setClock(game.root, some(59.9996))
    check game.root.comments == @["[%clk 0:01:00]"]
    game.setClock(game.root, some(3599.9999))
    check game.root.comments == @["[%clk 1:00:00]"]

  test "eval mate zero":
    let game = readGame("1. f3 e5 2. g4 Qh4# { [%eval #0] } 0-1").get
    let node = game.root.endNode
    check node.comments == @["[%eval #0]"]
    check game.eval(node).get.relative == Mate(0)

    var mutated = game
    mutated.setEval(node, some(PovScore(relative: MateGiven, turn: Color.Black)))
    check node.comments == @["[%eval #0]"]
    check mutated.eval(node).get.relative == Mate(0)

  test "oversized nag":
    let game = readGame("1. e4 $99999999999999999999 e5 *").get
    check game.errors == @["invalid nag: $99999999999999999999"]
    check game[0].nags.len == 0
    check toSeq(game.mainlineMoves).mapIt(it.uci) == @["e2e4", "e7e5"]

  test "out of range annotations":
    var game = initGame()
    for annotation in ["0.30,99999999999999999999", "#99999999999999999999",
                       "#-9223372036854775808", "1e30", "-1e30", "inf",
                       "nan"]:
      game.root.comments = @["[%eval " & annotation & "]"]
      check game.eval(game.root).isNone
      check game.evalDepth(game.root).isNone

    for annotation in ["99999999999999999999:00:00",
                       "0:99999999999999999999:00"]:
      game.root.comments = @["[%clk " & annotation & "]"]
      check game.clock(game.root).isNone

  test "oversized time control":
    check parseTimeControl("99999999999999999999").isErr
    check parseTimeControl("99999999999999999999/60").isErr

  test "oversized fen counters":
    let game = readGame(
      "[FEN \"4k3/8/8/8/8/8/8/4K3 w - - 99999999999999999999 1\"]\n\n*").get
    check game.errors.len == 1
