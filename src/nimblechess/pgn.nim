## Portable Game Notation (PGN) reading and writing.

import std/[algorithm, math, options, parseutils, sets, strutils, tables]
import regex
import ./board
import ./engine/score
import ./private/parsing

export board, options, score, sets, tables

const
  tagRoster* = ["Event", "Site", "Date", "Round", "White", "Black", "Result"]

  NagNull* = 0
  NagGoodMove* = 1
  NagMistake* = 2
  NagBrilliantMove* = 3
  NagBlunder* = 4
  NagSpeculativeMove* = 5
  NagDubiousMove* = 6

type
  Headers* = OrderedTable[string, string]
    ## PGN headers. Roster tags are written first by the exporter.

  PgnNode* = ref object
    ## A node in a PGN game tree.
    parent*: PgnNode
    move*: Option[Move]
    variations*: seq[PgnNode]
    comments*: seq[string]
    nags*: HashSet[int]
    startingComments*: seq[string]
    startingNags*: HashSet[int]

  PgnGame* = object
    ## A PGN game: headers, the root node and parse errors.
    headers*: Headers
    root*: PgnNode
    errors*: seq[string]

  TimeControlPart* = object
    ## A period of a time control.
    moves*: Option[int]
      ## Number of moves in this period, or `none` for sudden death.
    time*: int
      ## Time for the period in seconds.
    increment*: float
      ## Seconds added after each move.
    delay*: float
      ## Seconds of delay before the clock starts, written with a `d` suffix.

  TimeControl* = object
    ## A PGN time control, as stored in the `TimeControl` header.
    parts*: seq[TimeControlPart]

func defaultHeaderValue(key: string): string =
  case key
  of "Date": "????.??.??"
  of "Result": "*"
  else: "?"

func initHeaders*(): Headers =
  ## Creates headers with the Seven Tag Roster defaults.
  result = initOrderedTable[string, string]()
  for key in tagRoster:
    result[key] = defaultHeaderValue(key)

func emptyHeaders*(): Headers =
  ## Creates empty headers.
  initOrderedTable[string, string]()

func validTagName*(name: string): bool =
  ## Checks if a PGN tag name is valid.
  if name.len == 0 or name[0] notin {'A'..'Z', 'a'..'z', '0'..'9'}:
    return false
  for c in name:
    if c notin {'A'..'Z', 'a'..'z', '0'..'9', '_', '+', '#', '=', ':', '-'}:
      return false
  true

proc setHeader*(headers: var Headers, name, value: string) =
  ## Sets a header, validating the tag name and value.
  doAssert validTagName(name), "invalid pgn header tag: " & name
  doAssert '\n' notin value and '\r' notin value,
    "line break in pgn header " & name & ": " & value
  headers[name] = value

func isChess960*(headers: Headers): bool =
  ## Checks if the `Variant` header denotes Chess960.
  headers.getOrDefault("Variant", "").toLowerAscii in [
    "chess960", "chess 960", "fischerandom", "fischerrandom",
    "fischer random",
  ]

func startBoard*(headers: Headers): Result[Board, string] =
  ## Creates the starting board described by the headers.
  let chess960 = headers.isChess960
  var board: Board
  if headers.hasKey("FEN"):
    let parsed = Board.fromFen(headers["FEN"], chess960 = chess960)
    if parsed.isErr:
      return err(parsed.error)
    board = parsed.get
  else:
    board = initBoard(chess960)
  board.chess960 = board.chess960 or board.hasChess960CastlingRights
  ok(board)

func initNode(parent: PgnNode, move: Option[Move]): PgnNode =
  PgnNode(parent: parent, move: move)

func initGame*(headers: Headers = initHeaders()): PgnGame =
  ## Creates a game with the given headers (Seven Tag Roster by default).
  PgnGame(headers: headers, root: initNode(nil, none(Move)))

func withoutTagRoster*(): PgnGame =
  ## Creates a game without the default Seven Tag Roster headers.
  initGame(emptyHeaders())

func next*(node: PgnNode): Option[PgnNode] =
  ## Gets the main variation of a node, if any.
  if node.variations.len > 0: some(node.variations[0]) else: none(PgnNode)

func endNode*(node: PgnNode): PgnNode =
  ## Follows the main variation to the last node.
  result = node
  while result.variations.len > 0:
    result = result.variations[0]

func isEnd*(node: PgnNode): bool =
  ## Checks if the node has no continuations.
  node.variations.len == 0

func isMainVariation*(node: PgnNode): bool =
  ## Checks if the node is the first variation of its parent.
  if node.parent == nil: return true
  node.parent.variations.len > 0 and node.parent.variations[0] == node

func isMainline*(node: PgnNode): bool =
  ## Checks if the node is on the mainline of the game.
  var current = node
  while current.parent != nil:
    if not isMainVariation(current):
      return false
    current = current.parent
  true

func startsVariation*(node: PgnNode): bool =
  ## Checks if the node starts a variation (it is not the main variation).
  node.parent != nil and node.parent.variations.len > 0 and
    node.parent.variations[0] != node

