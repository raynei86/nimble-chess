## Parsing and formatting of the UCI text protocol.

import std/[math, options, strutils, tables]
import ../board
import ./[errors, score, options, limit, info]

export options, tables

func nextToken*(line: string): tuple[token, rest: string] =
  ## Gets the next whitespace-delimited token and the rest of the line.
  ##
  ## Leading whitespace is skipped. The rest is returned after the first run
  ## of whitespace following the token, with any further whitespace unchanged.
  var index = 0
  while index < line.len and line[index] in Whitespace:
    inc index
  if index >= line.len:
    return ("", "")

  let start = index
  while index < line.len and line[index] notin Whitespace:
    inc index
  result.token = line[start ..< index]

  while index < line.len and line[index] in Whitespace:
    inc index
  result.rest = line[index .. ^1]

func isUciMoveToken*(token: string): bool =
  ## Tests if a token is syntactically a UCI move.
  token == "0000" or Move.fromUci(token).isSome

proc createVariationLine*(rootBoard: Board,
    line: string): Result[tuple[moves: seq[Move], rest: string], string] =
  ## Reads UCI moves from the start of a line.
  ##
  ## Returns the parsed moves and the unconsumed part of the line. Returns an
  ## error if a syntactically valid move is illegal in the position.
  var board = rootBoard
  board.clearStack()
  var remaining = line
  var moves: seq[Move]

  while remaining.len > 0:
    let (token, rest) = nextToken(remaining)
    if token.len == 0:
      break
    if not isUciMoveToken(token):
      return ok((moves, remaining))
    let pushed = board.pushUci(token)
    if pushed.isErr:
      return err(pushed.error)
    moves.add(pushed.get)
    remaining = rest

  ok((moves, remaining))

proc tryParseInt(text: string, value: var int): bool =
  try:
    value = parseInt(text)
    true
  except ValueError:
    false

proc tryParseFloat(text: string, value: var float): bool =
  try:
    value = parseFloat(text)
    true
  except ValueError:
    false

func intInfoKey(parameter: string): InfoKey =
  case parameter
  of "depth": ikDepth
  of "seldepth": ikSeldepth
  of "nodes": ikNodes
  of "multipv": ikMultipv
  of "currmovenumber": ikCurrmovenumber
  of "hashfull": ikHashfull
  of "nps": ikNps
  of "tbhits": ikTbhits
  of "cpuload": ikCpuload
  of "movesleft": ikMovesleft
  else: ikDepth

