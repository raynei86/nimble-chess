## A board holding the positions of pieces, without game state or rules.

import std/[bitops, options, strutils]
import results
import ./piece
import ./bitboard
import ./squareset
export piece, bitboard, squareset, results

const startingBoardFen* = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR"
  ## The board part of the FEN for the standard starting position.

type
  BaseBoard* = object
    ## The positions of the pieces on a chess board.
    ##
    ## The default value of a `BaseBoard` is an empty board.
    pawns*: Bitboard
    knights*: Bitboard
    bishops*: Bitboard
    rooks*: Bitboard
    queens*: Bitboard
    kings*: Bitboard
    occupiedCo*: array[Color, Bitboard]
    occupied*: Bitboard
    promoted*: Bitboard

func initBaseBoard*(): BaseBoard =
  ## Creates a board with the pieces in the standard starting position.
  result.pawns = bbRank2 or bbRank7
  result.knights = bbB1 or bbG1 or bbB8 or bbG8
  result.bishops = bbC1 or bbF1 or bbC8 or bbF8
  result.rooks = bbCorners
  result.queens = bbD1 or bbD8
  result.kings = bbE1 or bbE8
  result.occupiedCo[Color.White] = bbRank1 or bbRank2
  result.occupiedCo[Color.Black] = bbRank7 or bbRank8
  result.occupied = bbRank1 or bbRank2 or bbRank7 or bbRank8

func resetBoard*(board: var BaseBoard) =
  ## Puts the pieces back in the standard starting position.
  board = initBaseBoard()

func clearBoard*(board: var BaseBoard) =
  ## Removes all pieces from the board.
  board = BaseBoard()

func pieceCount*(board: BaseBoard): int =
  ## Gets the number of pieces on the board.
  popcount(board.occupied)

func piecesMask*(board: BaseBoard, pieceType: PieceType, color: Color): Bitboard =
  ## Gets a bitboard of the pieces of the given type and color.
  let byType = case pieceType
    of PieceType.Pawn: board.pawns
    of PieceType.Knight: board.knights
    of PieceType.Bishop: board.bishops
    of PieceType.Rook: board.rooks
    of PieceType.Queen: board.queens
    of PieceType.King: board.kings
  byType and board.occupiedCo[color]

func pieces*(board: BaseBoard, pieceType: PieceType, color: Color): SquareSet =
  ## Gets the set of squares with pieces of the given type and color.
  SquareSet(piecesMask(board, pieceType, color))

func pieceTypeAt*(board: BaseBoard, square: Square): Option[PieceType] =
  ## Gets the type of the piece on a square.
  let mask = bbSquares[square]

  if (board.occupied and mask) == 0:
    return none(PieceType)
  elif (board.pawns and mask) != 0:
    return some(PieceType.Pawn)
  elif (board.knights and mask) != 0:
    return some(PieceType.Knight)
  elif (board.bishops and mask) != 0:
    return some(PieceType.Bishop)
  elif (board.rooks and mask) != 0:
    return some(PieceType.Rook)
  elif (board.queens and mask) != 0:
    return some(PieceType.Queen)
  else:
    return some(PieceType.King)

func colorAt*(board: BaseBoard, square: Square): Option[Color] =
  ## Gets the color of the piece on a square.
  let mask = bbSquares[square]
  if (board.occupiedCo[Color.White] and mask) != 0:
    some(Color.White)
  elif (board.occupiedCo[Color.Black] and mask) != 0:
    some(Color.Black)
  else:
    none(Color)

func pieceAt*(board: BaseBoard, square: Square): Option[Piece] =
  ## Gets the piece on a square.
  let pieceType = pieceTypeAt(board, square)
  if pieceType.isSome:
    let color =
      if (board.occupiedCo[Color.White] and bbSquares[square]) != 0:
        Color.White
      else:
        Color.Black
    some(Piece(pieceType: pieceType.get, color: color))
  else:
    none(Piece)

func king*(board: BaseBoard, color: Color): Option[Square] =
  ## Finds the square of the unique king of a color, if there is exactly one.
  let mask = board.occupiedCo[color] and board.kings
  if popcount(mask) == 1:
    msb(mask)
  else:
    none(Square)

