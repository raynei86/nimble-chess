## A board holding the positions of pieces, without game state or rules.

import std/[options, result, strutils]
import ./[piece, bitboard]
export piece, bitboard, result

const startingBoardFen* = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR"
  ## The board part of the FEN for the standard starting position.

type
  BaseBoard* = object
    ## The positions of the pieces on a chess board.
    ##
    ## The default value of a `BaseBoard` is an empty board. Change it with
    ## `setPieceAt` and `removePieceAt`, which keep the bitboards consistent.
    byType*: array[PieceType, Bitboard]
      ## The pieces of each type, of both colors.
    byColor*: array[Color, Bitboard]
      ## The pieces of each color.
    occupied*: Bitboard
      ## All pieces.

# Shorthands for reading. To replace a bitboard, assign to `byType` instead.

template pawns*(board: BaseBoard): Bitboard = board.byType[Pawn]
template knights*(board: BaseBoard): Bitboard = board.byType[Knight]
template bishops*(board: BaseBoard): Bitboard = board.byType[Bishop]
template rooks*(board: BaseBoard): Bitboard = board.byType[Rook]
template queens*(board: BaseBoard): Bitboard = board.byType[Queen]
template kings*(board: BaseBoard): Bitboard = board.byType[King]

func initBaseBoard*(): BaseBoard =
  ## Creates a board with the pieces in the standard starting position.
  result = BaseBoard()
  result.byType[Pawn] = bbRank2 or bbRank7
  result.byType[Knight] = bbB1 or bbG1 or bbB8 or bbG8
  result.byType[Bishop] = bbC1 or bbF1 or bbC8 or bbF8
  result.byType[Rook] = bbCorners
  result.byType[Queen] = bbD1 or bbD8
  result.byType[King] = bbE1 or bbE8
  result.byColor[White] = bbRank1 or bbRank2
  result.byColor[Black] = bbRank7 or bbRank8
  result.occupied = result.byColor[White] or result.byColor[Black]

func pieceCount*(board: BaseBoard): int =
  ## Gets the number of pieces on the board.
  board.occupied.len

func pieces*(board: BaseBoard, pieceType: PieceType, color: Color): Bitboard =
  ## Gets the pieces of a type and color.
  board.byType[pieceType] and board.byColor[color]

func pieceTypeAt*(board: BaseBoard, square: Square): Option[PieceType] =
  ## Gets the type of the piece on a square.
  if square in board.occupied:
    for pieceType in PieceType:
      if square in board.byType[pieceType]:
        return some(pieceType)

  none[PieceType]()

func colorAt*(board: BaseBoard, square: Square): Option[Color] =
  ## Gets the color of the piece on a square.
  if square in board.byColor[White]:
    some(White)
  elif square in board.byColor[Black]:
    some(Black)
  else:
    none[Color]()

func pieceAt*(board: BaseBoard, square: Square): Option[Piece] =
  ## Gets the piece on a square.
  let pieceType = board.pieceTypeAt(square)
  if pieceType.isNone:
    return none[Piece]()

  let color = if square in board.byColor[White]: White else: Black
  some(Piece(pieceType: pieceType.get, color: color))

func king*(board: BaseBoard, color: Color): Option[Square] =
  ## Finds the king of a color, if there is exactly one.
  let kings = board.pieces(King, color)
  if kings.len == 1:
    some(kings.lsb)
  else:
    none[Square]()

func attacks*(board: BaseBoard, square: Square): Bitboard =
  ## Gets the squares attacked by the piece on a square.
  let piece = board.pieceAt(square)
  if piece.isNone:
    return bbEmpty

  case piece.get.pieceType
  of Pawn:
    bbPawnAttacks[piece.get.color][square]
  of Knight:
    bbKnightAttacks[square]
  of Bishop:
    diagonalAttacks(square, board.occupied)
  of Rook:
    rankAttacks(square, board.occupied) or fileAttacks(square, board.occupied)
  of Queen:
    diagonalAttacks(square, board.occupied) or
      rankAttacks(square, board.occupied) or
      fileAttacks(square, board.occupied)
  of King:
    bbKingAttacks[square]