func variation*(node: PgnNode, move: Move): Option[PgnNode] =
  ## Gets a child node by move.
  for child in node.variations:
    if child.move.isSome and child.move.get == move:
      return some(child)
  none(PgnNode)

func hasVariation*(node: PgnNode, move: Move): bool =
  ## Checks if the node has a child with the given move.
  node.variation(move).isSome

func root*(node: PgnNode): PgnNode =
  ## Gets the root node of the game tree.
  result = node
  while result.parent != nil:
    result = result.parent

func `[]`*(node: PgnNode, index: int): PgnNode =
  ## Gets a variation by index.
  node.variations[index]

func next*(game: PgnGame): Option[PgnNode] =
  ## Gets the main variation of the root node.
  game.root.next

func `[]`*(game: PgnGame, index: int): PgnNode =
  ## Gets a first move by index.
  game.root.variations[index]

func variation*(game: PgnGame, move: Move): Option[PgnNode] =
  ## Gets a first move by move.
  game.root.variation(move)

proc promote*(node: PgnNode, move: Move) =
  ## Moves the child with the given move one position up.
  for index, child in node.variations:
    if child.move.isSome and child.move.get == move:
      if index > 0:
        swap(node.variations[index - 1], node.variations[index])
      return

proc demote*(node: PgnNode, move: Move) =
  ## Moves the child with the given move one position down.
  for index, child in node.variations:
    if child.move.isSome and child.move.get == move:
      if index + 1 < node.variations.len:
        swap(node.variations[index], node.variations[index + 1])
      return

func promoteToMain*(node: PgnNode, move: Move) =
  ## Moves the child with the given move to the front of the variations.
  for index, child in node.variations:
    if child.move.isSome and child.move.get == move:
      if index > 0:
        let promoted = node.variations[index]
        node.variations.delete(index)
        node.variations.insert(promoted, 0)
      return

proc addVariation*(node: PgnNode, move: Move, comment = "",
                   nags: openArray[int] = []): PgnNode =
  ## Adds a variation to the node and returns the child.
  result = initNode(node, some(move))
  node.variations.add(result)
  if comment.len > 0:
    result.comments.add(comment)
  for nag in nags:
    result.nags.incl(nag)

proc addMainVariation*(node: PgnNode, move: Move, comment = "",
                       nags: openArray[int] = []): PgnNode =
  ## Adds a variation and promotes it to the main variation.
  result = node.addVariation(move, comment, nags)
  node.promoteToMain(move)

proc addLine*(node: PgnNode, moves: openArray[Move], comment = "",
              startingComment = "", nags: openArray[int] = [],
              startingNags: openArray[int] = []): PgnNode =
  ## Adds a line of moves and returns its last node.
  var current = node
  if moves.len == 0:
    if comment.len > 0:
      current.comments.add(comment)
    for nag in nags:
      current.nags.incl(nag)
    return current

  for index, move in moves:
    current = current.addVariation(move)
    if index == 0:
      if startingComment.len > 0:
        current.startingComments.add(startingComment)
      for nag in startingNags:
        current.startingNags.incl(nag)

  if comment.len > 0:
    current.comments.add(comment)
  for nag in nags:
    current.nags.incl(nag)
  current

proc removeVariation*(node: PgnNode, move: Move) =
  ## Removes the child with the given move.
  for index, child in node.variations:
    if child.move.isSome and child.move.get == move:
      node.variations.delete(index)
      return

func board*(game: PgnGame, node: PgnNode): Board =
  ## Gets the position at the node. Complexity is `O(n)`.
  var moves: seq[Move]
  var current = node
  while current.parent != nil:
    if current.move.isSome:
      moves.add(current.move.get)
    current = current.parent

  result = game.headers.startBoard.get
  for index in countdown(moves.len - 1, 0):
    result.push(moves[index])

func ply*(game: PgnGame, node: PgnNode): int =
  ## Gets the number of half-moves up to the node.
  result = board(game, node).ply

func turn*(game: PgnGame, node: PgnNode): Color =
  ## Gets the side to move at the node.
  board(game, node).turn

func san*(game: PgnGame, node: PgnNode): string =
  ## Gets the SAN of the move leading to the node.
  doAssert node.parent != nil, "the root node has no move"
  board(game, node.parent).san(node.move.get)

func uci*(game: PgnGame, node: PgnNode): string =
  ## Gets the UCI notation of the move leading to the node.
  doAssert node.parent != nil, "the root node has no move"
  board(game, node.parent).uci(node.move.get)

iterator mainline*(game: PgnGame): PgnNode =
  ## Yields the nodes of the mainline, excluding the root.
  var node = game.root
  while node.variations.len > 0:
    node = node.variations[0]
    yield node

iterator mainlineMoves*(game: PgnGame): Move =
  ## Yields the moves of the mainline.
  for node in game.mainline:
    if node.move.isSome:
      yield node.move.get