func attacksMask*(board: BaseBoard, square: Square): Bitboard =
  ## Gets a bitboard of the squares attacked from the given square.
  let mask = bbSquares[square]

  if (mask and board.pawns) != 0:
    let color =
      if (mask and board.occupiedCo[Color.White]) != 0: Color.White
      else: Color.Black
    return bbPawnAttacks[color][square]
  elif (mask and board.knights) != 0:
    return bbKnightAttacks[square]
  elif (mask and board.kings) != 0:
    return bbKingAttacks[square]

  if (mask and board.bishops) != 0 or (mask and board.queens) != 0:
    result = diagonalAttacks(square, board.occupied)
  if (mask and board.rooks) != 0 or (mask and board.queens) != 0:
    result = result or rankAttacks(square, board.occupied) or
      fileAttacks(square, board.occupied)

func attacks*(board: BaseBoard, square: Square): SquareSet =
  ## Gets the set of squares attacked from the given square.
  SquareSet(attacksMask(board, square))

func attackersMask*(board: BaseBoard, color: Color, square: Square,
                    occupied: Bitboard): Bitboard =
  ## Gets a bitboard of the pieces of the given color attacking a square,
  ## considering only the given squares as blockers.
  let queensAndRooks = board.queens or board.rooks
  let queensAndBishops = board.queens or board.bishops

  result = (bbKingAttacks[square] and board.kings) or
    (bbKnightAttacks[square] and board.knights) or
    (rankAttacks(square, occupied) and queensAndRooks) or
    (fileAttacks(square, occupied) and queensAndRooks) or
    (diagonalAttacks(square, occupied) and queensAndBishops) or
    (bbPawnAttacks[opponent(color)][square] and board.pawns)
  result = result and board.occupiedCo[color]

func attackersMask*(board: BaseBoard, color: Color, square: Square): Bitboard =
  ## Gets a bitboard of the pieces of the given color attacking a square.
  attackersMask(board, color, square, board.occupied)

func attackers*(board: BaseBoard, color: Color, square: Square): SquareSet =
  ## Gets the set of pieces of the given color attacking a square.
  SquareSet(attackersMask(board, color, square))

func attackers*(board: BaseBoard, color: Color, square: Square,
                occupied: Bitboard): SquareSet =
  ## Gets the set of pieces of the given color attacking a square,
  ## considering only the given squares as blockers.
  SquareSet(attackersMask(board, color, square, occupied))

func isAttackedBy*(board: BaseBoard, color: Color, square: Square): bool =
  ## Checks if the given side attacks the given square.
  attackersMask(board, color, square) != bbEmpty

func isAttackedBy*(board: BaseBoard, color: Color, square: Square,
                   occupied: Bitboard): bool =
  ## Checks if the given side attacks the given square, considering only the
  ## given squares as blockers.
  attackersMask(board, color, square, occupied) != bbEmpty

func pinMask(board: BaseBoard, color: Color, square: Square,
             king: Square): Bitboard =
  let squareMask = bbSquares[square]
  let snipers = board.occupiedCo[opponent(color)]

  for (rayMask, sliders) in [
    (fileAttacks(king, bbEmpty), board.rooks or board.queens),
    (rankAttacks(king, bbEmpty), board.rooks or board.queens),
    (diagonalAttacks(king, bbEmpty), board.bishops or board.queens),
  ]:
    if (rayMask and squareMask) == 0:
      continue
    for sniper in scanReversed(rayMask and sliders and snipers):
      if (between(sniper, king) and (board.occupied or squareMask)) == squareMask:
        return ray(king, sniper)
    break

  bbAll

func pinMask*(board: BaseBoard, color: Color, square: Square): Bitboard =
  ## Gets a bitboard mask of the absolute pin of the given square to the king
  ## of the given color. If the square is not pinned, all squares are set.
  result = bbAll
  for king in scanReversed(board.occupiedCo[color] and board.kings):
    result = result and pinMask(board, color, square, king)

func pin*(board: BaseBoard, color: Color, square: Square): SquareSet =
  ## Gets the set of squares of the absolute pin of the given square to the
  ## king of the given color. If the square is not pinned, all squares are
  ## returned.
  SquareSet(pinMask(board, color, square))

func isPinned*(board: BaseBoard, color: Color, square: Square): bool =
  ## Checks if the given square is pinned to the king of the given color.
  pinMask(board, color, square) != bbAll

