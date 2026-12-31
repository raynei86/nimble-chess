## A chess board with game state and rules.

import std/options
import ./[baseboard, zobrist]
export baseboard

type
  CastlingRight* = enum
    ## A side to which a color may still castle.
    WhiteKingside
    WhiteQueenside
    BlackKingside
    BlackQueenside

  Position = object
    ## Everything that a move changes.
    base: BaseBoard
    turn: Color = White
    castlingRights: set[CastlingRight]
    epSquare: Option[Square]
    halfmoveClock: int
    fullmoveNumber: int = 1
    zobrist: uint64

  Board* = object
    ## A chess board with the positions of the pieces, the color to move, the
    ## castling rights, the en passant square and the move counters.
    ##
    ## The default value of a `Board` is an empty board with white to move. Use
    ## `initBoard` for the starting position.
    position: Position

const
  allCastlingRights* = {WhiteKingside, WhiteQueenside, BlackKingside,
                        BlackQueenside}
    ## The castling rights in the starting position.

  castlingRooks: array[CastlingRight, Square] =
    [Square.H1, Square.A1, Square.H8, Square.A8]
    ## The square of the rook for every castling right.

# Reading the state.

func base*(board: Board): BaseBoard =
  ## Gets the positions of the pieces, without the game state.
  board.position.base

func turn*(board: Board): Color =
  ## Gets the color to move.
  board.position.turn

func castlingRights*(board: Board): set[CastlingRight] =
  ## Gets the castling rights as they were set.
  ##
  ## They may be impossible in the position. See `cleanCastlingRights`.
  board.position.castlingRights

func epSquare*(board: Board): Option[Square] =
  ## Gets the square that a pawn passed in the last move, even if no pawn can
  ## capture it.
  board.position.epSquare

func halfmoveClock*(board: Board): int =
  ## Gets the number of half-moves since the last capture or pawn move.
  board.position.halfmoveClock

func fullmoveNumber*(board: Board): int =
  ## Gets the number of the current move. It starts at 1 and increases after
  ## every move of black.
  board.position.fullmoveNumber

func ply*(board: Board): int =
  ## Gets the number of half-moves since the start of the game, as indicated by
  ## `fullmoveNumber` and `turn`.
  2 * (board.fullmoveNumber - 1) + (if board.turn == Black: 1 else: 0)

# Reading the pieces. The results are copies, so the pieces can only be changed
# with the functions that keep the hash correct.

func byType*(board: Board): array[PieceType, Bitboard] =
  ## Gets the pieces of each type, of both colors.
  board.position.base.byType

func byColor*(board: Board): array[Color, Bitboard] =
  ## Gets the pieces of each color.
  board.position.base.byColor

func occupied*(board: Board): Bitboard =
  ## Gets all pieces.
  board.position.base.occupied

func pawns*(board: Board): Bitboard = board.position.base.pawns
func knights*(board: Board): Bitboard = board.position.base.knights
func bishops*(board: Board): Bitboard = board.position.base.bishops
func rooks*(board: Board): Bitboard = board.position.base.rooks
func queens*(board: Board): Bitboard = board.position.base.queens
func kings*(board: Board): Bitboard = board.position.base.kings

func pieceCount*(board: Board): int =
  ## Gets the number of pieces on the board.
  board.position.base.pieceCount

func pieces*(board: Board, pieceType: PieceType, color: Color): Bitboard =
  ## Gets the pieces of a type and color.
  board.position.base.pieces(pieceType, color)

func pieceTypeAt*(board: Board, square: Square): Option[PieceType] =
  ## Gets the type of the piece on a square.
  board.position.base.pieceTypeAt(square)

func colorAt*(board: Board, square: Square): Option[Color] =
  ## Gets the color of the piece on a square.
  board.position.base.colorAt(square)

func pieceAt*(board: Board, square: Square): Option[Piece] =
  ## Gets the piece on a square.
  board.position.base.pieceAt(square)