proc setup*(game: var PgnGame, board: Board) =
  ## Sets the starting position from a board.
  let fen = board.fen
  if fen == startingFen and not board.chess960:
    game.headers.del("FEN")
    game.headers.del("SetUp")
    game.headers.del("Variant")
  else:
    game.headers["FEN"] = fen
    game.headers["SetUp"] = "1"
    if board.chess960:
      game.headers["Variant"] = "Chess960"
    else:
      game.headers.del("Variant")

proc setup*(game: var PgnGame, fen: string): Result[void, string] =
  ## Sets the starting position from a FEN.
  var parsed = Board.fromFen(fen)
  if parsed.isErr:
    return err(parsed.error)
  var board = parsed.get
  board.chess960 = board.chess960 or board.hasChess960CastlingRights
  game.setup(board)
  ok()

func fromBoard*(board: Board): PgnGame =
  ## Creates a game from the move stack of a board.
  result = initGame()
  result.setup(board.root)
  var node = result.root
  for move in board.moveStack:
    node = node.addVariation(move)
  result.headers["Result"] = board.result

func initTimeControlPart*(moves = none(int), time = 0,
                          increment = 0.0, delay = 0.0): TimeControlPart =
  TimeControlPart(moves: moves, time: time, increment: increment,
                  delay: delay)

func allDigits(text: string): bool =
  if text.len == 0:
    return false
  for c in text:
    if c notin {'0'..'9'}:
      return false
  true

func isValidMovesText(text: string): bool =
  if text.len == 0 or text[0] notin {'1'..'9'}:
    return false
  for c in text:
    if c notin {'0'..'9'}:
      return false
  true

func isValidBonusText(text: string): bool =
  if text.len == 0 or text[0] notin {'0'..'9'}:
    return false
  if text.len == 0:
    return false
  var dot = false
  var digits = 0
  for c in text:
    if c == '.':
      if dot: return false
      dot = true
    elif c in {'0'..'9'}:
      inc digits
    else:
      return false
  digits > 0

func parseTimeControl*(pgn: string): Result[TimeControl, string] =
  ## Parses a PGN `TimeControl` header value.
  if pgn == "-":
    return ok(TimeControl())
  if pgn.len == 0:
    return err("invalid time control: " & pgn)

  var tc = TimeControl()
  for text in pgn.split(':'):
    if text.len == 0:
      return err("invalid time control: " & pgn)

    var moves = none(int)
    var timeText = text
    let slash = text.find('/')
    if slash >= 0:
      let movesText = text[0 ..< slash]
      if not isValidMovesText(movesText):
        return err("invalid time control: " & pgn)
      var number = 0
      if not parseWholeInt(movesText, number):
        return err("invalid time control: " & pgn)
      moves = some(number)
      timeText = text[slash + 1 .. ^1]

    var bonusText = ""
    let plus = timeText.find('+')
    if plus >= 0:
      bonusText = timeText[plus + 1 .. ^1]
      timeText = timeText[0 ..< plus]
    var time = 0
    if not allDigits(timeText) or not parseWholeInt(timeText, time):
      return err("invalid time control: " & pgn)

    var increment = 0.0
    var delay = 0.0
    if plus >= 0:
      let isDelay = bonusText.len > 0 and bonusText[^1] in {'d', 'D'}
      if isDelay:
        bonusText.setLen(bonusText.len - 1)
      if not isValidBonusText(bonusText):
        return err("invalid time control: " & pgn)
      var bonus: float
      if parseFloat(bonusText, bonus) != bonusText.len:
        return err("invalid time control: " & pgn)
      if isDelay: delay = bonus else: increment = bonus

    tc.parts.add(initTimeControlPart(moves, time, increment, delay))

  for part in tc.parts[0 ..< tc.parts.len - 1]:
    if part.moves.isNone:
      return err("only last part of time control can be sudden death: " & pgn)
  ok(tc)

func formatSeconds(seconds: float): string =
  result = formatFloat(seconds, ffDecimal, 3)
  while result.len > 0 and result[^1] == '0':
    result.setLen(result.len - 1)
  if result.len > 0 and result[^1] == '.':
    result.setLen(result.len - 1)

func toPgn*(timeControl: TimeControl): string =
  ## Formats a time control as a PGN `TimeControl` value.
  if timeControl.parts.len == 0:
    return "-"
  for part in timeControl.parts[0 ..< timeControl.parts.len - 1]:
    doAssert part.moves.isSome,
      "only the last part of a time control can be sudden death"

  var parts: seq[string]
  for part in timeControl.parts:
    doAssert not (part.increment != 0 and part.delay != 0),
      "a time control part cannot have both increment and delay"
    var text =
      if part.moves.isSome: $part.moves.get & "/" & $part.time
      else: $part.time
    if part.increment != 0:
      text.add("+" & formatSeconds(part.increment))
    elif part.delay != 0:
      text.add("+" & formatSeconds(part.delay) & "d")
    parts.add(text)
  parts.join(":")

