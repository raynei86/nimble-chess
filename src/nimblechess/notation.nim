## Reading and writing moves in the context of a position.
##
## Moves can be read in the notation of UCI (`g1f3`) and in standard algebraic
## notation (`Nf3`). They can also be written in long algebraic notation
## (`Ng1-f3`). Use `move.uci` to write a move for UCI.

import std/strutils
import ./[board, fen]

func parseUci*(board: Board, uci: string): Result[Move, string] =
  ## Reads a legal move or a null move in UCI notation.
  let move = Move.fromUci(uci)
  if move.isNone:
    return err("invalid uci: " & uci)
  if not move.get.isNull and not board.isLegal(move.get):
    return err("illegal uci: " & uci & " in " & board.fen)
  return ok(move.get)

func pushUci*(board: var Board, uci: string): Result[Move, string] =
  ## Reads a move in UCI notation, makes it and returns it.
  ##
  ## An error leaves the board unchanged.
  let move = ? board.parseUci(uci)
  board.push(move)
  return ok(move)

func origin(board: Board, move: Move, pieceType: PieceType): string =
  ## Gets the part of the square of origin that SAN needs, so that the move
  ## cannot be confused with another legal move.
  let fromSquare = move.fromSquare
  if pieceType == Pawn:
    return if board.isCapture(move): $fromSquare.file.name else: ""

  var others = bbEmpty
  let fromMask = board.pieces(pieceType, board.turn) and
    not bbSquares[fromSquare]
  for other in board.legalMoves(fromMask, bbSquares[move.toSquare]):
    others = others or bbSquares[other.fromSquare]

  let sameFile = (others and bbFiles[fromSquare.file]) != bbEmpty
  let sameRank = (others and bbRanks[fromSquare.rank]) != bbEmpty
  result = ""
  if others != bbEmpty and (sameRank or not sameFile):
    result.add(fromSquare.file.name)
  if sameFile:
    result.add(fromSquare.rank.name)

func algebraic(board: Board, move: Move, long: bool): string {.
    requires: move.isNull or move.fromSquare in board.occupied.} =
  if move.isNull:
    return "--"

  if board.isKingsideCastling(move):
    result = "O-O"
  elif board.isQueensideCastling(move):
    result = "O-O-O"
  else:
    result = ""
    let pieceType = board.pieceTypeAt(move.fromSquare).get
    if pieceType != Pawn:
      result.add(pieceType.symbol.toUpperAscii)
    result.add(
      if long: move.fromSquare.name else: board.origin(move, pieceType))
    if board.isCapture(move):
      result.add('x')
    elif long:
      result.add('-')
    result.add(move.toSquare.name)
    if move.promotion.isSome:
      result.add('=')
      result.add(move.promotion.get.symbol.toUpperAscii)

  var after = board.withoutStack
  after.push(move)
  if after.isCheckmate:
    result.add('#')
  elif after.isCheck:
    result.add('+')

func san*(board: Board, move: Move): string {.
    requires: move.isNull or move.fromSquare in board.occupied.} =
  ## Gets a pseudo-legal move or a null move in standard algebraic notation,
  ## such as `Nf3`.
  board.algebraic(move, long = false)

func lan*(board: Board, move: Move): string {.
    requires: move.isNull or move.fromSquare in board.occupied.} =
  ## Gets a pseudo-legal move or a null move in long algebraic notation, such as
  ## `Ng1-f3`.
  board.algebraic(move, long = true)

type
  SanParts = object
    ## The parts of a move in SAN, except for castling.
    pieceType: Option[PieceType]
    fromFile: Option[FileIndex]
    fromRank: Option[RankIndex]
    toSquare: Square
    promotion: Option[PieceType]

