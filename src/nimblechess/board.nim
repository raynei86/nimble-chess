## A chess board with game state and rules.
##
## A pseudo-legal move follows the rules for moving the pieces, but may leave
## the own king in check. A legal move may not.

import std/options
import ./[baseboard, move, outcome, status, zobrist]
export baseboard, move, Outcome, Termination, Status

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

  PushedMove = object
    ## A move on the move stack, with the position before it.
    move: Move
    position: Position

  Board* = object
    ## A chess board with the positions of the pieces, the color to move, the
    ## castling rights, the en passant square and the move counters.
    ##
    ## Moves are made with `push` and taken back with `pop`. Any other change to
    ## the position clears the move stack.
    ##
    ## The default value of a `Board` is an empty board with white to move. Use
    ## `initBoard` for the starting position.
    position: Position
    stack: seq[PushedMove]

  CastlingPath = object
    ## The squares between which the king and the rook move.
    color: Color
    kingFrom, kingTo, rookFrom, rookTo: Square

const
  allCastlingRights* = {WhiteKingside, WhiteQueenside, BlackKingside,
                        BlackQueenside}
    ## The castling rights in the starting position.

  castlingPaths: array[CastlingRight, CastlingPath] = [
    CastlingPath(color: White, kingFrom: Square.E1, kingTo: Square.G1,
                 rookFrom: Square.H1, rookTo: Square.F1),
    CastlingPath(color: White, kingFrom: Square.E1, kingTo: Square.C1,
                 rookFrom: Square.A1, rookTo: Square.D1),
    CastlingPath(color: Black, kingFrom: Square.E8, kingTo: Square.G8,
                 rookFrom: Square.H8, rookTo: Square.F8),
    CastlingPath(color: Black, kingFrom: Square.E8, kingTo: Square.C8,
                 rookFrom: Square.A8, rookTo: Square.D8),
  ]

func buildLostCastlingRights(): array[Square, set[CastlingRight]] =
  result = default(array[Square, set[CastlingRight]])
  for right in CastlingRight:
    result[castlingPaths[right].kingFrom].incl(right)
    result[castlingPaths[right].rookFrom].incl(right)

const lostCastlingRights = buildLostCastlingRights()
  ## The castling rights that are lost when a piece leaves or reaches a square.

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
    let path = castlingPaths[right]
    if path.rookFrom in board.pieces(Rook, path.color) and
        board.king(path.color) == some(path.kingFrom):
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
    result = result xor zobristKeys.castling[castlingPaths[right].rookFrom]

func zobrist*(board: Board): uint64 =
  ## Gets the Zobrist hash of the position.
  ##
  ## It includes the pieces, the color to move, the castling rights as they were
  ## set, and the file of the en passant square if a pawn attacks it.
  board.position.zobrist

# Setting up a position.

func finishSetup(board: var Board) =
  ## Restores what depends on the position after it was changed directly.
  board.stack = @[]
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

func initBoard*(base: BaseBoard, turn = White,
                castlingRights: set[CastlingRight] = {},
                epSquare = none[Square](), halfmoveClock = 0,
                fullmoveNumber = 1): Board {.
    requires: halfmoveClock >= 0 and fullmoveNumber >= 1.} =
  ## Creates a board with the given position.
  result = Board(position: Position(
    base: base,
    turn: turn,
    castlingRights: castlingRights,
    epSquare: epSquare,
    halfmoveClock: halfmoveClock,
    fullmoveNumber: fullmoveNumber,
  ))
  result.finishSetup()

func initBoard*(): Board =
  ## Creates a board with the standard starting position.
  initBoard(initBaseBoard(), castlingRights = allCastlingRights)

func transform*(board: Board,
                apply: proc (bb: Bitboard): Bitboard {.nimcall, noSideEffect.}
               ): Board =
  ## Applies a transformation such as `flipVertical` to the pieces, the castling
  ## rights and the en passant square.
  result = Board(position: board.position)
  result.position.base = board.position.base.transform(apply)

  var rooks = bbEmpty
  for right in board.castlingRights:
    rooks.incl(castlingPaths[right].rookFrom)
  let movedRooks = apply(rooks)
  result.position.castlingRights = {}
  for right in CastlingRight:
    if castlingPaths[right].rookFrom in movedRooks:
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