func timeControl*(game: PgnGame): Result[Option[TimeControl], string] =
  ## Parses the time control of the game, if any.
  let text = game.headers.getOrDefault("TimeControl", "")
  if text.len == 0 or text == "?":
    return ok(none(TimeControl))
  let parsed = parseTimeControl(text)
  if parsed.isErr:
    return err(parsed.error)
  ok(some(parsed.get))

proc setTimeControl*(game: var PgnGame, timeControl: Option[TimeControl]) =
  ## Sets the `TimeControl` header.
  if timeControl.isNone:
    game.headers["TimeControl"] = "?"
  else:
    game.headers["TimeControl"] = toPgn(timeControl.get)

type
  AnnotationKind = enum
    akEval, akClock, akEmt

  Annotation = object
    kind: AnnotationKind
    start, stop: int
    score: Option[Score]
    depth: Option[int]
    seconds: Option[float]

func parseEvalAnnotation(value: string, turn: Option[Color]):
    tuple[ok: bool, score: Option[Score], depth: Option[int]] =
  var text = value.strip()
  var depth = none(int)
  let comma = text.find(',')
  if comma >= 0:
    let depthText = text[comma + 1 .. ^1]
    if depthText.len == 0:
      return (false, none(Score), none(int))
    for c in depthText:
      if c notin {'0'..'9'}:
        return (false, none(Score), none(int))
    var number = 0
    if not parseWholeInt(depthText, number):
      return (false, none(Score), none(int))
    depth = some(number)
    text = text[0 ..< comma]

  if text.startsWith("#"):
    var mate = 0
    # The lowest integer can not be negated to change the point of view.
    if not parseWholeInt(text[1 .. ^1], mate) or mate == low(int):
      return (false, none(Score), none(int))
    if mate == 0:
      if turn.isNone:
        return (false, none(Score), none(int))
      let score = if turn.get == Color.White: Mate(0) else: MateGiven
      return (true, some(score), depth)
    return (true, some(Mate(mate)), depth)
  else:
    var cp: float
    if parseFloat(text, cp) != text.len:
      return (false, none(Score), none(int))
    let centipawns = round(cp * 100)
    # Also false for NaN.
    if not (abs(centipawns) <= float(high(int32))):
      return (false, none(Score), none(int))
    return (true, some(Cp(int(centipawns))), depth)

func parseClockAnnotation(value: string): Option[float] =
  let parts = value.strip().split(':')
  if parts.len != 3:
    return none(float)
  var hours, minutes: int
  var seconds: float
  if not parseWholeInt(parts[0], hours) or
      not parseWholeInt(parts[1], minutes) or
      parseFloat(parts[2], seconds) != parts[2].len:
    return none(float)
  some(float(hours) * 3600.0 + float(minutes) * 60.0 + seconds)

func scanAnnotations(comment: string, turn: Option[Color]): seq[Annotation] =
  var index = 0
  while true:
    let start = comment.find("[%", index)
    if start < 0:
      break
    let close = comment.find(']', start + 2)
    if close < 0:
      break

    let inner = comment[start + 2 ..< close]
    var annotation = Annotation(start: start, stop: close + 1)

    var recognized = false
    if inner.startsWith("eval "):
      let parsed = parseEvalAnnotation(inner[5 .. ^1], turn)
      if parsed.ok:
        annotation.kind = akEval
        annotation.score = parsed.score
        annotation.depth = parsed.depth
        recognized = true
    elif inner.startsWith("clk "):
      let parsed = parseClockAnnotation(inner[4 .. ^1])
      if parsed.isSome:
        annotation.kind = akClock
        annotation.seconds = parsed
        recognized = true
    elif inner.startsWith("emt "):
      let parsed = parseClockAnnotation(inner[4 .. ^1])
      if parsed.isSome:
        annotation.kind = akEmt
        annotation.seconds = parsed
        recognized = true

    if recognized:
      result.add(annotation)
    index = close + 1

func removalReplacement(prefix, suffix: char): string =
  if prefix == '\n' or suffix == '\n':
    "\n"
  elif prefix != '\0' and suffix != '\0':
    $suffix
  else:
    ""

func annotationSpan(comment: string, annotation: Annotation,
                    index: int): tuple[start, stop: int, prefix, suffix: char] =
  let rawStart =
    if annotation.start > 0 and comment[annotation.start - 1] in Whitespace:
      annotation.start - 1
    else:
      annotation.start
  result.start = max(rawStart, index)
  result.stop = annotation.stop
  if result.stop < comment.len and comment[result.stop] in Whitespace:
    inc result.stop
  result.prefix =
    if result.start < annotation.start: comment[result.start] else: '\0'
  result.suffix =
    if result.stop > annotation.stop: comment[result.stop - 1] else: '\0'

func normalizeCommentText(text: string): string =
  var lines = text.split('\n')
  for line in lines.mitems:
    var normalized: string
    var lastSpace = false
    for c in line:
      if c in {' ', '\t'}:
        if not lastSpace:
          normalized.add(' ')
        lastSpace = true
      else:
        normalized.add(c)
        lastSpace = false
    line = normalized.strip()
  lines.join("\n").strip()