func splitSan(san: string): Option[SanParts] =
  ## Splits a move in SAN without a sign for check into its parts.
  ##
  ## This starts at the end, because only the target square is always there.
  var parts = SanParts()
  var stop = san.len
  if stop > 0 and san[stop - 1].toUpperAscii in {'N', 'B', 'R', 'Q'}:
    parts.promotion = PieceType.fromSymbol(san[stop - 1])
    dec stop
    if stop > 0 and san[stop - 1] == '=':
      dec stop

  if stop < 2:
    return none[SanParts]()
  let toSquare = Square.fromName(san[stop - 2 ..< stop])
  if toSquare.isNone:
    return none[SanParts]()
  parts.toSquare = toSquare.get
  stop -= 2

  if stop > 0 and san[stop - 1] in {'x', '-'}:
    dec stop
  if stop > 0:
    parts.fromRank = RankIndex.fromName(san[stop - 1])
    if parts.fromRank.isSome:
      dec stop
  if stop > 0:
    parts.fromFile = FileIndex.fromName(san[stop - 1])
    if parts.fromFile.isSome:
      dec stop
  if stop > 0 and san[stop - 1] in {'N', 'B', 'R', 'Q', 'K'}:
    parts.pieceType = PieceType.fromSymbol(san[stop - 1])
    dec stop

  if stop == 0: some(parts) else: none[SanParts]()

func parseSan*(board: Board, san: string): Result[Move, string] =
  ## Reads a legal move or a null move in standard algebraic notation.
  ##
  ## This also accepts long algebraic notation and UCI. Signs for captures,
  ## check and checkmate are optional, and are not compared with the position.
  if san in ["--", "Z0", "0000", "@@@@"]:
    return ok(Move.null)

  var text = san
  if text.endsWith('+') or text.endsWith('#'):
    text.setLen(text.len - 1)

  let isKingside = text == "O-O" or text == "0-0"
  if isKingside or text == "O-O-O" or text == "0-0-0":
    for move in board.castlingMoves:
      if board.isKingsideCastling(move) == isKingside:
        return ok(move)
    return err("illegal san: " & san & " in " & board.fen)

  let split = splitSan(text)
  if split.isNone:
    return err("invalid san: " & san)
  let parts = split.get

  var fromMask = bbAll
  if parts.fromFile.isSome:
    fromMask = fromMask and bbFiles[parts.fromFile.get]
  if parts.fromRank.isSome:
    fromMask = fromMask and bbRanks[parts.fromRank.get]
  if parts.pieceType.isSome:
    fromMask = fromMask and board.pieces(parts.pieceType.get, board.turn)
  elif parts.fromFile.isNone:
    # A pawn that captures needs its file.
    fromMask = fromMask and board.pawns and bbFiles[parts.toSquare.file]
  elif parts.fromRank.isNone:
    fromMask = fromMask and board.pawns

  var found = none[Move]()
  var needsPromotion = false
  for move in board.legalMoves(fromMask, bbSquares[parts.toSquare]):
    if parts.pieceType.isSome and board.isCastling(move):
      continue
    if move.promotion != parts.promotion:
      needsPromotion = parts.promotion.isNone
      continue
    if found.isSome:
      return err("ambiguous san: " & san & " in " & board.fen)
    found = some(move)

  if needsPromotion:
    return err("missing promotion in san: " & san & " in " & board.fen)
  if found.isNone:
    return err("illegal san: " & san & " in " & board.fen)
  return ok(found.get)

func pushSan*(board: var Board, san: string): Result[Move, string] =
  ## Reads a move in standard algebraic notation, makes it and returns it.
  ##
  ## An error leaves the board unchanged.
  let move = ? board.parseSan(san)
  board.push(move)
  return ok(move)

func variationSan*(board: Board,
                   moves: openArray[Move]): Result[string, string] =
  ## Gets a sequence of legal moves in standard algebraic notation with move
  ## numbers, such as `1. e4 e5 2. Nf3`.
  var position = board.withoutStack
  var text = ""
  for move in moves:
    if not position.isLegal(move):
      return err("illegal move " & move.uci & " in " & position.fen)

    if text.len > 0:
      text.add(' ')
    if position.turn == White:
      text.add($position.fullmoveNumber & ". ")
    elif text.len == 0:
      text.add($position.fullmoveNumber & "... ")
    text.add(position.san(move))
    position.push(move)
  return ok(text)
