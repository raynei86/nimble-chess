## Reading and writing Extended Position Description (EPD).
##
## An EPD is a position with operations such as `bm Nf3; id "test 1";`. Each has
## a name, called opcode, and an optional operand.

import std/[math, parseutils, strutils]
import ./[board, fen, notation]
import ./private/parsing

type
  EpdValue* = object
    ## The operand of an operation. Create it with `epdValue`, and use `case` to
    ## find out what it is, as in `case value of EpdText(text): echo text`.
    case
    of EpdEmpty:
      discard
    of EpdText:
      text: string
    of EpdInteger:
      integer: int
    of EpdDecimal:
      decimal: float
    of EpdMoves:
      moves: seq[Move]

  EpdOperations* = seq[(string, EpdValue)]
    ## Opcodes with their operands, in the order of the EPD.

func epdValue*(): EpdValue =
  ## Creates the operand of an operation that has none.
  EpdEmpty()

func epdValue*(text: string): EpdValue =
  ## Creates an operand with a text, which is written in quotes.
  EpdText(text: text)

func epdValue*(number: int): EpdValue =
  ## Creates an operand with a whole number.
  EpdInteger(integer: number)

func epdValue*(number: float): EpdValue {.
    requires: classify(number) notin {fcNan, fcInf, fcNegInf}.} =
  ## Creates an operand with a finite number.
  EpdDecimal(decimal: number)

func epdValue*(moves: openArray[Move]): EpdValue =
  ## Creates an operand with several moves.
  EpdMoves(moves: @moves)

func epdValue*(move: Move): EpdValue =
  ## Creates an operand with one move.
  epdValue([move])

func `==`*(a, b: EpdValue): bool =
  ## Tests if two operands have the same kind and value.
  result = false
  case a
  of EpdEmpty:
    case b
    of EpdEmpty: result = true
    else: discard
  of EpdText(textA):
    case b
    of EpdText(textB): result = textA == textB
    else: discard
  of EpdInteger(integerA):
    case b
    of EpdInteger(integerB): result = integerA == integerB
    else: discard
  of EpdDecimal(decimalA):
    case b
    of EpdDecimal(decimalB): result = decimalA == decimalB
    else: discard
  of EpdMoves(movesA):
    case b
    of EpdMoves(movesB): result = movesA == movesB
    else: discard

func value*(operations: EpdOperations, opcode: string): Option[EpdValue] =
  ## Gets the operand of an operation, or none if there is no such operation.
  for (other, value) in operations:
    if other == opcode:
      return some(value)
  none[EpdValue]()

func isValidOpcode(opcode: string): bool =
  opcode.len > 0 and opcode[0] in Letters and
    opcode.find(Whitespace + {';', '"'}) < 0

func haveValidOpcodes(operations: openArray[(string, EpdValue)]): bool =
  result = true
  for (opcode, value) in operations:
    if not opcode.isValidOpcode:
      return false

func quoted(text: string): string =
  result = "\""
  for c in text:
    case c
    of '\\': result.add("\\\\")
    of '"': result.add("\\\"")
    of '\t': result.add("\\t")
    of '\n': result.add("\\n")
    of '\r': result.add("\\r")
    else: result.add(c)
  result.add('"')

func sans(board: Board, opcode: string, moves: seq[Move]): seq[string] =
  ## Gets the moves of an operation in SAN.
  result = @[]
  var position = board.withoutStack
  for move in moves:
    result.add(position.san(move))
    if opcode == "pv":
      position.push(move)
    elif opcode in ["am", "bm"]:
      # Move it to its place among the others. A `func` cannot call `sort`.
      var i = result.high
      while i > 0 and result[i] < result[i - 1]:
        swap(result[i], result[i - 1])
        dec i

func epd*(board: Board, operations: openArray[(string, EpdValue)],
          enPassant = EnPassantMode.Legal): string {.
    requires: operations.haveValidOpcodes.} =
  ## Gets the position as an EPD with operations, such as
  ## `{"bm": epdValue(move), "id": epdValue("test 1")}`.
  ##
  ## An opcode starts with a letter, and contains no spaces, quotes or
  ## semicolons. The moves of `pv` follow each other. All others must be
  ## possible in the position, and those of `am` and `bm` are sorted.
  result = board.epd(enPassant)
  for (opcode, value) in operations:
    result.add(' ')
    result.add(opcode)
    case value
    of EpdEmpty:
      discard
    of EpdText(text):
      result.add(' ')
      result.add(text.quoted)
    of EpdInteger(number):
      result.add(' ')
      result.add($number)
    of EpdDecimal(number):
      result.add(' ')
      result.add($number)
    of EpdMoves(moves):
      for san in board.sans(opcode, moves):
        result.add(' ')
        result.add(san)
    result.add(';')