func textWithoutAnnotations(comment: string, turn: Option[Color]): string =
  let annotations = scanAnnotations(comment, turn)
  var index = 0
  for annotation in annotations:
    let span = annotationSpan(comment, annotation, index)
    if span.stop <= index:
      continue
    result.add(comment[index ..< span.start])
    result.add(removalReplacement(span.prefix, span.suffix))
    index = span.stop
  result.add(comment[index .. ^1])
  result = normalizeCommentText(result)

func replaceAnnotation(comments: var seq[string], kind: AnnotationKind,
                       text: string, turn: Option[Color]) =
  var total = 0
  for comment in comments:
    for annotation in scanAnnotations(comment, turn):
      if annotation.kind == kind:
        inc total

  var seen = 0
  var changed = false
  for commentIndex in 0 ..< comments.len:
    let comment = comments[commentIndex]
    let annotations = scanAnnotations(comment, turn)
    var edited: string
    var index = 0
    var localChanged = false
    for annotation in annotations:
      if annotation.kind != kind:
        continue
      let span = annotationSpan(comment, annotation, index)
      if span.stop <= index:
        continue
      edited.add(comment[index ..< span.start])
      inc seen
      localChanged = true
      if seen == total and text.len > 0:
        let prefix = if span.prefix != '\0': $span.prefix else: ""
        let suffix = if span.suffix != '\0': $span.suffix else: ""
        edited.add(prefix & text & suffix)
      else:
        edited.add(removalReplacement(span.prefix, span.suffix))
      index = span.stop
    if localChanged:
      edited.add(comment[index .. ^1])
      comments[commentIndex] = edited
      changed = true

  if changed:
    var filtered: seq[string]
    for comment in comments:
      let stripped = comment.strip()
      if stripped.len > 0:
        filtered.add(stripped)
    comments = filtered

  if total == 0 and text.len > 0:
    comments.add(text)

func formatEval(value: PovScore, depth: Option[int],
                turn: Option[Color]): string =
  # Formatting always uses the point of view of White.
  let whiteScore = pov(value, Color.White)
  let cp = whiteScore.score
  let mate = whiteScore.mate
  var body: string
  if cp.isSome:
    body = formatFloat(float(cp.get) / 100.0, ffDecimal, 2)
  elif mate.isSome:
    let moves = mate.get
    if moves == 0 and turn.isSome and pov(value, turn.get) != Mate(0):
      return ""
    body = "#" & $moves
  else:
    return ""
  if depth.isSome:
    body.add("," & $max(depth.get, 0))
  "[%eval " & body & "]"

func formatClock(command: string, seconds: float): string =
  var remaining = round(max(0.0, seconds) * 1000.0) / 1000.0
  let hours = int(remaining / 3600.0)
  remaining -= float(hours) * 3600.0
  let minutes = int(remaining / 60.0)
  remaining -= float(minutes) * 60.0
  var secondsPart = formatFloat(remaining, ffDecimal, 3)
  while secondsPart.len > 0 and secondsPart[^1] == '0':
    secondsPart.setLen(secondsPart.len - 1)
  if secondsPart.len > 0 and secondsPart[^1] == '.':
    secondsPart.setLen(secondsPart.len - 1)
  let dot = secondsPart.find('.')
  let integerPart = if dot >= 0: secondsPart[0 ..< dot] else: secondsPart
  if integerPart.len < 2:
    secondsPart = "0" & secondsPart
  let minutesPart = if minutes < 10: "0" & $minutes else: $minutes
  "[%" & command & " " & $hours & ":" & minutesPart & ":" & secondsPart & "]"

func eval*(game: PgnGame, node: PgnNode): Option[PovScore] =
  ## Gets the last `[%eval ...]` annotation of the node, from the point of
  ## view of the side to move.
  let turn = game.turn(node)
  let annotations = scanAnnotations(node.comments.join(" "), some(turn))
  var found: Option[Annotation]
  for annotation in annotations:
    if annotation.kind == akEval:
      found = some(annotation)
  if found.isNone or found.get.score.isNone:
    return none(PovScore)
  let whiteScore = found.get.score.get
  let relative = pov(PovScore(relative: whiteScore, turn: Color.White), turn)
  some(PovScore(relative: relative, turn: turn))

func evalDepth*(game: PgnGame, node: PgnNode): Option[int] =
  ## Gets the depth of the last `[%eval ...]` annotation of the node.
  let annotations = scanAnnotations(node.comments.join(" "), some(game.turn(node)))
  var found: Option[Annotation]
  for annotation in annotations:
    if annotation.kind == akEval:
      found = some(annotation)
  if found.isSome: found.get.depth else: none(int)

func clock*(game: PgnGame, node: PgnNode): Option[float] =
  ## Gets the last `[%clk ...]` annotation of the node, in seconds.
  let annotations = scanAnnotations(node.comments.join(" "), some(game.turn(node)))
  var seconds = none(float)
  for annotation in annotations:
    if annotation.kind == akClock:
      seconds = annotation.seconds
  seconds