proc parseUciInfo*(arg: string, rootBoard: Board,
    selector: Info = infoAll): InfoDict =
  ## Parses the arguments of an `info` line.
  ##
  ## Malformed values are ignored, so this is tolerant of engine output that
  ## does not follow the UCI specification exactly.
  if selector == infoNone:
    return

  var remaining = arg
  while remaining.len > 0:
    let (parameter, rest) = nextToken(remaining)
    remaining = rest

    case parameter
    of "string":
      result[ikString] = infoValue(remaining)
      break
    of "depth", "seldepth", "nodes", "multipv", "currmovenumber", "hashfull",
        "nps", "tbhits", "cpuload", "movesleft":
      let (token, after) = nextToken(remaining)
      remaining = after
      var number: int
      if tryParseInt(token, number):
        result[intInfoKey(parameter)] = infoValue(number)
    of "time":
      let (token, after) = nextToken(remaining)
      remaining = after
      var milliseconds: int
      if tryParseInt(token, milliseconds):
        result[ikTime] = infoValue(milliseconds.float / 1000.0)
    of "ebf":
      let (token, after) = nextToken(remaining)
      remaining = after
      var number: float
      if tryParseFloat(token, number):
        result[ikEbf] = infoValue(number)
    of "score":
      if ifScore in selector:
        let (kind, afterKind) = nextToken(remaining)
        let (value, afterValue) = nextToken(afterKind)
        remaining = afterValue

        let (bound, afterBound) = nextToken(remaining)
        if bound == "lowerbound":
          result[ikLowerbound] = infoValue(true)
          remaining = afterBound
        elif bound == "upperbound":
          result[ikUpperbound] = infoValue(true)
          remaining = afterBound

        var number: int
        if tryParseInt(value, number):
          if kind == "cp":
            result[ikScore] = infoValue(PovScore(relative: Cp(number),
              turn: rootBoard.turn))
          elif kind == "mate":
            result[ikScore] = infoValue(PovScore(relative: Mate(number),
              turn: rootBoard.turn))
    of "currmove":
      let (token, after) = nextToken(remaining)
      remaining = after
      let move = Move.fromUci(token)
      if move.isSome:
        result[ikCurrmove] = infoValue(move.get)
    of "currline":
      if ifCurrline in selector:
        var lines: OrderedTable[int, seq[Move]]
        if result.contains(ikCurrline) and
            result[ikCurrline].kind == ivCurrline:
          lines = result[ikCurrline].currline
        else:
          lines = initOrderedTable[int, seq[Move]]()
          result[ikCurrline] = currlineValue(lines)

        let (cpunrText, afterCpunr) = nextToken(remaining)
        remaining = afterCpunr
        var cpunr: int
        if tryParseInt(cpunrText, cpunr):
          let variation = createVariationLine(rootBoard, remaining)
          if variation.isOk:
            let (moves, rest) = variation.get
            lines[cpunr] = moves
            result[ikCurrline] = currlineValue(lines)
            remaining = rest
    of "refutation":
      if ifRefutation in selector:
        var refutations: OrderedTable[Move, seq[Move]]
        if result.contains(ikRefutation) and
            result[ikRefutation].kind == ivRefutation:
          refutations = result[ikRefutation].refutation
        else:
          refutations = initOrderedTable[Move, seq[Move]]()
          result[ikRefutation] = refutationValue(refutations)

        var board = rootBoard
        board.clearStack()
        let (refutedText, afterRefuted) = nextToken(remaining)
        remaining = afterRefuted
        let refuted = board.pushUci(refutedText)
        if refuted.isOk:
          let variation = createVariationLine(board, remaining)
          if variation.isOk:
            let (moves, rest) = variation.get
            refutations[refuted.get] = moves
            result[ikRefutation] = refutationValue(refutations)
            remaining = rest
    of "pv":
      if ifPv in selector:
        let variation = createVariationLine(rootBoard, remaining)
        if variation.isOk:
          let (moves, rest) = variation.get
          result[ikPv] = infoValue(moves)
          remaining = rest
    of "wdl":
      let (winsText, afterWins) = nextToken(remaining)
      let (drawsText, afterDraws) = nextToken(afterWins)
      let (lossesText, afterLosses) = nextToken(afterDraws)
      remaining = afterLosses
      var wins, draws, losses: int
      if tryParseInt(winsText, wins) and
          tryParseInt(drawsText, draws) and
          tryParseInt(lossesText, losses):
        result[ikWdl] = infoValue(PovWdl(
          relative: initWdl(wins, draws, losses), turn: rootBoard.turn))
    else:
      discard

proc parseUciBestMove*(board: Board, args: string): BestMove =
  ## Parses the arguments of a `bestmove` line.
  ##
  ## Raises `EngineError` if the best move is not a legal UCI move.
  let tokens = args.splitWhitespace()
  if tokens.len == 0 or tokens[0] in ["(none)", "NULL"]:
    return initBestMove()

  var working = board
  let pushed = working.pushUci(tokens[0].toLowerAscii)
  if pushed.isErr:
    raise newException(EngineError, pushed.error)
  let move = pushed.get

  var ponder = none(Move)
  if tokens.len >= 3 and tokens[1] == "ponder" and
      tokens[2] notin ["(none)", "NULL"]:
    let parsed = working.parseUci(tokens[2].toLowerAscii)
    if parsed.isOk:
      ponder = some(parsed.get)

  initBestMove(move = some(move), ponder = ponder)