func removePieceAt*(board: var BaseBoard, square: Square): Option[Piece] =
  ## Removes the piece from a square, returning the removed piece.
  result = pieceAt(board, square)
  if result.isSome:
    let mask = bbSquares[square]
    case result.get.pieceType
    of PieceType.Pawn: board.pawns = board.pawns and not mask
    of PieceType.Knight: board.knights = board.knights and not mask
    of PieceType.Bishop: board.bishops = board.bishops and not mask
    of PieceType.Rook: board.rooks = board.rooks and not mask
    of PieceType.Queen: board.queens = board.queens and not mask
    of PieceType.King: board.kings = board.kings and not mask
    board.occupied = board.occupied and not mask
    board.occupiedCo[Color.White] = board.occupiedCo[Color.White] and not mask
    board.occupiedCo[Color.Black] = board.occupiedCo[Color.Black] and not mask
    board.promoted = board.promoted and not mask

func setPieceAt*(board: var BaseBoard, square: Square, piece: Piece,
                 promoted = false) =
  ## Puts a piece on a square, replacing any existing piece.
  discard removePieceAt(board, square)

  let mask = bbSquares[square]
  case piece.pieceType
  of PieceType.Pawn: board.pawns = board.pawns or mask
  of PieceType.Knight: board.knights = board.knights or mask
  of PieceType.Bishop: board.bishops = board.bishops or mask
  of PieceType.Rook: board.rooks = board.rooks or mask
  of PieceType.Queen: board.queens = board.queens or mask
  of PieceType.King: board.kings = board.kings or mask
  board.occupied = board.occupied or mask
  board.occupiedCo[piece.color] = board.occupiedCo[piece.color] or mask
  if promoted:
    board.promoted = board.promoted or mask

func boardFen*(board: BaseBoard, promoted = false): string =
  ## Gets the board part of a FEN.
  ##
  ## If `promoted` is true, promoted pieces are marked with `~`.
  var parts: seq[string]
  var empty = 0
  let promotedMask = if promoted: board.promoted else: bbEmpty

  for square in squaresMirrored:
    let mask = bbSquares[square]
    let pieceType = pieceTypeAt(board, square)

    if pieceType.isNone:
      inc empty
    else:
      if empty > 0:
        parts.add($empty)
        empty = 0

      let symbol = pieceSymbol(pieceType.get)
      parts.add(
        if (board.occupiedCo[Color.White] and mask) != 0:
          symbol.toUpperAscii()
        else:
          symbol)

      if (mask and promotedMask) != 0:
        parts.add("~")

    if (mask and bbFileH) != 0:
      if empty > 0:
        parts.add($empty)
        empty = 0
      if square != Square.H1:
        parts.add("/")

  parts.join()

func setBoardFen*(board: var BaseBoard, fen: string): Result[void, string] =
  ## Parses the board part of a FEN and puts the pieces on the board.
  let fen = fen.strip()

  if ' ' in fen:
    return err("expected position part of fen, got multiple parts: " & fen)

  let rows = fen.split('/')
  if rows.len != 8:
    return err("expected 8 rows in position part of fen: " & fen)

  for row in rows:
    var fieldSum = 0
    var previousWasDigit = false
    var previousWasPiece = false

    for c in row:
      if c in '1'..'8':
        if previousWasDigit:
          return err("two subsequent digits in position part of fen: " & fen)
        fieldSum += ord(c) - ord('0')
        previousWasDigit = true
        previousWasPiece = false
      elif c == '~':
        if not previousWasPiece:
          return err("'~' not after piece in position part of fen: " & fen)
        previousWasDigit = false
        previousWasPiece = false
      elif Piece.fromSymbol($c).isSome:
        inc fieldSum
        previousWasDigit = false
        previousWasPiece = true
      else:
        return err("invalid character in position part of fen: " & fen)

    if fieldSum != 8:
      return err("expected 8 columns per row in position part of fen: " & fen)

  clearBoard(board)

  var squareIndex = 0
  for c in fen:
    if c in '1'..'8':
      squareIndex += ord(c) - ord('0')
    elif Piece.fromSymbol($c).isSome:
      let piece = Piece.fromSymbol($c).get
      setPieceAt(board, squaresMirrored[Square(squareIndex)], piece)
      inc squareIndex
    elif c == '~':
      board.promoted = board.promoted or
        bbSquares[squaresMirrored[Square(squareIndex - 1)]]

  ok()

func fromBoardFen*(_: typedesc[BaseBoard],
                   boardFen: string): Result[BaseBoard, string] =
  ## Creates a board from the board part of a FEN.
  var board = BaseBoard()
  ? setBoardFen(board, boardFen)
  ok(board)

iterator pieceMap*(board: BaseBoard, mask: Bitboard = bbAll):
    tuple[square: Square, piece: Piece] =
  ## Yields the pieces on the board with their squares, from highest to lowest.
  for square in scanReversed(board.occupied and mask):
    yield (square, pieceAt(board, square).get)