func parseText(epd: string, i: var int): string =
  ## Reads a text up to its closing quote, and moves `i` behind it.
  result = ""
  while i < epd.len and epd[i] != '"':
    if epd[i] == '\\':
      inc i
      if i == epd.len:
        break
      case epd[i]
      of 't': result.add('\t')
      of 'n': result.add('\n')
      of 'r': result.add('\r')
      else: result.add(epd[i])
    else:
      result.add(epd[i])
    inc i
  inc i

func parseNumber(text: string): Option[EpdValue] =
  let integer = parseInteger(text)
  if integer.isSome:
    return some(epdValue(integer.get))
  if text.find({'.', 'e', 'E'}) < 0 or '_' in text:
    return none[EpdValue]()

  var decimal = 0.0
  if parseFloat(text, decimal) != text.len or
      classify(decimal) in {fcNan, fcInf, fcNegInf}:
    return none[EpdValue]()
  some(epdValue(decimal))

func parseMoves(board: Board, opcode, text: string): Result[EpdValue, string] =
  var position = board.withoutStack
  var moves: seq[Move] = @[]
  for san in text.splitWhitespace():
    let move = ? position.parseSan(san)
    moves.add(move)
    if opcode == "pv":
      position.push(move)
  return ok(epdValue(moves))

func parseValue(board: Board, opcode, text: string): Result[EpdValue, string] =
  ## Reads an operand that is not in quotes.
  let hasMoves = opcode in ["am", "bm", "pv"]
  if text.len == 0 and not hasMoves:
    return ok(epdValue())
  if hasMoves or text.startsWith("--") or
      text[0] notin {'+', '-', '.', '0'..'9'}:
    return parseMoves(board, opcode, text)

  let number = parseNumber(text)
  if number.isNone:
    return err("invalid number for epd operation " & opcode & ": " & text)
  return ok(number.get)

func parseOperations(board: Board, epd: string): Result[EpdOperations, string] =
  var operations: EpdOperations = @[]
  var i = 0
  while true:
    while i < epd.len and epd[i] in Whitespace + {';'}:
      inc i
    if i >= epd.len:
      return ok(operations)

    var opcode = ""
    i += parseUntil(epd, opcode, Whitespace + {';'}, i)
    if opcode == "-":
      # Some programs write too many dashes after the position.
      continue
    if not opcode.isValidOpcode:
      return err("invalid epd opcode: " & opcode)

    while i < epd.len and epd[i] in Whitespace:
      inc i
    var value = epdValue()
    if i < epd.len and epd[i] == '"':
      inc i
      value = epdValue(parseText(epd, i))
    else:
      var text = ""
      if i < epd.len:
        i += parseUntil(epd, text, {';'}, i)
      value = ? parseValue(board, opcode, text.strip())

    var isNew = true
    for operation in mitems(operations):
      if operation[0] == opcode:
        operation[1] = value
        isNew = false
    if isNew:
      operations.add((opcode, value))

func fromEpd*(_: typedesc[Board], epd: string): Result[
    tuple[board: Board, operations: EpdOperations], string] =
  ## Creates a board from an EPD, and gets the operations.
  ##
  ## The operations `hmvc` and `fmvn` set the move counters. If an opcode is
  ## repeated, its last operand counts.
  let parts = epd.strip(chars = Whitespace + {';'}).splitWhitespace(4)
  let fields = min(parts.len, 4)
  var board = ? Board.fromFen(parts[0 ..< fields].join(" "))
  var operations: EpdOperations = @[]
  if parts.len > fields:
    operations = ? parseOperations(board, parts[fields])

  for (opcode, value) in operations:
    if opcode in ["hmvc", "fmvn"]:
      var count = -1
      case value
      of EpdInteger(number): count = number
      else: discard
      if count < 0:
        return err("expected a count for epd operation " & opcode)
      if opcode == "hmvc":
        board.halfmoveClock = count
      else:
        board.fullmoveNumber = max(count, 1)
  return ok((board: board, operations: operations))