func parsePosition*(args: string, chess960 = false): Result[Board, string] =
  ## Parses the arguments of a UCI `position` command.
  ##
  ## `args` is the part after `position`. Returns a board with the starting
  ## position and the moves applied.
  var rest = args

  let (kind, afterKind) = nextToken(rest)
  if kind.len == 0:
    return err("missing position kind")
  rest = afterKind

  var board: Board
  case kind
  of "startpos":
    board = initBoard(chess960)
  of "fen":
    var fenParts: seq[string]
    var remaining = rest
    while remaining.len > 0:
      let (token, after) = nextToken(remaining)
      if token.len == 0:
        break
      if token == "moves":
        break
      fenParts.add(token)
      remaining = after

    if fenParts.len < 4:
      return err("incomplete fen")
    if fenParts.len > 6:
      return err("too many fen fields")
    let parsed = Board.fromFen(fenParts.join(" "), chess960 = chess960)
    if parsed.isErr:
      return err(parsed.error)
    board = parsed.get
    rest = remaining
  else:
    return err("expected 'startpos' or 'fen'")

  let (keyword, afterKeyword) = nextToken(rest)
  if keyword.len == 0:
    return ok(board)
  if keyword != "moves":
    return err("expected 'moves'")
  rest = afterKeyword

  while rest.len > 0:
    let (token, after) = nextToken(rest)
    if token.len == 0:
      break
    if token == "0000":
      return err("null moves are not allowed in position")
    let pushed = board.pushUci(token)
    if pushed.isErr:
      return err("illegal move " & token & ": " & pushed.error)
    rest = after

  ok(board)

func positionCommand*(board: Board): string =
  ## Formats a UCI `position` command for a board.
  var safeHistory = true
  for move in board.moveStack:
    if move.isNull:
      safeHistory = false
      break

  let root = if safeHistory: board.root() else: board
  let fen = root.fen(shredder = board.chess960,
    enPassant = EnPassantMode.Fen)

  var parts = @["position"]
  if fen == startingFen:
    parts.add("startpos")
  else:
    parts.add("fen")
    parts.add(fen)

  if safeHistory and board.moveStack.len > 0:
    parts.add("moves")
    for move in board.moveStack:
      parts.add(move.uci)

  parts.join(" ")

func roundToInt(value: float): int =
  let floorValue = floor(value)
  let fraction = value - floorValue
  if fraction < 0.5:
    int(floorValue)
  elif fraction > 0.5:
    int(floorValue) + 1
  else:
    let lower = int(floorValue)
    if (lower and 1) == 0: lower else: lower + 1

func milliseconds(seconds: float): int =
  max(1, roundToInt(seconds * 1000.0))

func formatGo*(limit: Limit, rootMoves = none(seq[Move]), ponder = false,
    infinite = false): string =
  ## Formats a UCI `go` command.
  var parts = @["go"]
  if ponder:
    parts.add("ponder")
  if limit.whiteClock.isSome:
    parts.add("wtime")
    parts.add($milliseconds(limit.whiteClock.get))
  if limit.blackClock.isSome:
    parts.add("btime")
    parts.add($milliseconds(limit.blackClock.get))
  if limit.whiteInc.isSome:
    parts.add("winc")
    parts.add($roundToInt(limit.whiteInc.get * 1000.0))
  if limit.blackInc.isSome:
    parts.add("binc")
    parts.add($roundToInt(limit.blackInc.get * 1000.0))
  if limit.remainingMoves.isSome and limit.remainingMoves.get > 0:
    parts.add("movestogo")
    parts.add($limit.remainingMoves.get)
  if limit.depth.isSome:
    parts.add("depth")
    parts.add($max(1, limit.depth.get))
  if limit.nodes.isSome:
    parts.add("nodes")
    parts.add($max(1, limit.nodes.get))
  if limit.mate.isSome:
    parts.add("mate")
    parts.add($max(1, limit.mate.get))
  if limit.time.isSome:
    parts.add("movetime")
    parts.add($milliseconds(limit.time.get))
  if infinite:
    parts.add("infinite")
  if rootMoves.isSome:
    parts.add("searchmoves")
    if rootMoves.get.len == 0:
      parts.add("0000")
    else:
      for move in rootMoves.get:
        parts.add(move.uci)
  parts.join(" ")