func setPieceMap*(board: var BaseBoard, pieces: openArray[(Square, Piece)]) =
  ## Replaces all pieces on the board with the given square and piece pairs.
  clearBoard(board)
  for (square, piece) in pieces:
    setPieceAt(board, square, piece)

func fileMask(file: int): Bitboard =
  bbFiles[FileIndex(file)]

func setChess960Pos*(board: var BaseBoard, scharnagl: int) =
  ## Puts the pieces of a Chess960 starting position on the board, given its
  ## index between 0 and 959.
  doAssert scharnagl in 0..959,
    "chess960 position index not 0 <= " & $scharnagl & " <= 959"

  # See http://www.russellcottrell.com/Chess/Chess960.htm for a
  # description of the algorithm.
  var n = scharnagl div 4
  let bw = scharnagl mod 4
  let bb = n mod 4
  n = n div 4
  let q = n mod 6
  n = n div 6

  var n1 = 3
  var n2 = 0
  for candidate in 0..3:
    n2 = n + (3 - candidate) * (4 - candidate) div 2 - 5
    n1 = candidate
    if candidate < n2 and n2 >= 1 and n2 <= 4:
      break

  # Bishops.
  let bwFile = bw * 2 + 1
  let bbFile = bb * 2
  board.bishops = (fileMask(bwFile) or fileMask(bbFile)) and bbBackranks

  # Queens.
  var qFile = q
  if min(bwFile, bbFile) <= qFile:
    inc qFile
  if max(bwFile, bbFile) <= qFile:
    inc qFile
  board.queens = fileMask(qFile) and bbBackranks

  var used = @[bwFile, bbFile, qFile]

  # Knights.
  board.knights = bbEmpty
  for file in 0..7:
    if file in used:
      continue
    if n1 == 0 or n2 == 0:
      board.knights = board.knights or (fileMask(file) and bbBackranks)
      used.add(file)
    dec n1
    dec n2

  # Rook, king, rook.
  board.rooks = bbEmpty
  for file in 0..7:
    if file notin used:
      board.rooks = fileMask(file) and bbBackranks
      used.add(file)
      break
  for file in 1..7:
    if file notin used:
      board.kings = fileMask(file) and bbBackranks
      used.add(file)
      break
  for file in 2..7:
    if file notin used:
      board.rooks = board.rooks or (fileMask(file) and bbBackranks)
      break

  # Finalize.
  board.pawns = bbRank2 or bbRank7
  board.occupiedCo[Color.White] = bbRank1 or bbRank2
  board.occupiedCo[Color.Black] = bbRank7 or bbRank8
  board.occupied = bbRank1 or bbRank2 or bbRank7 or bbRank8
  board.promoted = bbEmpty

func fromChess960Pos*(_: typedesc[BaseBoard],
                      scharnagl: int): Result[BaseBoard, string] =
  ## Creates a board with the pieces of a Chess960 starting position.
  if scharnagl notin 0..959:
    return err("chess960 position index not 0 <= " & $scharnagl & " <= 959")
  var board = BaseBoard()
  board.setChess960Pos(scharnagl)
  ok(board)

func chess960Pos*(board: BaseBoard): Option[int] =
  ## Gets the Chess960 starting position index, if the board is one.
  if board.occupiedCo[Color.White] != (bbRank1 or bbRank2):
    return none(int)
  if board.occupiedCo[Color.Black] != (bbRank7 or bbRank8):
    return none(int)
  if board.pawns != (bbRank2 or bbRank7):
    return none(int)
  if board.promoted != bbEmpty:
    return none(int)

  # Piece counts.
  let brnqk = [board.bishops, board.rooks, board.knights, board.queens,
               board.kings]
  const expectedCounts = [4, 4, 4, 2, 2]
  for i, pieces in brnqk:
    if popcount(pieces) != expectedCounts[i]:
      return none(int)

  # Symmetry.
  for pieces in brnqk:
    if (bbRank1 and pieces) shl 56 != (bbRank8 and pieces):
      return none(int)

  # Algorithm from ChessX, src/database/bitboard.cpp, r2254.
  let x = board.bishops and 0xAA'u64
  if x == 0:
    return none(int)
  let bs1 = (fastLog2(x) - 1) div 2
  var ccPos = bs1

  let y = board.bishops and 0x55'u64
  if y == 0:
    return none(int)
  let bs2 = fastLog2(y) * 2
  ccPos += bs2

  var q = 0
  var qf = false
  var n0 = 0
  var n1 = 0
  var n0f = false
  var n1f = false
  var rf = 0
  const n0s = [0, 4, 7, 9]

  for square in Square.A1..Square.H1:
    let mask = bbSquares[square]
    if (mask and board.queens) != 0:
      qf = true
    elif (mask and board.rooks) != 0 or (mask and board.kings) != 0:
      if (mask and board.kings) != 0:
        if rf != 1:
          return none(int)
      else:
        inc rf

      if not qf:
        inc q

      if not n0f:
        inc n0
      elif not n1f:
        inc n1
    elif (mask and board.knights) != 0:
      if not qf:
        inc q

      if not n0f:
        n0f = true
      elif not n1f:
        n1f = true

  if n0 < 4 and n1f and qf:
    ccPos += q * 16
    let krn = n0s[n0] + n1
    ccPos += krn * 96
    return some(ccPos)
  else:
    none(int)

