## Storing positions in the binary format of Lichess.
##
## A packed position starts with 8 bytes for the occupied squares, followed by
## half a byte for each piece. The move counters and the variant come last.
## Zeros at the end are left out, so the starting position takes 24 bytes.

import ./[board, fen]

const
  # Every type of piece has two codes from 0 to 11, the first one for white.
  # These have more to say.
  pushedPawnCode = 12
  whiteCastlingRookCode = 13
  blackCastlingRookCode = 14
  blackKingToMoveCode = 15

  castlingRooks: array[CastlingRight, Square] = [
    Square.H1, Square.A1, Square.H8, Square.A8]

  maxCount = 0xFFFF_FFFF

func neighbor(square: Square): Square =
  ## Switches between the en passant square and the square of the pawn that has
  ## just moved over it, such as E3 and E4.
  square(square.file, RankIndex(square.rank.ord xor 1))

func pushedPawn(square: Square): Option[Piece] =
  ## Gets the pawn that can reach a square by moving two squares.
  case square.rank
  of Rank4: some(Piece(color: White, pieceType: Pawn))
  of Rank5: some(Piece(color: Black, pieceType: Pawn))
  else: none[Piece]()

func addCount(data: var string, count: int) =
  ## Adds a number in LEB128, with 7 bits in each byte.
  var rest = count
  while rest > 127:
    data.add(char((rest and 127) or 128))
    rest = rest shr 7
  data.add(char(rest and 127))

func pack*(board: Board, enPassant = EnPassantMode.Legal,
           ignoreCounters = false): Result[string, string] =
  ## Packs the position into a string of bytes.
  ##
  ## If `ignoreCounters` is true, the move counters are replaced with those of
  ## the starting position.
  ##
  ## This fails if a move counter needs more than 32 bits, or if there is no
  ## pawn that can be captured on the en passant square.
  let halfmoveClock = if ignoreCounters: 0 else: board.halfmoveClock
  let fullmoveNumber = if ignoreCounters: 1 else: board.fullmoveNumber
  if halfmoveClock > maxCount:
    return err("half-move clock too large: " & $halfmoveClock)
  if fullmoveNumber > maxCount:
    return err("fullmove number too large: " & $fullmoveNumber)

  # The squares of the pieces that have a special code.
  var special = bbEmpty
  let epSquare = board.epSquare(enPassant)
  if epSquare.isSome:
    let square = epSquare.get.neighbor
    let pawn = square.pushedPawn
    if pawn.isNone or board.pieceAt(square) != pawn:
      return err("no pawn for en passant square " & epSquare.get.name)
    special = special or bbSquares[square]
  for right in board.cleanCastlingRights:
    special = special or bbSquares[castlingRooks[right]]
  if board.turn == Black:
    special = special or board.pieces(King, Black)

  var data = ""
  for i in countdown(7, 0):
    data.add(char((board.occupied.bits shr (8 * i)) and 0xFF))

  var low = -1
  for square in board.occupied:
    let piece = board.pieceAt(square).get
    var code = 2 * (piece.pieceType.ord - 1)
    if piece.color == Black:
      inc code
    if square in special:
      code =
        case piece.pieceType
        of Pawn: pushedPawnCode
        of Rook:
          if piece.color == White: whiteCastlingRookCode
          else: blackCastlingRookCode
        else: blackKingToMoveCode
    if low < 0:
      low = code
    else:
      data.add(char((low or (code shl 4)) and 0xFF))
      low = -1
  if low >= 0:
    data.add(char(low and 0xFF))

  var ply = 2 * (fullmoveNumber - 1)
  if board.turn == Black:
    inc ply
  data.addCount(halfmoveClock)
  if ply == 1 and board.pieces(King, Black) != bbEmpty:
    # The code of the black king already says that it is black's turn.
    ply = 0
  data.addCount(ply)

  var length = data.len
  while length > 0 and data[length - 1] == '\0':
    dec length
  data.setLen(length)
  return ok(data)

func readByte(data: string, i: var int): int =
  ## Reads the next byte. Zeros at the end of a packed position may be missing.
  result = if i < data.len: data[i].ord else: 0
  inc i

func readCount(data: string, i: var int): int =
  ## Reads a number in LEB128 with at most five bytes.
  result = 0
  for shift in 0 ..< 5:
    let part = data.readByte(i)
    result = result or ((part and 127) shl (7 * shift))
    if part < 128:
      break

func fromPacked*(_: typedesc[Board], packed: string): Result[Board, string] =
  ## Creates a board from a packed position.
  ##
  ## Lichess marks positions from Chess960 games. These are accepted if they do
  ## not need a castling right that standard chess does not have.
  var i = 0
  var occupied = bbEmpty
  for _ in 0 ..< 8:
    occupied.bits = (occupied.bits shl 8) or uint64(packed.readByte(i))

  var base = BaseBoard()
  var turn = White
  var castlingRights: set[CastlingRight] = {}
  var epSquare = none[Square]()
  var codes = 0
  var isHigh = false
  for square in occupied:
    codes = if isHigh: codes shr 4 else: packed.readByte(i)
    isHigh = not isHigh
    let code = codes and 15
    case code
    of pushedPawnCode:
      let pawn = square.pushedPawn
      if pawn.isNone or epSquare.isSome:
        return err("invalid en passant pawn in packed position: " & square.name)
      base.setPieceAt(square, pawn.get)
      epSquare = some(square.neighbor)
    of whiteCastlingRookCode, blackCastlingRookCode:
      let color = if code == whiteCastlingRookCode: White else: Black
      var isValid = false
      for right in CastlingRight:
        if castlingRooks[right] == square and
            (square.rank == Rank1) == (color == White):
          castlingRights.incl(right)
          isValid = true
      if not isValid:
        return err("invalid castling rook in packed position: " & square.name)
      base.setPieceAt(square, Piece(color: color, pieceType: Rook))
    of blackKingToMoveCode:
      base.setPieceAt(square, Piece(color: Black, pieceType: King))
      turn = Black
    else:
      base.setPieceAt(square, Piece(
        color: if code mod 2 == 0: White else: Black,
        pieceType: PieceType(code div 2 + 1),
      ))

  let halfmoveClock = packed.readCount(i)
  let ply = packed.readCount(i)
  let fullmoveNumber = ply div 2 + 1
  if halfmoveClock > maxCount:
    return err("half-move clock too large in packed position: " &
      $halfmoveClock)
  if fullmoveNumber > maxCount:
    return err("fullmove number too large in packed position: " &
      $fullmoveNumber)
  if ply mod 2 == 1:
    turn = Black

  let variant = packed.readByte(i)
  if variant notin [0, 2, 3]:
    return err("unsupported variant in packed position: " & $variant)
  while i < packed.len:
    if packed.readByte(i) != 0:
      return err("unexpected data after packed position")

  return ok(initBoard(base, turn, castlingRights, epSquare, halfmoveClock,
                      fullmoveNumber))