func king*(board: Board, color: Color): Option[Square] =
  ## Finds the king of a color, if there is exactly one.
  board.position.base.king(color)

func attacks*(board: Board, square: Square): Bitboard =
  ## Gets the squares attacked by the piece on a square.
  board.position.base.attacks(square)

func attackers*(board: Board, color: Color, square: Square,
                occupied: Bitboard): Bitboard =
  ## Gets the pieces of a color that attack a square, considering only the
  ## given squares as blockers.
  board.position.base.attackers(color, square, occupied)

func attackers*(board: Board, color: Color, square: Square): Bitboard =
  ## Gets the pieces of a color that attack a square.
  board.position.base.attackers(color, square)

func isAttackedBy*(board: Board, color: Color, square: Square,
                   occupied: Bitboard): bool =
  ## Tests if a color attacks a square, considering only the given squares as
  ## blockers.
  board.position.base.isAttackedBy(color, square, occupied)

func isAttackedBy*(board: Board, color: Color, square: Square): bool =
  ## Tests if a color attacks a square.
  board.position.base.isAttackedBy(color, square)

func pin*(board: Board, color: Color, square: Square): Bitboard =
  ## Gets the line on which a square is pinned to the king of a color.
  ##
  ## Returns all squares if the square is not pinned.
  board.position.base.pin(color, square)

func isPinned*(board: Board, color: Color, square: Square): bool =
  ## Tests if a square is pinned to the king of a color.
  board.position.base.isPinned(color, square)

iterator pieceMap*(board: Board, mask = bbAll): (Square, Piece) =
  ## Yields the pieces in a mask with their squares, from highest to lowest.
  for square in itemsReversed(board.occupied and mask):
    yield (square, board.pieceAt(square).get)

func boardFen*(board: Board): string =
  ## Gets the board part of the FEN.
  board.position.base.boardFen

func `$`*(board: Board): string =
  ## Renders the board with piece symbols.
  $board.position.base

func unicode*(board: Board, invertColor = false, borders = false,
              emptySquare = "⭘", orientation = White): string =
  ## Renders the board with Unicode pieces. See `unicode` for `BaseBoard`.
  board.position.base.unicode(invertColor, borders, emptySquare, orientation)

# Castling rights.

func cleanCastlingRights*(board: Board): set[CastlingRight] =
  ## Gets the castling rights that are possible in the position.
  ##
  ## Castling needs a rook on its starting square, and exactly one king, on e1
  ## or e8.
  result = {}
  for right in board.castlingRights:
    let color = if right in {WhiteKingside, WhiteQueenside}: White else: Black
    let kingSquare = if color == White: Square.E1 else: Square.E8
    if castlingRooks[right] in board.pieces(Rook, color) and
        board.king(color) == some(kingSquare):
      result.incl(right)

func hasKingsideCastlingRights*(board: Board, color: Color): bool =
  ## Tests if a color may still castle kingside.
  let right = if color == White: WhiteKingside else: BlackKingside
  right in board.cleanCastlingRights

func hasQueensideCastlingRights*(board: Board, color: Color): bool =
  ## Tests if a color may still castle queenside.
  let right = if color == White: WhiteQueenside else: BlackQueenside
  right in board.cleanCastlingRights

func hasCastlingRights*(board: Board, color: Color): bool =
  ## Tests if a color may still castle.
  board.hasKingsideCastlingRights(color) or
    board.hasQueensideCastlingRights(color)

# Hashing.

func epZobrist(board: Board): uint64 =
  ## Gets the part of the hash for the en passant square.
  ##
  ## The square only counts if a pawn attacks it, so that positions with the
  ## same moves have the same hash.
  if board.epSquare.isSome:
    let epSquare = board.epSquare.get
    let capturers = board.pieces(Pawn, board.turn) and
      bbPawnAttacks[opponent(board.turn)][epSquare]
    if epSquare notin board.occupied and capturers != bbEmpty:
      return zobristKeys.epFile[epSquare.file]

  0'u64