func emt*(game: PgnGame, node: PgnNode): Option[float] =
  ## Gets the last `[%emt ...]` annotation of the node, in seconds.
  let annotations = scanAnnotations(node.comments.join(" "), some(game.turn(node)))
  var seconds = none(float)
  for annotation in annotations:
    if annotation.kind == akEmt:
      seconds = annotation.seconds
  seconds

proc setEval*(game: PgnGame, node: PgnNode, value: Option[PovScore],
              depth = none(int)) =
  ## Sets or removes the `[%eval ...]` annotation of the node.
  let turn = game.turn(node)
  let text =
    if value.isSome: formatEval(value.get, depth, some(turn))
    else: ""
  node.comments.replaceAnnotation(akEval, text, some(turn))

proc setClock*(game: PgnGame, node: PgnNode, seconds: Option[float]) =
  ## Sets or removes the `[%clk ...]` annotation of the node.
  let text =
    if seconds.isSome: formatClock("clk", seconds.get)
    else: ""
  node.comments.replaceAnnotation(akClock, text, some(game.turn(node)))

proc setEmt*(game: PgnGame, node: PgnNode, seconds: Option[float]) =
  ## Sets or removes the `[%emt ...]` annotation of the node.
  let text =
    if seconds.isSome: formatClock("emt", seconds.get)
    else: ""
  node.comments.replaceAnnotation(akEmt, text, some(game.turn(node)))

const pgnMovetextRegex = re2(
  r"(?P<san>[NBKRQ]?[a-h]?[1-8]?[\-x]?[a-h][1-8](?:=?[nbrqkNBRQK])?|[PNBRQK]?@[a-h][1-8]|--|Z0|0000|@@@@|O-O(?:-O)?|0-0(?:-0)?)|(?P<comment>\{[^}]*\}?)|(?P<rest>;.*)|(?P<nag>\$[0-9]+)|(?P<begin>\()|(?P<end>\))|(?P<result>\*|1-0|0-1|1/2-1/2)|(?P<annotation>[?!]{1,2})")

type
  MovetextKind = enum
    mkSan, mkComment, mkRest, mkNag, mkBegin, mkEnd, mkResult, mkAnnotation

func groupText(text: string, match: RegexMatch2, name: string): Option[string] =
  let bounds = match.group(name)
  if bounds.a > bounds.b: none(string) else: some(text[bounds])

func movetextKind(text: string, match: RegexMatch2): Option[MovetextKind] =
  const groups = [
    (mkSan, "san"), (mkComment, "comment"), (mkRest, "rest"),
    (mkNag, "nag"), (mkBegin, "begin"), (mkEnd, "end"),
    (mkResult, "result"), (mkAnnotation, "annotation"),
  ]
  for (kind, name) in groups:
    if groupText(text, match, name).isSome:
      return some(kind)
  none(MovetextKind)

func annotationNag(text: string): int =
  case text
  of "!": NagGoodMove
  of "?": NagMistake
  of "!!": NagBrilliantMove
  of "??": NagBlunder
  of "!?": NagSpeculativeMove
  of "?!": NagDubiousMove
  else: NagNull

func commentText(token: string): string =
  var text = token
  if text.startsWith("{ "):
    text = text[2 .. ^1]
  elif text.startsWith("{"):
    text = text[1 .. ^1]
  if text.endsWith("}"):
    text.setLen(text.len - 1)
  if text.endsWith(" "):
    text.setLen(text.len - 1)
  text

proc parseHeaderLine(line: string, headers: var Headers): bool =
  ## Parses one or more tags from a header line.
  var index = 0
  while index < line.len and line[index] in {' ', '\t'}:
    inc index
  while index < line.len and line[index] == '[':
    inc index
    while index < line.len and line[index] in {' ', '\t'}:
      inc index

    let nameStart = index
    while index < line.len and line[index] notin {' ', '\t', '"', ']'}:
      inc index
    let name = line[nameStart ..< index]
    while index < line.len and line[index] in {' ', '\t'}:
      inc index
    if index >= line.len or line[index] != '"':
      break
    inc index

    var value: string
    var closed = false
    while index < line.len:
      let c = line[index]
      if c == '\\' and index + 1 < line.len:
        let escaped = line[index + 1]
        if escaped == '"' or escaped == '\\':
          value.add(escaped)
          index += 2
          continue
        value.add(c)
        inc index
        continue
      elif c == '"':
        var after = index + 1
        while after < line.len and line[after] in {' ', '\t'}:
          inc after
        if after >= line.len or line[after] == ']':
          inc index
          closed = true
          break
        value.add(c)
        inc index
        continue
      else:
        value.add(c)
        inc index

    if not closed:
      break
    while index < line.len and line[index] in {' ', '\t'}:
      inc index
    if index < line.len:
      if line[index] != ']':
        break
      inc index

    if validTagName(name):
      headers[name] = value
      result = true
    while index < line.len and line[index] in {' ', '\t'}:
      inc index

