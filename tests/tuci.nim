import std/[options, strutils, tables, unittest]
import nimblechess
import nimblechess/engine

func uciMove(uci: string): Move =
  Move.fromUci(uci).get

suite "UCI text":
  test "next token":
    check nextToken("depth 1 foo") == ("depth", "1 foo")
    check nextToken("  depth  1  ") == ("depth", "1  ")
    check nextToken("") == ("", "")
    check nextToken("   ") == ("", "")
    check nextToken("only") == ("only", "")

  test "variation lines":
    let board = initBoard()

    let variation = createVariationLine(board, "e2e4 e7e5 string foo")
    check variation.isOk
    check variation.get.moves == @[uciMove("e2e4"), uciMove("e7e5")]
    check variation.get.rest == "string foo"

    let nonMove = createVariationLine(board, "foo e2e4")
    check nonMove.isOk
    check nonMove.get.moves.len == 0
    check nonMove.get.rest == "foo e2e4"

    let illegal = createVariationLine(board, "e2e5")
    check illegal.isErr

  test "position command":
    let start = initBoard()
    check positionCommand(start) == "position startpos"

    var moved = start
    moved.push(uciMove("e2e4"))
    check positionCommand(moved) == "position startpos moves e2e4"

    let custom = Board.fromFen("8/8/8/8/8/8/8/K6k w - - 0 1").get
    check positionCommand(custom) == "position fen " &
      custom.fen(enPassant = EnPassantMode.Fen)

    var withNull = start
    withNull.push(Move.null)
    check positionCommand(withNull) == "position fen " &
      withNull.fen(enPassant = EnPassantMode.Fen)

    let chess960 = Board.fromChess960Pos(518).get
    check positionCommand(chess960) == "position fen " &
      chess960.fen(shredder = true, enPassant = EnPassantMode.Fen)

  test "go command":
    check formatGo(initLimit()) == "go"

    let limit = initLimit(whiteClock = some(0.001),
      blackClock = some(0.002), whiteInc = some(0.003),
      blackInc = some(0.004), remainingMoves = some(5), depth = some(6),
      nodes = some(7), mate = some(8), time = some(0.009))
    check formatGo(limit) ==
      "go wtime 1 btime 2 winc 3 binc 4 movestogo 5 depth 6 nodes 7 " &
      "mate 8 movetime 9"

    check formatGo(initLimit(time = some(0.123)),
      rootMoves = some(@[uciMove("e2e4"), uciMove("d2d4")]),
      ponder = true) ==
      "go ponder movetime 123 searchmoves e2e4 d2d4"

    check formatGo(initLimit(),
      rootMoves = some(newSeq[Move]())) == "go searchmoves 0000"
    check formatGo(initLimit(), infinite = true) == "go infinite"
    check formatGo(initLimit(remainingMoves = some(0))) == "go"
    check formatGo(initLimit(time = some(0.0001))) == "go movetime 1"
    check formatGo(initLimit(depth = some(0), nodes = some(0),
      mate = some(0))) == "go depth 1 nodes 1 mate 1"

  test "parse go":
    let board = initBoard()

    let empty = parseGo(board, "")
    check empty.isOk
    check empty.get.limit.time.isNone
    check empty.get.limit.depth.isNone
    check not empty.get.ponder
    check not empty.get.infinite
    check empty.get.rootMoves.isNone

    let parsed = parseGo(board,
      "wtime 1000 btime 2500 winc 50 binc 100 movestogo 40 " &
      "depth 6 nodes 1000 mate 3 movetime 1500").get
    check parsed.limit.whiteClock == some(1.0)
    check parsed.limit.blackClock == some(2.5)
    check parsed.limit.whiteInc == some(0.05)
    check parsed.limit.blackInc == some(0.1)
    check parsed.limit.remainingMoves == some(40)
    check parsed.limit.depth == some(6)
    check parsed.limit.nodes == some(1000)
    check parsed.limit.mate == some(3)
    check parsed.limit.time == some(1.5)

    let flags = parseGo(board, "ponder infinite").get
    check flags.ponder
    check flags.infinite

    # Unknown tokens are ignored; duplicate parameters use the last value.
    let duplicates = parseGo(board, "depth 3 foo bar 7 depth 5").get
    check duplicates.limit.depth == some(5)
    check parseGo(board, "perft 5").get.limit.depth.isNone

    # Searchmoves stop at the next recognized keyword.
    let moves = parseGo(board, "searchmoves e2e4 g1f3 depth 4").get
    check moves.limit.depth == some(4)
    check moves.rootMoves == some(@[uciMove("e2e4"), uciMove("g1f3")])

    let emptyMoves = parseGo(board, "searchmoves 0000").get
    check emptyMoves.rootMoves == some(newSeq[Move]())
    let bareMoves = parseGo(board, "searchmoves").get
    check bareMoves.rootMoves == some(newSeq[Move]())

    # Round trip through formatGo.
    let limit = initLimit(whiteClock = some(1.0), blackClock = some(2.0),
      whiteInc = some(0.05), blackInc = some(0.1), remainingMoves = some(20),
      depth = some(6), nodes = some(1000), mate = some(2), time = some(1.5))
    let roundTrip = parseGo(board,
      formatGo(limit, rootMoves = some(@[uciMove("e2e4")]),
               ponder = true)).get
    check roundTrip.limit.whiteClock == some(1.0)
    check roundTrip.limit.blackClock == some(2.0)
    check roundTrip.limit.whiteInc == some(0.05)
    check roundTrip.limit.blackInc == some(0.1)
    check roundTrip.limit.remainingMoves == some(20)
    check roundTrip.limit.depth == some(6)
    check roundTrip.limit.nodes == some(1000)
    check roundTrip.limit.mate == some(2)
    check roundTrip.limit.time == some(1.5)
    check roundTrip.ponder
    check roundTrip.rootMoves == some(@[uciMove("e2e4")])

    let emptyRootMoves = parseGo(board,
      formatGo(initLimit(), rootMoves = some(newSeq[Move]()))).get
    check emptyRootMoves.rootMoves == some(newSeq[Move]())

    let infinite = parseGo(board, formatGo(initLimit(), infinite = true)).get
    check infinite.infinite

    for args in ["depth", "depth x", "depth 0", "nodes 0", "mate 0",
                 "movestogo 0", "wtime", "wtime -1", "btime -1",
                 "winc -1", "binc -1", "movetime -1",
                 "searchmoves e2e5", "searchmoves e2e4 e7e5",
                 "searchmoves e2e4 0000"]:
      check parseGo(board, args).isErr

  test "parse position":
    let start = parsePosition("startpos")
    check start.isOk
    check start.get.fen == startingFen
    check start.get.moveStack.len == 0

    let moves = parsePosition("startpos moves e2e4 e7e5 g1f3").get
    check moves.fen ==
      "rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 1 2"
    check moves.moveStack.len == 3
    check moves.moveStack[0] == uciMove("e2e4")
    check moves.moveStack[2] == uciMove("g1f3")
    check moves.zobrist == computeZobrist(moves)

    # Six, five and four FEN fields.
    const castlingFen = "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"
    check parsePosition("fen " & castlingFen).get.fen == castlingFen
    let castlingMoves = parsePosition(
      "fen " & castlingFen & " moves e1g1 e8c8").get
    check castlingMoves.moveStack.len == 2

    check parsePosition("fen 8/8/8/8/8/8/8/K6k w - - 7").get.fen ==
      "8/8/8/8/8/8/8/K6k w - - 7 1"
    check parsePosition("fen 8/8/8/8/8/8/8/K6k w - -").get.fen ==
      "8/8/8/8/8/8/8/K6k w - - 0 1"

    # En passant and promotion.
    let ep = parsePosition(
      "fen rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3 " &
      "moves e5d6").get
    check ep.pieceAt(Square.D6) == Piece.fromSymbol("P")
    check ep.epSquare.isNone

    let promo = parsePosition(
      "fen 7k/4P3/8/8/8/8/8/4K3 w - - 0 1 moves e7e8q").get
    check promo.pieceAt(Square.E8) == Piece.fromSymbol("Q")

    # Chess960 and king-takes-rook castling.
    let chess960 = parsePosition("startpos moves e2e4", chess960 = true).get
    check chess960.chess960
    check chess960.moveStack[0] == uciMove("e2e4")

    const c960Fen = "3r1k1r/4pp2/8/8/8/8/8/4RKR1 w Gd - 1 1"
    let c960 = parsePosition("fen " & c960Fen & " moves f1g1",
                             chess960 = true).get
    check c960.chess960
    check c960.moveStack[0] == uciMove("f1g1")

    # Round trip through positionCommand.
    var board = initBoard()
    for uci in ["e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6"]:
      check board.pushUci(uci).isOk
    let command = positionCommand(board)
    let (_, commandArgs) = nextToken(command)
    let reparsed = parsePosition(commandArgs).get
    check reparsed.fen == board.fen
    check reparsed.moveStack == board.moveStack
    check reparsed.zobrist == board.zobrist

    var c960Board = Board.fromFen(c960Fen, chess960 = true).get
    check c960Board.pushUci("f1g1").isOk
    let c960Command = positionCommand(c960Board)
    let (_, c960Args) = nextToken(c960Command)
    let c960Reparsed = parsePosition(c960Args, chess960 = true).get
    check c960Reparsed.fen == c960Board.fen
    check c960Reparsed.moveStack == c960Board.moveStack

    # Errors.
    for args in ["", "foo", "fen", "fen 8/8/8/8/8/8/8/8",
                 "fen a b c d e f g", "startpos foo",
                 "startpos moves e2e5", "moves e2e4",
                 "startpos moves 0000",
                 "fen 8/8/8/8/8/8/8/K6k w - - 0 1 moves 0000",
                 "startpos moves e2e4 moves"]:
      check parsePosition(args).isErr

  test "setoption command":
    check setOptionCommand("Hash", configValue(32)) ==
      "setoption name Hash value 32"
    check setOptionCommand("Ponder", configValue(true)) ==
      "setoption name Ponder value true"
    check setOptionCommand("Ponder", configValue(false)) ==
      "setoption name Ponder value false"
    check setOptionCommand("Clear Hash", configValue()) ==
      "setoption name Clear Hash"
    check setOptionCommand("Debug Log File", configValue("/tmp/a b")) ==
      "setoption name Debug Log File value /tmp/a b"

  test "option parsing":
    let combo = parseUciOption(
      "name UCI_Variant type combo default chess var bughouse var chess " &
      "var mini var minishogi var threekings")
    check combo.name == "UCI_Variant"
    check combo.optionType == "combo"
    check combo.default == configValue("chess")
    check combo.values ==
      @["bughouse", "chess", "mini", "minishogi", "threekings"]

    let spin = parseUciOption(
      "option name Hash type spin default 16 min 1 max 33554432")
    check spin.name == "Hash"
    check spin.optionType == "spin"
    check spin.default == configValue(16)
    check spin.min == some(1)
    check spin.max == some(33554432)

    let checkOption = parseUciOption("name Ponder type check default false")
    check checkOption.name == "Ponder"
    check checkOption.default == configValue(false)

    let button = parseUciOption("name Clear Hash type button")
    check button.name == "Clear Hash"
    check button.default == configValue()

    let stringOption = parseUciOption(
      "name Debug Log File type string default /tmp/foo bar")
    check stringOption.name == "Debug Log File"
    check stringOption.default == configValue("/tmp/foo bar")

    let emptyString = parseUciOption(
      "name Debug Log File type string default")
    check emptyString.default == configValue("")

    let multiWordName = parseUciOption(
      "name Move Overhead type spin default 10 min 0 max 5000")
    check multiWordName.name == "Move Overhead"
    check multiWordName.default == configValue(10)

    expect EngineError:
      discard parseUciOption("name Missing Type default 1")
    expect EngineError:
      discard parseUciOption("name Bad Spin type spin default nope")

  test "id parsing":
    check parseId("name Stockfish 16") == ("name", "Stockfish 16")
    check parseId("author the Stockfish developers") ==
      ("author", "the Stockfish developers")

  test "info parsing":
    let board = Board.fromFen("8/8/6k1/8/8/8/1K6/3B4 w - - 0 1").get

    let refutation = parseUciInfo("refutation d1h5 g6h5", board)
    check refutation[ikRefutation].refutation[uciMove("d1h5")] ==
      @[uciMove("g6h5")]

    let emptyRefutation = parseUciInfo("refutation d1h5", board)
    check emptyRefutation[ikRefutation].refutation[uciMove("d1h5")] ==
      newSeq[Move]()

    let stringInfo = parseUciInfo(
      "string goes to end no matter score cp 4 what", board)
    check stringInfo[ikString].text ==
      "goes to end no matter score cp 4 what"

    let currline = parseUciInfo("currline 0 e2e4 e7e5", initBoard())
    check currline[ikCurrline].currline[0] ==
      @[uciMove("e2e4"), uciMove("e7e5")]

    let ebf = parseUciInfo("ebf 0.42", board)
    check ebf[ikEbf].decimal == 0.42

    let mate = parseUciInfo("depth 7 seldepth 8 score mate 3", board)
    check mate[ikDepth].integer == 7
    check mate[ikSeldepth].integer == 8
    check mate[ikScore].score ==
      PovScore(relative: Mate(3), turn: Color.White)

    let numbers = parseUciInfo(
      "tbhits 123 cpuload 456 hashfull 789 movesleft 42 time 987 " &
      "nodes 654 nps 321", board)
    check numbers[ikTbhits].integer == 123
    check numbers[ikCpuload].integer == 456
    check numbers[ikHashfull].integer == 789
    check numbers[ikMovesleft].integer == 42
    check numbers[ikTime].decimal == 0.987
    check numbers[ikNodes].integer == 654
    check numbers[ikNps].integer == 321

    let doubleSpaces = parseUciInfo(
      "depth 10 seldepth 9 score cp 22  time 17 nodes 48299 " &
      "nps 2683000 tbhits 0", board)
    check doubleSpaces[ikDepth].integer == 10
    check doubleSpaces[ikSeldepth].integer == 9
    check doubleSpaces[ikScore].score ==
      PovScore(relative: Cp(22), turn: Color.White)
    check doubleSpaces[ikTime].decimal == 0.017
    check doubleSpaces[ikNodes].integer == 48299
    check doubleSpaces[ikNps].integer == 2683000
    check doubleSpaces[ikTbhits].integer == 0

    let unknown = parseUciInfo(
      "depth 1 unkown1 seldepth 2 unknown2 time 16 nodes 1 score cp 72 " &
      "unknown3 wdl 249 747 4 multipv 1 uknown4 pv g1f3 g8f6 unknown5",
      initBoard())
    check unknown[ikDepth].integer == 1
    check unknown[ikSeldepth].integer == 2
    check unknown[ikTime].decimal == 0.016
    check unknown[ikNodes].integer == 1
    check unknown[ikScore].score ==
      PovScore(relative: Cp(72), turn: Color.White)
    check unknown[ikMultipv].integer == 1
    check unknown[ikPv].pv == @[uciMove("g1f3"), uciMove("g8f6")]

    let wdl = parseUciInfo(
      "depth 1 seldepth 2 time 16 nodes 1 score cp 72 wdl 249 747 4 " &
      "hashfull 0 nps 400 tbhits 0 multipv 1", initBoard())
    check wdl[ikWdl].wdl.white == initWdl(249, 747, 4)

  test "info selectors and bound flags":
    let board = initBoard()
    check parseUciInfo("score cp 10 pv e2e4", board, infoNone).len == 0

    let basic = parseUciInfo("score cp 10 pv e2e4", board, infoBasic)
    check ikScore notin basic
    check ikPv notin basic

    let scoreOnly = parseUciInfo("score cp 10 pv e2e4", board, {ifScore})
    check scoreOnly[ikScore].score.relative == Cp(10)
    check ikPv notin scoreOnly

    let pvOnly = parseUciInfo("score cp 10 pv e2e4", board, {ifPv})
    check ikScore notin pvOnly
    check pvOnly[ikPv].pv == @[uciMove("e2e4")]

    let lower = parseUciInfo(
      "depth 5 score cp 30 lowerbound pv e2e4", board)
    check lower[ikLowerbound].flag
    check lower[ikScore].score.relative == Cp(30)
    check lower[ikPv].pv == @[uciMove("e2e4")]

    let upper = parseUciInfo("score mate -2 upperbound", board)
    check upper[ikUpperbound].flag
    check upper[ikScore].score.relative == Mate(-2)

    let current = parseUciInfo("currmove d2d4", board)
    check current[ikCurrmove].move == uciMove("d2d4")

    # Malformed values are ignored rather than raising.
    check ikScore notin parseUciInfo("score cp nope", board)
    check ikWdl notin parseUciInfo("wdl 1 nope 3", board)
    check ikPv notin parseUciInfo("pv e2e5", board)

  test "bestmove parsing":
    let board = initBoard()

    let best = parseUciBestMove(board, "e2e4 ponder e7e5")
    check best.move == some(uciMove("e2e4"))
    check best.ponder == some(uciMove("e7e5"))

    check parseUciBestMove(board, "(none)").move.isNone
    check parseUciBestMove(board, "NULL").move.isNone
    check parseUciBestMove(board, "0000").move == some(Move.null)

    let invalidPonder = parseUciBestMove(board, "e2e4 ponder z9z9")
    check invalidPonder.move == some(uciMove("e2e4"))
    check invalidPonder.ponder.isNone

    let extraTokens = parseUciBestMove(board, "e2e4 ponder e7e5 extra")
    check extraTokens.ponder == some(uciMove("e7e5"))

    expect EngineError:
      discard parseUciBestMove(board, "e2e5")

    let promotionBoard =
      Board.fromFen("4k3/P7/8/8/8/8/8/4K3 w - - 0 1").get
    let promotion = parseUciBestMove(promotionBoard, "a7a8Q")
    check promotion.move == some(uciMove("a7a8q"))

  test "opponent configuration":
    var options = initUciOptionMap[EngineOption]()
    options["UCI_Opponent"] = initEngineOption("UCI_Opponent", "string",
      configValue(""))

    let computer = initOpponent(name = some("Eliza"), rating = some(3500),
      isEngine = some(true))
    let computerConfig = opponentConfiguration(computer, options)
    check computerConfig["UCI_Opponent"] ==
      configValue("none 3500 computer Eliza")

    let human = initOpponent(name = some("Guy Chapman"), title = some("GM"),
      rating = some(3000), isEngine = some(false))
    let humanConfig = opponentConfiguration(human, options)
    check humanConfig["UCI_Opponent"] ==
      configValue("GM 3000 human Guy Chapman")

    check opponentConfiguration(initOpponent(), options).len == 0
    check opponentConfiguration(computer,
      initUciOptionMap[EngineOption]()).len == 0