func computeZobrist*(board: Board): uint64 =
  ## Computes the Zobrist hash of the position from scratch.
  ##
  ## This always equals `zobrist`, which is much faster.
  result = board.epZobrist
  for (square, piece) in board.pieceMap:
    result = result xor zobristKeys.pieces[piece.color][piece.pieceType][square]
  if board.turn == Black:
    result = result xor zobristKeys.blackToMove
  for right in board.castlingRights:
    result = result xor zobristKeys.castling[castlingRooks[right]]

func zobrist*(board: Board): uint64 =
  ## Gets the Zobrist hash of the position.
  ##
  ## It includes the pieces, the color to move, the castling rights as they were
  ## set, and the file of the en passant square if a pawn attacks it.
  board.position.zobrist

# Setting up a position.

func finishSetup(board: var Board) =
  ## Restores what depends on the position after it was changed directly.
  board.position.zobrist = board.computeZobrist

func `base=`*(board: var Board, base: BaseBoard) =
  ## Replaces all pieces, but keeps the rest of the game state.
  board.position.base = base
  board.finishSetup()

func `turn=`*(board: var Board, turn: Color) =
  ## Sets the color to move.
  board.position.turn = turn
  board.finishSetup()

func `castlingRights=`*(board: var Board, rights: set[CastlingRight]) =
  ## Sets the castling rights, even if they are impossible in the position.
  board.position.castlingRights = rights
  board.finishSetup()

func `epSquare=`*(board: var Board, square: Option[Square]) =
  ## Sets the en passant square, even if it is impossible in the position.
  board.position.epSquare = square
  board.finishSetup()

func `halfmoveClock=`*(board: var Board, count: int) {.requires: count >= 0.} =
  ## Sets the number of half-moves since the last capture or pawn move.
  board.position.halfmoveClock = count
  board.finishSetup()

func `fullmoveNumber=`*(board: var Board, number: int) {.
    requires: number >= 1.} =
  ## Sets the number of the current move.
  board.position.fullmoveNumber = number
  board.finishSetup()

func removePieceAt*(board: var Board,
                    square: Square): Option[Piece] {.discardable.} =
  ## Removes the piece from a square and returns it.
  result = board.position.base.removePieceAt(square)
  board.finishSetup()

func setPieceAt*(board: var Board, square: Square, piece: Piece) =
  ## Puts a piece on a square, replacing any existing piece.
  board.position.base.setPieceAt(square, piece)
  board.finishSetup()

func setPieceMap*(board: var Board, pieces: openArray[(Square, Piece)]) =
  ## Replaces all pieces on the board with the given ones.
  board.position.base.setPieceMap(pieces)
  board.finishSetup()

func initBoard*(): Board =
  ## Creates a board with the standard starting position.
  result = Board()
  result.position.base = initBaseBoard()
  result.position.castlingRights = allCastlingRights
  result.finishSetup()

func transform*(board: Board,
                apply: proc (bb: Bitboard): Bitboard {.nimcall, noSideEffect.}
               ): Board =
  ## Applies a transformation such as `flipVertical` to the pieces, the castling
  ## rights and the en passant square.
  result = board
  result.position.base = board.position.base.transform(apply)

  var rooks = bbEmpty
  for right in board.castlingRights:
    rooks.incl(castlingRooks[right])
  let movedRooks = apply(rooks)
  result.position.castlingRights = {}
  for right in CastlingRight:
    if castlingRooks[right] in movedRooks:
      result.position.castlingRights.incl(right)

  if board.epSquare.isSome:
    let epSquare = apply(bbSquares[board.epSquare.get])
    result.position.epSquare =
      if epSquare != bbEmpty: some(epSquare.lsb) else: none[Square]()

  result.finishSetup()

func mirror*(board: Board): Board =
  ## Flips the board vertically and swaps the colors, including the color to
  ## move.
  ##
  ## The position is equivalent for the other color.
  result = board.transform(flipVertical)
  result.position.base = board.position.base.mirror
  result.position.turn = opponent(board.turn)
  result.finishSetup()