func isBlankLine(line: string): bool =
  line.strip.len == 0

func movetextEnds(line: string, inComment: var bool): bool =
  ## Checks whether the rest of the line starts a semicolon comment and
  ## updates the brace-comment state.
  var index = 0
  while index < line.len:
    if inComment:
      if line[index] == '}':
        inComment = false
    else:
      if line[index] == '{':
        inComment = true
      elif line[index] == ';':
        break
    inc index
  false

proc parseMovetext(game: var PgnGame, movetext: string, startBoard: Board) =
  var board = startBoard
  var node = game.root
  var inVariation = false
  var pendingComments: seq[string]
  var pendingNags: seq[int]
  var skipDepth = 0
  var skipAfterError = false

  type Frame = object
    node: PgnNode
    board: Board
    inVariation: bool
    owner: PgnNode

  var stack: seq[Frame]

  for match in findAll(movetext, pgnMovetextRegex):
    let token = movetext[match.boundaries]
    let kind = movetextKind(movetext, match)
    if kind.isNone:
      continue

    if skipDepth > 0:
      case kind.get
      of mkBegin:
        inc skipDepth
      of mkEnd:
        if skipDepth > 1:
          dec skipDepth
        elif skipAfterError and stack.len == 0:
          discard
        else:
          skipDepth = 0
          if skipAfterError and stack.len > 0:
            let frame = stack.pop()
            node = frame.node
            board = frame.board
            inVariation = frame.inVariation
            pendingComments = @[]
            pendingNags = @[]
          skipAfterError = false
      of mkResult:
        if skipDepth == 1 and skipAfterError and stack.len == 0 and
            game.headers.getOrDefault("Result", "*") == "*":
          game.headers["Result"] = token
      else:
        discard
      continue

    case kind.get
    of mkComment:
      let text = commentText(token)
      if text.len > 0:
        if not inVariation and stack.len > 0:
          pendingComments.add(text)
        else:
          node.comments.add(text)
    of mkRest:
      discard
    of mkNag, mkAnnotation:
      var nag = NagNull
      if kind.get == mkAnnotation:
        nag = annotationNag(token)
      elif not parseWholeInt(token[1 .. ^1], nag):
        game.errors.add("invalid nag: " & token)
      if nag != NagNull:
        if not inVariation and stack.len > 0:
          pendingNags.add(nag)
        else:
          node.nags.incl(nag)
    of mkBegin:
      if node.parent == nil:
        continue
      var variationBoard = board
      discard variationBoard.pop()
      stack.add(Frame(node: node, board: board, inVariation: inVariation,
                      owner: node))
      node = node.parent
      board = variationBoard
      inVariation = false
      pendingComments = @[]
      pendingNags = @[]
    of mkEnd:
      if stack.len == 0:
        continue
      let frame = stack.pop()
      for comment in pendingComments:
        frame.owner.comments.add(comment)
      for nag in pendingNags:
        frame.owner.nags.incl(nag)
      pendingComments = @[]
      pendingNags = @[]
      node = frame.node
      board = frame.board
      inVariation = frame.inVariation
    of mkResult:
      if stack.len == 0:
        if game.headers.getOrDefault("Result", "*") == "*":
          game.headers["Result"] = token
      else:
        game.errors.add("result token in variation: " & token)
        skipDepth = 1
        skipAfterError = true
    of mkSan:
      let parsed = board.parseSan(token)
      if parsed.isErr:
        game.errors.add(parsed.error)
        skipDepth = 1
        skipAfterError = true
        continue
      let move = parsed.get
      node = node.addVariation(move)
      if pendingComments.len > 0:
        node.startingComments = pendingComments
        pendingComments = @[]
      if pendingNags.len > 0:
        node.startingNags = pendingNags.toHashSet
        pendingNags = @[]
      inVariation = true
      board.push(move)

proc readGames*(pgn: string): seq[PgnGame] =
  ## Reads all games from a PGN string.
  var text = pgn
  if text.startsWith("\xEF\xBB\xBF"):
    text = text[3 .. ^1]
  let lines = text.splitLines()

  var index = 0
  while index < lines.len:
    while index < lines.len and
        (isBlankLine(lines[index]) or lines[index].startsWith("%") or
         lines[index].startsWith(";")):
      inc index
    if index >= lines.len:
      break

    var game = initGame()
    var foundHeader = false
    var consecutiveBlank = 0
    while index < lines.len:
      let line = lines[index]
      if line.startsWith("%") or line.startsWith(";"):
        inc index
        continue
      if isBlankLine(line):
        if consecutiveBlank < 1:
          consecutiveBlank = 1
          inc index
          continue
        else:
          break
      if line.strip(leading = true, trailing = false).startsWith("["):
        consecutiveBlank = 0
        if parseHeaderLine(line, game.headers):
          foundHeader = true
        inc index
      else:
        break

    var movetextLines: seq[string]
    var inComment = false
    while index < lines.len:
      let line = lines[index]
      if not inComment and isBlankLine(line):
        inc index
        break
      if not inComment and (line.startsWith("%") or line.startsWith(";")):
        inc index
        continue
      movetextLines.add(line)
      discard movetextEnds(line, inComment)
      inc index

    let movetext = movetextLines.join("\n").strip()
    if not foundHeader and movetext.len == 0:
      continue

    let start = game.headers.startBoard
    if start.isErr:
      game.errors.add(start.error)
    else:
      game.parseMovetext(movetext, start.get)
    result.add(game)