type
  GoParameters* = object
    ## Parsed parameters of a UCI `go` command.
    limit*: Limit
    ponder*: bool
    infinite*: bool
    rootMoves*: Option[seq[Move]]
      ## `some(@[])` means an explicit empty `searchmoves` list;
      ## `none` means no root-move restriction.

func isGoKeyword(token: string): bool =
  token in ["ponder", "infinite", "wtime", "btime", "winc", "binc",
            "movestogo", "depth", "nodes", "mate", "movetime",
            "searchmoves"]

proc readGoInt(token, name: string, positive: bool): Result[int, string] =
  var value: int
  if not tryParseInt(token, value):
    return err("invalid value for go parameter '" & name & "': " & token)
  if positive and value <= 0:
    return err("go parameter '" & name & "' must be positive")
  if not positive and value < 0:
    return err("go parameter '" & name & "' must be non-negative")
  ok(value)

proc parseGo*(board: Board, args: string): Result[GoParameters, string] =
  ## Parses the arguments of a UCI `go` command.
  ##
  ## `args` is the part after `go`. Unknown tokens are ignored. The board is
  ## used to validate the moves of a `searchmoves` list.
  var params = GoParameters(limit: initLimit())
  var rest = args

  template takeValue(name: string): untyped =
    let (valueToken, afterValue) = nextToken(rest)
    if valueToken.len == 0:
      return err("missing value for go parameter '" & name & "'")
    rest = afterValue
    valueToken

  while rest.len > 0:
    let (token, after) = nextToken(rest)
    if token.len == 0:
      break
    rest = after

    case token
    of "ponder":
      params.ponder = true
    of "infinite":
      params.infinite = true
    of "wtime", "btime", "winc", "binc", "movetime":
      let valueToken = takeValue(token)
      let parsed = readGoInt(valueToken, token, positive = false)
      if parsed.isErr:
        return err(parsed.error)
      let seconds = float(parsed.get) / 1000.0
      case token
      of "wtime": params.limit.whiteClock = some(seconds)
      of "btime": params.limit.blackClock = some(seconds)
      of "winc": params.limit.whiteInc = some(seconds)
      of "binc": params.limit.blackInc = some(seconds)
      of "movetime": params.limit.time = some(seconds)
      else: discard
    of "movestogo", "depth", "nodes", "mate":
      let valueToken = takeValue(token)
      let parsed = readGoInt(valueToken, token, positive = true)
      if parsed.isErr:
        return err(parsed.error)
      let value = parsed.get
      case token
      of "movestogo": params.limit.remainingMoves = some(value)
      of "depth": params.limit.depth = some(value)
      of "nodes": params.limit.nodes = some(value)
      of "mate": params.limit.mate = some(value)
      else: discard
    of "searchmoves":
      var moves: seq[Move]
      var sawEmpty = false
      while rest.len > 0:
        let (moveToken, moveRest) = nextToken(rest)
        if moveToken.len == 0:
          break
        if isGoKeyword(moveToken):
          break
        if moveToken == "0000":
          if moves.len > 0:
            return err("invalid searchmove: 0000")
          sawEmpty = true
        else:
          let parsed = board.parseUci(moveToken)
          if parsed.isErr:
            return err("illegal searchmove: " & moveToken & ": " &
              parsed.error)
          moves.add(parsed.get)
        rest = moveRest
      params.rootMoves = some(moves)
    else:
      discard

  ok(params)