func attackers*(board: BaseBoard, color: Color, square: Square,
                occupied: Bitboard): Bitboard =
  ## Gets the pieces of a color that attack a square, considering only the
  ## given squares as blockers.
  let straightAttacks =
    rankAttacks(square, occupied) or fileAttacks(square, occupied)

  let attackers =
    (bbPawnAttacks[opponent(color)][square] and board.pawns) or
    (bbKnightAttacks[square] and board.knights) or
    (diagonalAttacks(square, occupied) and (board.bishops or board.queens)) or
    (straightAttacks and (board.rooks or board.queens)) or
    (bbKingAttacks[square] and board.kings)
  attackers and board.byColor[color]

func attackers*(board: BaseBoard, color: Color, square: Square): Bitboard =
  ## Gets the pieces of a color that attack a square.
  board.attackers(color, square, board.occupied)

func isAttackedBy*(board: BaseBoard, color: Color, square: Square,
                   occupied: Bitboard): bool =
  ## Tests if a color attacks a square, considering only the given squares as
  ## blockers.
  board.attackers(color, square, occupied) != bbEmpty

func isAttackedBy*(board: BaseBoard, color: Color, square: Square): bool =
  ## Tests if a color attacks a square.
  board.isAttackedBy(color, square, board.occupied)

func pin(board: BaseBoard, color: Color, square, king: Square): Bitboard =
  let line = ray(king, square)
  if line == bbEmpty:
    return bbAll

  let isStraight = king.file == square.file or king.rank == square.rank
  let sliders = board.queens or (if isStraight: board.rooks else: board.bishops)
  for sniper in line and sliders and board.byColor[opponent(color)]:
    # The square counts as occupied, so that empty squares can be tested too.
    let blockers = board.occupied or bbSquares[square]
    if (between(sniper, king) and blockers) == bbSquares[square]:
      return line

  bbAll

func pin*(board: BaseBoard, color: Color, square: Square): Bitboard =
  ## Gets the line on which a square is pinned to the king of a color.
  ##
  ## Returns all squares if the square is not pinned.
  result = bbAll
  for king in board.pieces(King, color):
    result = result and board.pin(color, square, king)

func isPinned*(board: BaseBoard, color: Color, square: Square): bool =
  ## Tests if a square is pinned to the king of a color.
  board.pin(color, square) != bbAll

func removePieceAt*(board: var BaseBoard,
                    square: Square): Option[Piece] {.discardable.} =
  ## Removes the piece from a square and returns it.
  result = board.pieceAt(square)
  if result.isSome:
    board.byType[result.get.pieceType].excl(square)
    board.byColor[result.get.color].excl(square)
    board.occupied.excl(square)

func setPieceAt*(board: var BaseBoard, square: Square, piece: Piece) =
  ## Puts a piece on a square, replacing any existing piece.
  board.removePieceAt(square)

  board.byType[piece.pieceType].incl(square)
  board.byColor[piece.color].incl(square)
  board.occupied.incl(square)

iterator pieceMap*(board: BaseBoard, mask = bbAll): (Square, Piece) =
  ## Yields the pieces in a mask with their squares, from highest to lowest.
  for square in itemsReversed(board.occupied and mask):
    yield (square, board.pieceAt(square).get)

func setPieceMap*(board: var BaseBoard, pieces: openArray[(Square, Piece)]) =
  ## Replaces all pieces on the board with the given ones.
  board = BaseBoard()
  for (square, piece) in pieces:
    board.setPieceAt(square, piece)