# Information about moves.

func isEnPassant*(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move is an en passant capture.
  board.epSquare == some(move.toSquare) and move.fromSquare in board.pawns and
    move.fromSquare.file != move.toSquare.file and
    move.toSquare notin board.occupied

func isCapture*(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move is a capture.
  not move.isNull and
    (move.toSquare in board.byColor[opponent(board.turn)] or
      board.isEnPassant(move))

func isZeroing*(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move is a capture or a pawn move, which resets the
  ## half-move clock.
  not move.isNull and
    (move.fromSquare in board.pawns or board.isCapture(move))

func isCastling*(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move is a castling move.
  move.fromSquare in board.kings and
    abs(move.fromSquare.file.ord - move.toSquare.file.ord) > 1

func isKingsideCastling*(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move castles kingside.
  board.isCastling(move) and move.toSquare.file > move.fromSquare.file

func isQueensideCastling*(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move castles queenside.
  board.isCastling(move) and move.toSquare.file < move.fromSquare.file

func checkers*(board: Board): Bitboard =
  ## Gets the pieces that give check to the color to move.
  result = bbEmpty
  for king in board.pieces(King, board.turn):
    result = result or board.attackers(opponent(board.turn), king)

func isCheck*(board: Board): bool =
  ## Tests if the color to move is in check.
  board.checkers != bbEmpty

func wasIntoCheck*(board: Board): bool =
  ## Tests if the color that made the last move is in check, which is not
  ## possible after a legal move.
  result = false
  for king in board.pieces(King, opponent(board.turn)):
    if board.isAttackedBy(board.turn, king):
      return true

# Making moves.

func epPawnSquare(board: Board, epSquare: Square): Square =
  ## Gets the square of the pawn that an en passant capture removes.
  square(epSquare.file, if board.turn == White: Rank5 else: Rank4)

func takePiece(board: var Board, square: Square): Option[Piece] {.
    discardable.} =
  ## Removes the piece from a square and updates the hash.
  result = board.position.base.removePieceAt(square)
  if result.isSome:
    let piece = result.get
    board.position.zobrist = board.position.zobrist xor
      zobristKeys.pieces[piece.color][piece.pieceType][square]

func putPiece(board: var Board, square: Square, piece: Piece) =
  ## Puts a piece on an empty square and updates the hash.
  board.position.base.setPieceAt(square, piece)
  board.position.zobrist = board.position.zobrist xor
    zobristKeys.pieces[piece.color][piece.pieceType][square]

func loseCastlingRights(board: var Board, lost: set[CastlingRight]) =
  ## Removes castling rights and updates the hash.
  for right in board.castlingRights * lost:
    board.position.zobrist = board.position.zobrist xor
      zobristKeys.castling[castlingPaths[right].rookFrom]
  board.position.castlingRights = board.castlingRights - lost

func movePieces(board: var Board, move: Move) =
  ## Makes a move that is not a null move, without changing the turn.
  let isCastling = board.isCastling(move)
  if board.isEnPassant(move):
    board.takePiece(board.epPawnSquare(move.toSquare))
  if board.isZeroing(move):
    board.position.halfmoveClock = 0
  board.loseCastlingRights(
    lostCastlingRights[move.fromSquare] + lostCastlingRights[move.toSquare])

  board.takePiece(move.toSquare)
  var piece = board.takePiece(move.fromSquare).get
  if move.promotion.isSome:
    piece.pieceType = move.promotion.get
  board.putPiece(move.toSquare, piece)

  if isCastling:
    for path in castlingPaths:
      if move.fromSquare == path.kingFrom and move.toSquare == path.kingTo:
        board.takePiece(path.rookFrom)
        board.putPiece(path.rookTo, Piece(pieceType: Rook, color: path.color))

func push*(board: var Board, move: Move) {.
    requires: move.isNull or move.fromSquare in board.occupied.} =
  ## Makes a move and puts it on the move stack.
  ##
  ## The move must be pseudo-legal or a null move, which passes the turn. Only
  ## a missing piece is reported.
  board.stack.add(PushedMove(move: move, position: board.position))

  # Rights that are impossible now must not become possible later.
  if board.stack.len == 1:
    board.loseCastlingRights(board.castlingRights - board.cleanCastlingRights)

  board.position.zobrist = board.position.zobrist xor board.epZobrist
  inc board.position.halfmoveClock
  if board.turn == Black:
    inc board.position.fullmoveNumber

  let isDoublePush = move.fromSquare in board.pawns and
    abs(move.fromSquare.ord - move.toSquare.ord) == 16
  if not move.isNull:
    board.movePieces(move)

  board.position.epSquare =
    if isDoublePush:
      some(square(move.fromSquare.file,
                  if board.turn == White: Rank3 else: Rank6))
    else:
      none[Square]()
  board.position.turn = opponent(board.turn)
  board.position.zobrist = board.position.zobrist xor
    zobristKeys.blackToMove xor board.epZobrist

func pop*(board: var Board): Move {.
    requires: board.stack.len > 0, discardable.} =
  ## Takes back the last move and returns it.
  let last = board.stack.pop()
  board.position = last.position
  last.move

func peek*(board: Board): Move {.requires: board.stack.len > 0.} =
  ## Gets the last move.
  board.stack[board.stack.len - 1].move

func moveCount*(board: Board): int =
  ## Gets the number of moves on the move stack.
  board.stack.len

iterator moveStack*(board: Board): Move =
  ## Yields the moves on the move stack, from first to last.
  for pushed in board.stack:
    yield pushed.move

func withoutStack*(board: Board): Board =
  ## Gets a copy of the position, which is much smaller than the move stack.
  Board(position: board.position)

func clearStack*(board: var Board) =
  ## Clears the move stack, but keeps the position.
  board.stack = @[]

func root*(board: Board): Board =
  ## Gets the position before the first move on the move stack.
  if board.stack.len > 0:
    Board(position: board.stack[0].position)
  else:
    board

# Generating moves. The public iterators work on a copy of the position, so a
# loop can push moves without taking them back.

func isSafeForKing(board: Board, squares: Bitboard): bool =
  ## Tests if the opponent attacks none of the squares.
  result = true
  for square in squares:
    if board.isAttackedBy(opponent(board.turn), square):
      return false

iterator castlingMoves*(board: Board, fromMask = bbAll,
                        toMask = bbAll): Move =
  ## Yields the legal castling moves between two masks.
  let board = board.withoutStack
  for right in board.cleanCastlingRights:
    let path = castlingPaths[right]
    if path.color == board.turn and path.kingFrom in fromMask and
        path.kingTo in toMask and
        (between(path.kingFrom, path.rookFrom) and board.occupied) == bbEmpty:
      let kingPath = between(path.kingFrom, path.kingTo) or
        bbSquares[path.kingFrom] or bbSquares[path.kingTo]
      if board.isSafeForKing(kingPath):
        yield Move(fromSquare: path.kingFrom, toSquare: path.kingTo)

iterator pseudoLegalEnPassant*(board: Board, fromMask = bbAll,
                               toMask = bbAll): Move =
  ## Yields the pseudo-legal en passant captures between two masks.
  if board.epSquare.isSome:
    let epSquare = board.epSquare.get
    if epSquare in toMask and epSquare notin board.occupied:
      let capturers = board.pieces(Pawn, board.turn) and fromMask and
        bbPawnAttacks[opponent(board.turn)][epSquare] and
        (if board.turn == White: bbRank5 else: bbRank4)
      for capturer in itemsReversed(capturers):
        yield Move(fromSquare: capturer, toSquare: epSquare)

func sliderBlockers(board: Board, king: Square): Bitboard =
  ## Gets the pieces that are the only one between the king and a sliding piece
  ## of the opponent.
  let straight = rankAttacks(king, bbEmpty) or fileAttacks(king, bbEmpty)
  let diagonal = diagonalAttacks(king, bbEmpty)
  let snipers = (straight and (board.rooks or board.queens)) or
    (diagonal and (board.bishops or board.queens))

  result = bbEmpty
  for sniper in snipers and board.byColor[opponent(board.turn)]:
    let blockers = between(king, sniper) and board.occupied
    if blockers.len == 1:
      result = result or blockers

func isSafeEnPassant(board: Board, king: Square, move: Move): bool =
  ## Tests if the king is not attacked after an en passant capture.
  ##
  ## Two pawns leave their squares, so it is not enough to look for pins.
  let captured = bbSquares[board.epPawnSquare(move.toSquare)]
  let occupied = bbSquares[move.toSquare] or
    (board.occupied and not captured and not bbSquares[move.fromSquare])
  let attackers = board.attackers(opponent(board.turn), king, occupied)
  (attackers and not captured) == bbEmpty

iterator pawnMoves(fromSquare, toSquare: Square): Move =
  ## Yields the moves of a pawn between two squares, one for each promotion.
  if toSquare in bbBackranks:
    for pieceType in [Queen, Rook, Bishop, Knight]:
      yield Move(fromSquare: fromSquare, toSquare: toSquare,
                 promotion: some(pieceType))
  else:
    yield Move(fromSquare: fromSquare, toSquare: toSquare)

iterator generateMoves(board: Board, fromMask, toMask: Bitboard,
                       king: Option[Square], blockers: Bitboard): Move =
  ## Yields the pseudo-legal moves between two masks.
  ##
  ## If the king and its blockers are given, only the moves that do not expose
  ## the king are yielded.
  let ourPieces = board.byColor[board.turn]

  for fromSquare in itemsReversed(ourPieces and fromMask and not board.pawns):
    var targets = board.attacks(fromSquare) and toMask and not ourPieces
    if king == some(fromSquare):
      for toSquare in itemsReversed(targets):
        if not board.isAttackedBy(opponent(board.turn), toSquare):
          yield Move(fromSquare: fromSquare, toSquare: toSquare)
    else:
      if king.isSome and fromSquare in blockers:
        targets = targets and ray(king.get, fromSquare)
      for toSquare in itemsReversed(targets):
        yield Move(fromSquare: fromSquare, toSquare: toSquare)

  if (fromMask and board.kings) != bbEmpty:
    for move in board.castlingMoves(fromMask, toMask):
      yield move

  var pawns = board.pawns and ourPieces and fromMask
  if pawns != bbEmpty:
    let theirPieces = board.byColor[opponent(board.turn)] and toMask
    let capturers =
      if board.turn == White:
        pawns and (shiftDownLeft(theirPieces) or shiftDownRight(theirPieces))
      else:
        pawns and (shiftUpLeft(theirPieces) or shiftUpRight(theirPieces))
    for fromSquare in itemsReversed(capturers):
      var targets = bbPawnAttacks[board.turn][fromSquare] and theirPieces
      if king.isSome and fromSquare in blockers:
        targets = targets and ray(king.get, fromSquare)
      for toSquare in itemsReversed(targets):
        for move in pawnMoves(fromSquare, toSquare):
          yield move

    # A blocker can only advance towards the king or away from it.
    if king.isSome:
      pawns = pawns and (bbFiles[king.get.file] or not blockers)

    let empty = not board.occupied
    let backwards = if board.turn == White: -8 else: 8
    let singlePushes =
      (if board.turn == White: pawns shl 8 else: pawns shr 8) and empty
    let doublePushes =
      if board.turn == White:
        (singlePushes shl 8) and empty and bbRank4
      else:
        (singlePushes shr 8) and empty and bbRank5
    for toSquare in itemsReversed(singlePushes and toMask):
      for move in pawnMoves(Square(toSquare.ord + backwards), toSquare):
        yield move
    for toSquare in itemsReversed(doublePushes and toMask):
      yield Move(fromSquare: Square(toSquare.ord + 2 * backwards),
                 toSquare: toSquare)

    for move in board.pseudoLegalEnPassant(fromMask, toMask):
      if king.isNone or board.isSafeEnPassant(king.get, move):
        yield move

iterator generateEvasions(board: Board, king: Square,
                          blockers, checkers: Bitboard,
                          fromMask, toMask: Bitboard): Move =
  ## Yields the legal moves between two masks for a king that is in check.
  if king in fromMask:
    # The king does not protect the squares behind it.
    let occupied = board.occupied and not bbSquares[king]
    for toSquare in itemsReversed(bbKingAttacks[king] and toMask and
        not board.byColor[board.turn]):
      if not board.isAttackedBy(opponent(board.turn), toSquare, occupied):
        yield Move(fromSquare: king, toSquare: toSquare)

  # A single checker can be captured or blocked.
  if checkers.len == 1:
    let targets = between(king, checkers.lsb) or checkers
    for move in generateMoves(board, fromMask and not board.kings,
                              toMask and targets, some(king), blockers):
      yield move

    # An en passant capture removes the checker without moving to its square.
    if board.epSquare.isSome:
      let epSquare = board.epSquare.get
      if epSquare notin targets and
          board.epPawnSquare(epSquare) == checkers.lsb:
        for move in board.pseudoLegalEnPassant(fromMask, toMask):
          if board.isSafeEnPassant(king, move):
            yield move

iterator pseudoLegalMoves*(board: Board, fromMask = bbAll,
                           toMask = bbAll): Move =
  ## Yields the pseudo-legal moves between two masks.
  let board = board.withoutStack
  for move in generateMoves(board, fromMask, toMask, none[Square](), bbEmpty):
    yield move

func leavesCheck(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move leaves any own king in check, by making it.
  var copy = board.withoutStack
  copy.push(move)
  copy.wasIntoCheck

iterator legalMoves*(board: Board, fromMask = bbAll, toMask = bbAll): Move =
  ## Yields the legal moves between two masks.
  let board = board.withoutStack
  let kings = board.pieces(King, board.turn)
  if kings.len == 1:
    let king = kings.lsb
    let blockers = board.sliderBlockers(king)
    let checkers = board.attackers(opponent(board.turn), king)
    if checkers == bbEmpty:
      for move in generateMoves(board, fromMask, toMask, some(king), blockers):
        yield move
    else:
      for move in generateEvasions(board, king, blockers, checkers, fromMask,
                                   toMask):
        yield move
  else:
    # The position is invalid, so this only has to be correct.
    for move in generateMoves(board, fromMask, toMask, none[Square](), bbEmpty):
      if not board.leavesCheck(move):
        yield move

iterator legalEnPassant*(board: Board, fromMask = bbAll,
                         toMask = bbAll): Move =
  ## Yields the legal en passant captures between two masks.
  if board.epSquare.isSome:
    let epSquare = bbSquares[board.epSquare.get]
    for move in board.legalMoves(fromMask and board.pawns, toMask and epSquare):
      if board.isEnPassant(move):
        yield move

iterator pseudoLegalCaptures*(board: Board, fromMask = bbAll,
                              toMask = bbAll): Move =
  ## Yields the pseudo-legal captures between two masks.
  let board = board.withoutStack
  let theirPieces = board.byColor[opponent(board.turn)]
  for move in board.pseudoLegalMoves(fromMask, toMask and theirPieces):
    yield move
  for move in board.pseudoLegalEnPassant(fromMask, toMask):
    yield move

iterator legalCaptures*(board: Board, fromMask = bbAll,
                        toMask = bbAll): Move =
  ## Yields the legal captures between two masks.
  let board = board.withoutStack
  let theirPieces = board.byColor[opponent(board.turn)]
  for move in board.legalMoves(fromMask, toMask and theirPieces):
    yield move
  for move in board.legalEnPassant(fromMask, toMask):
    yield move

iterator pseudoLegalQuietMoves*(board: Board, fromMask = bbAll,
                                toMask = bbAll): Move =
  ## Yields the pseudo-legal moves between two masks that are not captures.
  let board = board.withoutStack
  for move in board.pseudoLegalMoves(fromMask, toMask and not board.occupied):
    if not board.isEnPassant(move):
      yield move

iterator legalQuietMoves*(board: Board, fromMask = bbAll,
                          toMask = bbAll): Move =
  ## Yields the legal moves between two masks that are not captures.
  let board = board.withoutStack
  for move in board.legalMoves(fromMask, toMask and not board.occupied):
    if not board.isEnPassant(move):
      yield move

# Testing moves and positions.

func isPseudoLegal*(board: Board, move: Move): bool =
  ## Tests if a move is pseudo-legal. A null move is not.
  result = false
  for candidate in board.pseudoLegalMoves(bbSquares[move.fromSquare],
                                          bbSquares[move.toSquare]):
    if candidate == move:
      return true

func isLegal*(board: Board, move: Move): bool =
  ## Tests if a move is legal. A null move is not.
  result = false
  for candidate in board.legalMoves(bbSquares[move.fromSquare],
                                    bbSquares[move.toSquare]):
    if candidate == move:
      return true

func findMove*(board: Board, fromSquare, toSquare: Square,
               promotion = none[PieceType]()): Option[Move] =
  ## Finds the legal move between two squares.
  ##
  ## If a pawn reaches the last rank without a given promotion, it becomes a
  ## queen.
  var move = Move(fromSquare: fromSquare, toSquare: toSquare,
                  promotion: promotion)
  if promotion.isNone and fromSquare in board.pawns and
      toSquare in bbBackranks:
    move.promotion = some(Queen)
  if board.isLegal(move): some(move) else: none[Move]()

func givesCheck*(board: Board, move: Move): bool =
  ## Tests if a pseudo-legal move puts the opponent in check.
  var copy = board.withoutStack
  copy.push(move)
  copy.isCheck

func hasPseudoLegalEnPassant*(board: Board): bool =
  ## Tests if there is a pseudo-legal en passant capture.
  result = false
  for move in board.pseudoLegalEnPassant:
    return true

func hasLegalEnPassant*(board: Board): bool =
  ## Tests if there is a legal en passant capture.
  result = false
  for move in board.legalEnPassant:
    return true

func isIrreversible*(board: Board, move: Move): bool =
  ## Tests if no position before a pseudo-legal move can occur again after it.
  ##
  ## Captures, pawn moves, and moves that lose castling rights or the chance to
  ## capture en passant are irreversible.
  if board.isZeroing(move) or board.hasLegalEnPassant:
    return true
  if move.isNull:
    return false

  let lost =
    lostCastlingRights[move.fromSquare] + lostCastlingRights[move.toSquare]
  board.cleanCastlingRights * lost != {}

func isSamePosition(a, b: Position): bool =
  ## Tests if the pieces and the possible moves are the same.
  if a.turn != b.turn or a.base != b.base:
    return false

  let a = Board(position: a)
  let b = Board(position: b)
  a.cleanCastlingRights == b.cleanCastlingRights and
    (if a.hasLegalEnPassant: a.epSquare else: none[Square]()) ==
    (if b.hasLegalEnPassant: b.epSquare else: none[Square]())

func `==`*(a, b: Board): bool =
  ## Tests if two boards have the same position and move counters.
  ##
  ## The move stacks are not compared, and an en passant square only counts if
  ## there is a legal capture.
  a.halfmoveClock == b.halfmoveClock and
    a.fullmoveNumber == b.fullmoveNumber and
    a.position.isSamePosition(b.position)

# The end of the game.

func hasLegalMoves(board: Board): bool =
  ## Tests if there is a legal move.
  result = false
  for move in board.legalMoves:
    return true

func isCheckmate*(board: Board): bool =
  ## Tests if the color to move is in check and has no legal moves.
  board.isCheck and not board.hasLegalMoves

func isStalemate*(board: Board): bool =
  ## Tests if the color to move is not in check, but has no legal moves.
  not board.isCheck and not board.hasLegalMoves

func hasInsufficientMaterial*(board: Board, color: Color): bool =
  ## Tests if a color does not have enough pieces to ever give checkmate.
  ##
  ## Only the pieces and the colors of the squares of the bishops count. If this
  ## is false, it may still be impossible to win, such as when all pawns are
  ## blocked.
  let ours = board.byColor[color]
  if (ours and (board.pawns or board.rooks or board.queens)) != bbEmpty:
    return false

  # One knight can only give checkmate if the other king is blocked by its own
  # pieces, and queens are not enough for that.
  if (ours and board.knights) != bbEmpty:
    let blockers =
      board.byColor[opponent(color)] and not (board.kings or board.queens)
    return ours.len <= 2 and blockers == bbEmpty

  # Bishops on squares of one color need a pawn, a knight or a bishop on squares
  # of the other color, no matter whose it is.
  if (ours and board.bishops) != bbEmpty:
    let sameSquares = (board.bishops and bbDarkSquares) == bbEmpty or
      (board.bishops and bbLightSquares) == bbEmpty
    return sameSquares and (board.pawns or board.knights) == bbEmpty

  true

func isInsufficientMaterial*(board: Board): bool =
  ## Tests if neither color has enough pieces to ever give checkmate.
  board.hasInsufficientMaterial(White) and board.hasInsufficientMaterial(Black)

func isFiftyMoves*(board: Board): bool =
  ## Tests if each color has made fifty moves since the last capture or pawn
  ## move, and the game is not over by checkmate or stalemate.
  board.halfmoveClock >= 100 and board.hasLegalMoves

func isSeventyfiveMoves*(board: Board): bool =
  ## Tests if each color has made seventy-five moves since the last capture or
  ## pawn move, and the game is not over by checkmate or stalemate.
  ##
  ## This is a draw, even if nobody claims it.
  board.halfmoveClock >= 150 and board.hasLegalMoves

func canClaimFiftyMoves*(board: Board): bool =
  ## Tests if the color to move can claim a draw by the fifty-move rule.
  ##
  ## A legal move that would complete the fifty moves is enough. It does not
  ## have to be made, so it may even give checkmate.
  if board.halfmoveClock == 99:
    result = false
    for move in board.legalMoves(not board.pawns, not board.occupied):
      return true
  else:
    result = board.isFiftyMoves

func isRepetition*(board: Board, count = 3): bool =
  ## Tests if the current position occurred at least the given number of times.
  ##
  ## Only the positions on the move stack are known. Two positions are the same
  ## if they have the same pieces, color to move and possible moves.
  var missing = count - 1

  # A capture or a pawn move cannot be undone, and the colors take turns.
  let first = board.stack.len - min(board.halfmoveClock, board.stack.len)
  var index = board.stack.len - 2
  while missing > 0 and index >= first:
    if board.stack[index].position.isSamePosition(board.position):
      dec missing
    index -= 2
  missing <= 0

func isFivefoldRepetition*(board: Board): bool =
  ## Tests if the current position occurred for the fifth time.
  ##
  ## This is a draw, even if nobody claims it.
  board.isRepetition(5)

func canClaimThreefoldRepetition*(board: Board): bool =
  ## Tests if the color to move can claim a draw by threefold repetition.
  ##
  ## A legal move that would repeat a position for the third time is enough. It
  ## does not have to be made.
  if board.isRepetition(3):
    return true

  # Captures and pawn moves cannot repeat a position.
  result = false
  var next = board
  for move in board.legalMoves(not board.pawns, not board.occupied):
    next.push(move)
    if next.isRepetition(3):
      return true
    next.pop()

func canClaimDraw*(board: Board): bool =
  ## Tests if the color to move can claim a draw by the fifty-move rule or by
  ## threefold repetition.
  board.canClaimFiftyMoves or board.canClaimThreefoldRepetition

func termination(board: Board, claimDraw: bool): Option[Termination] =
  ## Gets the reason for the game to be over, if it is.
  if board.isCheckmate:
    some(Termination.Checkmate)
  elif board.isInsufficientMaterial:
    some(Termination.InsufficientMaterial)
  elif board.isStalemate:
    some(Termination.Stalemate)
  elif board.isSeventyfiveMoves:
    some(Termination.SeventyfiveMoves)
  elif board.isFivefoldRepetition:
    some(Termination.FivefoldRepetition)
  elif claimDraw and board.canClaimFiftyMoves:
    some(Termination.FiftyMoves)
  elif claimDraw and board.canClaimThreefoldRepetition:
    some(Termination.ThreefoldRepetition)
  else:
    none[Termination]()

func outcome*(board: Board, claimDraw = false): Option[Outcome] =
  ## Gets the outcome of the game, if it is over.
  ##
  ## A draw by the fifty-move rule or by threefold repetition only counts if
  ## `claimDraw` is true, because a player has to claim it.
  let termination = board.termination(claimDraw)
  if termination.isNone:
    return none[Outcome]()

  let winner =
    if termination.get == Termination.Checkmate: some(opponent(board.turn))
    else: none[Color]()
  some(Outcome(termination: termination.get, winner: winner))

func isGameOver*(board: Board, claimDraw = false): bool =
  ## Tests if the game is over. See `outcome` for `claimDraw`.
  board.termination(claimDraw).isSome

func result*(board: Board, claimDraw = false): string =
  ## Gets the result as `1-0`, `0-1` or `1/2-1/2`, or `*` if the game is not
  ## over. See `outcome` for `claimDraw`.
  let outcome = board.outcome(claimDraw)
  if outcome.isSome: outcome.get.result else: "*"

# Validity.

func epOrigin(board: Board, epSquare: Square): Square =
  ## Gets the square from which a pawn passed the en passant square.
  square(epSquare.file, if board.turn == White: Rank7 else: Rank2)

func hasValidEpSquare(board: Board): bool =
  ## Tests if a pawn can have passed the en passant square in the last move.
  if board.epSquare.isNone:
    return true

  let epSquare = board.epSquare.get
  let passed = bbSquares[epSquare] or bbSquares[board.epOrigin(epSquare)]
  epSquare.rank == (if board.turn == White: Rank6 else: Rank3) and
    board.epPawnSquare(epSquare) in
      board.pieces(Pawn, opponent(board.turn)) and
    (passed and board.occupied) == bbEmpty

func hasTooMuchMaterial(board: Board, color: Color): bool =
  ## Tests if a color has more pieces than promotions allow.
  let ours = board.byColor[color]
  let promoted =
    max((ours and board.kings).len - 1, 0) +
    max((ours and board.queens).len - 1, 0) +
    max((ours and board.rooks).len - 2, 0) +
    max((ours and board.knights).len - 2, 0) +
    max((ours and board.bishops and bbLightSquares).len - 1, 0) +
    max((ours and board.bishops and bbDarkSquares).len - 1, 0)
  (ours and board.pawns).len + promoted > 8

func hasImpossibleCheck(board: Board): bool =
  ## Tests if the last move cannot have given the check, if there is one.
  let checkers = board.checkers
  if checkers == bbEmpty:
    return false
  let kings = board.pieces(King, board.turn)

  # Only one checker can be the piece that moved, and the pieces that do not
  # slide cannot give a discovered check.
  if (checkers and (board.pawns or board.knights or board.kings)).len > 1:
    return true

  if board.epSquare.isSome and board.hasValidEpSquare:
    # The pawn gives check, or was the only piece in the way before it moved.
    let epSquare = board.epSquare.get
    let pawn = board.epPawnSquare(epSquare)
    if checkers.len > 1:
      return true
    if checkers.msb == pawn:
      return false
    let occupied = (board.occupied and not bbSquares[pawn]) or
      bbSquares[board.epOrigin(epSquare)]
    result = false
    for king in kings:
      if board.isAttackedBy(opponent(board.turn), king, occupied):
        return true
  else:
    # A move can give two checks at once, but not on the same line.
    result = checkers.len > 2 or
      (checkers.len == 2 and
        (ray(checkers.lsb, checkers.msb) and kings) != bbEmpty)

func status*(board: Board): set[Status] =
  ## Gets the reasons why the position is invalid.
  ##
  ## The position is valid if there are none. It may still be impossible to
  ## reach in a game.
  result = {}
  if board.occupied == bbEmpty:
    result.incl(Status.EmptyBoard)
  if (board.pawns and bbBackranks) != bbEmpty:
    result.incl(Status.PawnsOnBackrank)
  if board.castlingRights != board.cleanCastlingRights:
    result.incl(Status.InvalidCastlingRights)
  if not board.hasValidEpSquare:
    result.incl(Status.InvalidEpSquare)
  if board.wasIntoCheck:
    result.incl(Status.OppositeCheck)
  if board.hasImpossibleCheck:
    result.incl(Status.ImpossibleCheck)

  for color in Color:
    let kings = board.pieces(King, color)
    if kings == bbEmpty:
      result.incl(Status.MissingKing)
    elif kings.len > 1:
      result.incl(Status.TooManyKings)
    if board.hasTooMuchMaterial(color):
      result.incl(Status.TooMuchMaterial)

func isValid*(board: Board): bool =
  ## Tests if there is nothing wrong with the position. See `status`.
  board.status == {}