func setOptionCommand*(name: string, value: ConfigValue): string =
  ## Formats a UCI `setoption` command.
  result = "setoption name " & name
  case value.kind
  of cvNone:
    discard
  of cvBool:
    if value.boolVal:
      result.add(" value true")
    else:
      result.add(" value false")
  of cvInt:
    result.add(" value " & $value.num)
  of cvString:
    result.add(" value " & value.str)

func parseOptionInt(text: string): Option[int] =
  if text.len == 0:
    return none(int)
  var number: int
  if tryParseInt(text, number): some(number) else: none(int)

proc parseUciOption*(arg: string): EngineOption =
  ## Parses the arguments of an `option` line.
  ##
  ## Raises `EngineError` if the line is malformed or its default value is not
  ## valid for the announced option type.
  var tokens = arg.splitWhitespace()
  var index = 0
  if tokens.len > 0 and tokens[0] == "option":
    inc index
  if index < tokens.len and tokens[index] == "name":
    inc index

  var nameParts: seq[string]
  while index < tokens.len and tokens[index] != "type":
    nameParts.add(tokens[index])
    inc index

  if index >= tokens.len:
    raise newException(EngineError, "option line has no type: " & arg)
  let name = nameParts.join(" ")
  if name.len == 0:
    raise newException(EngineError, "option line has no name: " & arg)

  inc index
  if index >= tokens.len:
    raise newException(EngineError, "option line has no type: " & arg)
  let optionType = tokens[index]
  inc index

  var defaultParts: seq[string]
  var varParts: seq[string]
  var values: seq[string]
  var defaultText, minText, maxText: string
  var mode = ""

  template flushCurrent() =
    if mode == "default" and defaultParts.len > 0:
      defaultText = defaultParts.join(" ")
    elif mode == "var" and varParts.len > 0:
      values.add(varParts.join(" "))
    defaultParts = @[]
    varParts = @[]

  while index < tokens.len:
    let token = tokens[index]
    case token
    of "default":
      flushCurrent()
      mode = "default"
      inc index
    of "min":
      flushCurrent()
      mode = ""
      if index + 1 < tokens.len:
        minText = tokens[index + 1]
        index += 2
      else:
        inc index
    of "max":
      flushCurrent()
      mode = ""
      if index + 1 < tokens.len:
        maxText = tokens[index + 1]
        index += 2
      else:
        inc index
    of "var":
      flushCurrent()
      mode = "var"
      inc index
    else:
      if mode == "default":
        defaultParts.add(token)
      elif mode == "var":
        varParts.add(token)
      inc index

  flushCurrent()

  let minimum = parseOptionInt(minText)
  let maximum = parseOptionInt(maxText)
  let base = initEngineOption(name, optionType, configValue(),
    minimum, maximum, values)
  let parsedDefault = base.parse(configValue(defaultText))
  initEngineOption(name, optionType, parsedDefault, minimum, maximum, values)

func opponentConfiguration*(opponent: Opponent,
    options: UciOptionMap[EngineOption]): ConfigMapping =
  ## Gets the UCI_Opponent configuration for an opponent.
  if opponent.name.isNone or opponent.name.get.len == 0:
    return initConfigMapping()
  if not options.contains("UCI_Opponent"):
    return initConfigMapping()

  let rating = if opponent.rating.isSome: $opponent.rating.get else: "none"
  let title = if opponent.title.isSome: opponent.title.get else: "none"
  let playerType =
    if opponent.isEngine.get(false): "computer" else: "human"

  result["UCI_Opponent"] = configValue(
    title & " " & rating & " " & playerType & " " & opponent.name.get)

func parseId*(arg: string): tuple[key, value: string] =
  ## Parses the arguments of an `id` line.
  let (key, rest) = nextToken(arg)
  (key, rest.strip)