func boardFen*(board: BaseBoard): string =
  ## Gets the board part of a FEN.
  result = ""
  var emptySquares = 0
  for square in squaresMirrored:
    let piece = board.pieceAt(square)
    if piece.isNone:
      inc emptySquares

    if emptySquares > 0 and (piece.isSome or square.file == FileH):
      result.add($emptySquares)
      emptySquares = 0

    if piece.isSome:
      result.add(piece.get.symbol)

    if square.file == FileH and square != Square.H1:
      result.add('/')

func fromBoardFen*(_: typedesc[BaseBoard],
                   fen: string): Result[BaseBoard, string] =
  ## Creates a board from the board part of a FEN.
  let fen = fen.strip()
  if ' ' in fen:
    return err("expected position part of fen, got multiple parts: " & fen)

  let rows = fen.split('/')
  if rows.len != 8:
    return err("expected 8 rows in position part of fen: " & fen)

  var board = BaseBoard()
  for i in 0 ..< 8:
    let rank = RankIndex.fromIndex(7 - i)
    var file = 0
    var previous = '/'

    for c in rows[i]:
      let piece = Piece.fromSymbol(c)
      if piece.isSome:
        # A row that is too long is reported once it has been read.
        if file < 8:
          board.setPieceAt(square(FileIndex.fromIndex(file), rank), piece.get)
        inc file
      elif c in {'1'..'8'}:
        if previous in {'1'..'8'}:
          return err("two subsequent digits in position part of fen: " & fen)
        file += ord(c) - ord('0')
      else:
        return err("invalid character in position part of fen: " & fen)
      previous = c

    if file != 8:
      return err("expected 8 columns per row in position part of fen: " & fen)

  return ok(board)

func `$`*(board: BaseBoard): string =
  ## Renders the board with piece symbols.
  result = ""
  for square in squaresMirrored:
    let piece = board.pieceAt(square)
    result.add(if piece.isSome: piece.get.symbol else: '.')

    if square.file != FileH:
      result.add(' ')
    elif square != Square.H1:
      result.add('\n')

func unicode*(board: BaseBoard, invertColor = false, borders = false,
              emptySquare = "⭘", orientation = White): string =
  ## Renders the board with Unicode pieces.
  ##
  ## If `invertColor` is true, the colors of the pieces are inverted.
  ## If `borders` is true, a border with coordinates is drawn.
  ## The `orientation` determines which side is at the bottom of the board.
  const border = "  -----------------\n"

  result = ""
  for position in squaresMirrored:
    let square = if orientation == White: position else: rotate180(position)

    if borders and position.file == FileA:
      result.add(border)
      result.add(square.rank.name)
      result.add(' ')

    if borders:
      result.add('|')
    elif position.file != FileA:
      result.add(' ')

    let piece = board.pieceAt(square)
    result.add(
      if piece.isSome: piece.get.unicodeSymbol(invertColor) else: emptySquare)

    if borders and position.file == FileH:
      result.add("|\n")
    elif position.file == FileH and position != Square.H1:
      result.add('\n')

  if borders:
    result.add(border)
    result.add(
      if orientation == White: "   a b c d e f g h" else: "   h g f e d c b a")

func transform*(board: BaseBoard,
                apply: proc (bb: Bitboard): Bitboard {.nimcall, noSideEffect.}
               ): BaseBoard =
  ## Applies a transformation such as `flipVertical` to every bitboard.
  result = BaseBoard()
  for pieceType in PieceType:
    result.byType[pieceType] = apply(board.byType[pieceType])
  for color in Color:
    result.byColor[color] = apply(board.byColor[color])
  result.occupied = apply(board.occupied)

func mirror*(board: BaseBoard): BaseBoard =
  ## Flips the board vertically and swaps the colors of the pieces.
  ##
  ## The position is equivalent for the other color.
  let flipped = board.transform(flipVertical)
  result = flipped
  result.byColor[White] = flipped.byColor[Black]
  result.byColor[Black] = flipped.byColor[White]