func readGame*(pgn: string): Option[PgnGame] =
  ## Reads the first game from a PGN string.
  let games = readGames(pgn)
  if games.len > 0: some(games[0]) else: none(PgnGame)

type
  PgnWriteOptions* = object
    ## Options for PGN output.
    headers*: bool = true
    comments*: bool = true
    variations*: bool = true
    nags*: bool = true
    columns*: int = 80
      ## Wrap movetext at this many columns. `0` disables wrapping.

  PgnWriter = object
    lines: seq[string]
    current: string
    columns: int
    comments: bool
    variations: bool
    nags: bool
    forceNumber: bool

proc flush(w: var PgnWriter) =
  if w.current.len > 0:
    w.lines.add(w.current.strip(leading = false))
    w.current = ""

proc line(w: var PgnWriter, text = "") =
  w.flush()
  w.lines.add(text.strip(leading = false))

proc token(w: var PgnWriter, text: string) =
  if w.columns > 0 and w.columns - w.current.len < text.len:
    w.flush()
  w.current.add(text)

proc writeComments(w: var PgnWriter, comments: seq[string], depth: int) =
  if not w.comments or (not w.variations and depth > 0):
    return
  var texts: seq[string]
  for comment in comments:
    let cleaned = comment.replace("{", "").replace("}", "")
    if cleaned.len > 0:
      texts.add("{ " & cleaned & " }")
  if texts.len > 0:
    w.token(texts.join(" ") & " ")
    w.forceNumber = true

proc writeNags(w: var PgnWriter, nags: HashSet[int], depth: int) =
  if not (w.nags and w.comments) or (not w.variations and depth > 0):
    return
  var sorted: seq[int]
  for nag in nags:
    sorted.add(nag)
  sorted.sort()
  for nag in sorted:
    w.token("$" & $nag & " ")

proc writeLine(w: var PgnWriter, startBoard: Board, first: PgnNode,
               options: PgnWriteOptions, depth: int)

proc writeLine(w: var PgnWriter, startBoard: Board, first: PgnNode,
               options: PgnWriteOptions, depth: int) =
  var board = startBoard
  var node = first
  while true:
    w.writeComments(node.startingComments, depth)
    w.writeNags(node.startingNags, depth)

    if board.turn == Color.White:
      w.token($board.fullmoveNumber & ". ")
    elif w.forceNumber:
      w.token($board.fullmoveNumber & "... ")

    let move = node.move.get
    w.token(board.san(move) & " ")
    w.forceNumber = false

    let variationBoard = board
    board.push(move)
    w.writeNags(node.nags, depth)
    w.writeComments(node.comments, depth)

    if options.variations and node.parent != nil and
        node.parent.variations.len > 0 and
        node.parent.variations[0] == node:
      for index in 1 ..< node.parent.variations.len:
        w.token("( ")
        w.forceNumber = true
        w.writeLine(variationBoard, node.parent.variations[index],
                    options, depth + 1)
        w.token(") ")
        w.forceNumber = true

    if node.variations.len == 0:
      break
    node = node.variations[0]

proc writeHeader(w: var PgnWriter, key, value: string) =
  doAssert validTagName(key), "invalid pgn header tag: " & key
  doAssert '\n' notin value and '\r' notin value,
    "line break in pgn header " & key & ": " & value
  let escaped = value.replace("\\", "\\\\").replace("\"", "\\\"")
  w.line("[" & key & " \"" & escaped & "\"]")

proc toPgn*(game: PgnGame, options = PgnWriteOptions()): string =
  ## Writes a game as a PGN string.
  var w = PgnWriter(
    columns: options.columns,
    comments: options.comments,
    variations: options.variations,
    nags: options.nags)

  var foundHeaders = false
  if options.headers:
    for key in tagRoster:
      if game.headers.hasKey(key):
        w.writeHeader(key, game.headers[key])
        foundHeaders = true
    for key, value in game.headers:
      if key notin tagRoster:
        w.writeHeader(key, value)
        foundHeaders = true
    if foundHeaders:
      w.line("")

  w.writeNags(game.root.nags, 0)
  w.writeComments(game.root.comments, 0)

  if game.root.variations.len > 0:
    let start = game.headers.startBoard
    doAssert start.isOk, start.error
    w.writeLine(start.get, game.root.variations[0], options, 0)

  w.token(game.headers.getOrDefault("Result", "*") & " ")
  w.flush()
  w.lines.join("\n").strip(leading = false)

proc `$`*(game: PgnGame): string =
  ## Writes the game with default options.
  toPgn(game)