func `$`*(board: BaseBoard): string =
  ## Renders the board with piece symbols.
  var parts: seq[string]
  for square in squaresMirrored:
    let piece = pieceAt(board, square)
    parts.add(if piece.isSome: piece.get.symbol else: ".")
    if (bbSquares[square] and bbFileH) != 0:
      if square != Square.H1:
        parts.add("\n")
    else:
      parts.add(" ")
  parts.join()

func unicode*(board: BaseBoard, invertColor = false, borders = false,
              emptySquare = "⭘", orientation = Color.White): string =
  ## Renders the board with Unicode pieces.
  ##
  ## If `invertColor` is true, the colors of the pieces are inverted.
  ## If `borders` is true, a border with coordinates is drawn.
  ## The `orientation` determines which side is at the bottom of the board.
  var parts: seq[string]
  let ranks = if orientation == Color.White: @[7, 6, 5, 4, 3, 2, 1, 0]
              else: @[0, 1, 2, 3, 4, 5, 6, 7]
  let files = if orientation == Color.White: @[0, 1, 2, 3, 4, 5, 6, 7]
              else: @[7, 6, 5, 4, 3, 2, 1, 0]

  for rank in ranks:
    if borders:
      parts.add("  ")
      parts.add("-".repeat(17))
      parts.add("\n")
      parts.add(rankName(RankIndex(rank)))
      parts.add(" ")

    for i, file in files:
      let square = square(FileIndex(file), RankIndex(rank))
      if borders:
        parts.add("|")
      elif i > 0:
        parts.add(" ")

      let piece = pieceAt(board, square)
      if piece.isSome:
        parts.add(piece.get.unicodeSymbol(invertColor))
      else:
        parts.add(emptySquare)

    if borders:
      parts.add("|")

    if borders or (if orientation == Color.White: rank > 0 else: rank < 7):
      parts.add("\n")

  if borders:
    parts.add("  ")
    parts.add("-".repeat(17))
    parts.add("\n")
    parts.add("   ")
    parts.add(
      if orientation == Color.White: "a b c d e f g h"
      else: "h g f e d c b a")

  parts.join()

proc applyTransform*(board: var BaseBoard,
                     transform: proc (bb: Bitboard): Bitboard {.nimcall.}) =
  ## Applies a bitboard transformation to the board in place.
  board.pawns = transform(board.pawns)
  board.knights = transform(board.knights)
  board.bishops = transform(board.bishops)
  board.rooks = transform(board.rooks)
  board.queens = transform(board.queens)
  board.kings = transform(board.kings)
  board.occupiedCo[Color.White] = transform(board.occupiedCo[Color.White])
  board.occupiedCo[Color.Black] = transform(board.occupiedCo[Color.Black])
  board.occupied = transform(board.occupied)
  board.promoted = transform(board.promoted)

proc transform*(board: BaseBoard,
                transform: proc (bb: Bitboard): Bitboard {.nimcall.}): BaseBoard =
  ## Gets a transformed copy of the board.
  result = board
  applyTransform(result, transform)

proc applyMirror*(board: var BaseBoard) =
  ## Mirrors the board vertically and swaps the piece colors in place.
  applyTransform(board, flipVertical)
  swap(board.occupiedCo[Color.White], board.occupiedCo[Color.Black])

proc mirror*(board: BaseBoard): BaseBoard =
  ## Gets a vertically mirrored copy of the board with piece colors swapped,
  ## so that the position is equivalent modulo color.
  result = board
  applyMirror(result)
