## A chess board with game state, rules and a move stack.

import std/[algorithm, bitops, math, options, parseutils, strutils, tables]
import regex
import ./baseboard
import ./move
import ./status
import ./outcome
import ./zobrist
import ./private/parsing
export baseboard, move, status, outcome

const startingFen* = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
  ## The FEN for the standard chess starting position.

type
  EnPassantMode* {.pure.} = enum
    ## How en passant squares are included in FEN and EPD output.
    Legal
      ## Include the en passant square only if the capture is legal.
    Fen
      ## Include the en passant square after every double pawn push.
    Xfen
      ## Include the en passant square if the capture is pseudo-legal.

type
  EpdValueKind* {.pure.} = enum
    ## The kind of an EPD operation operand.
    Empty
    Text
    Integer
    Decimal
    SingleMove
    MoveList

  EpdValue* = object
    ## The operand of an EPD operation.
    case kind*: EpdValueKind
    of Empty: discard
    of Text: text*: string
    of Integer: integer*: int
    of Decimal: decimal*: float
    of SingleMove: move*: Move
    of MoveList: moves*: seq[Move]

  EpdOperations* = OrderedTable[string, EpdValue]
    ## The operations of an EPD, keyed by opcode.

type
  Board* = object
    ## A chess board with turn, castling rights, an en passant square,
    ## move counters, a move stack and the standard chess rules.
    ##
    ## The default value of a `Board` is an empty board with black to move.
    ## Use `initBoard` for a usable board.
    pawns*: Bitboard
    knights*: Bitboard
    bishops*: Bitboard
    rooks*: Bitboard
    queens*: Bitboard
    kings*: Bitboard
    occupiedCo*: array[Color, Bitboard]
    occupied*: Bitboard
    promoted*: Bitboard
    turn*: Color
    castlingRights*: Bitboard
    epSquare*: Option[Square]
    halfmoveClock*: int
    fullmoveNumber*: int
    chess960*: bool
    moveStack*: seq[Move]
    stack: seq[BoardState]
    zobristHash: uint64

  BoardState = object
    ## A snapshot of the state before a move, used to undo it.
    pawns, knights, bishops, rooks, queens, kings: Bitboard
    occupiedWhite, occupiedBlack, occupied, promoted: Bitboard
    turn: Color
    castlingRights: Bitboard
    epSquare: Option[Square]
    halfmoveClock: int
    fullmoveNumber: int
    zobristHash: uint64

func save(board: Board): BoardState =
  result.pawns = board.pawns
  result.knights = board.knights
  result.bishops = board.bishops
  result.rooks = board.rooks
  result.queens = board.queens
  result.kings = board.kings
  result.occupiedWhite = board.occupiedCo[Color.White]
  result.occupiedBlack = board.occupiedCo[Color.Black]
  result.occupied = board.occupied
  result.promoted = board.promoted
  result.turn = board.turn
  result.castlingRights = board.castlingRights
  result.epSquare = board.epSquare
  result.halfmoveClock = board.halfmoveClock
  result.fullmoveNumber = board.fullmoveNumber
  result.zobristHash = board.zobristHash

func restore(board: var Board, state: BoardState) =
  board.pawns = state.pawns
  board.knights = state.knights
  board.bishops = state.bishops
  board.rooks = state.rooks
  board.queens = state.queens
  board.kings = state.kings
  board.occupiedCo[Color.White] = state.occupiedWhite
  board.occupiedCo[Color.Black] = state.occupiedBlack
  board.occupied = state.occupied
  board.promoted = state.promoted
  board.turn = state.turn
  board.castlingRights = state.castlingRights
  board.epSquare = state.epSquare
  board.halfmoveClock = state.halfmoveClock
  board.fullmoveNumber = state.fullmoveNumber
  board.zobristHash = state.zobristHash

func base(board: Board): BaseBoard =
  ## Gets the piece placement of the board as a `BaseBoard`.
  result.pawns = board.pawns
  result.knights = board.knights
  result.bishops = board.bishops
  result.rooks = board.rooks
  result.queens = board.queens
  result.kings = board.kings
  result.occupiedCo = board.occupiedCo
  result.occupied = board.occupied
  result.promoted = board.promoted

func setBase(board: var Board, placement: BaseBoard) =
  board.pawns = placement.pawns
  board.knights = placement.knights
  board.bishops = placement.bishops
  board.rooks = placement.rooks
  board.queens = placement.queens
  board.kings = placement.kings
  board.occupiedCo = placement.occupiedCo
  board.occupied = placement.occupied
  board.promoted = placement.promoted

func epZobristContribution(board: Board): uint64 =
  ## The en passant contribution to the hash, included only if a pawn could
  ## pseudo-legally capture en passant.
  if board.epSquare.isSome:
    let epSquare = board.epSquare.get
    let capturers = board.pawns and board.occupiedCo[board.turn] and
      bbPawnAttacks[opponent(board.turn)][epSquare]
    if (bbSquares[epSquare] and board.occupied) == 0 and capturers != bbEmpty:
      return zobristEpKeys[squareFile(epSquare)]
  0'u64

func computeZobrist*(board: Board): uint64 =
  ## Computes the Zobrist hash of the position from scratch.
  let placement = base(board)
  for color in Color:
    for pieceType in PieceType:
      for square in scanForward(piecesMask(placement, pieceType, color)):
        result = result xor zobristPieceKeys[color][pieceType][square]
  if board.turn == Color.Black:
    result = result xor zobristTurnKey
  for square in scanForward(board.castlingRights):
    result = result xor zobristCastlingKeys[square]
  result = result xor epZobristContribution(board)

func zobrist*(board: Board): uint64 =
  ## Gets the incrementally maintained Zobrist hash of the position.
  ##
  ## The hash includes the side to move, the raw castling rights and the en
  ## passant file if a pawn could pseudo-legally capture en passant. It is
  ## maintained by `push` and `pop` and by the provided mutators, so do not
  ## modify the board fields directly.
  board.zobristHash

func initBoard*(chess960 = false): Board =
  ## Creates a board in the standard starting position.
  setBase(result, initBaseBoard())
  result.turn = Color.White
  result.castlingRights = bbCorners
  result.fullmoveNumber = 1
  result.chess960 = chess960
  result.zobristHash = computeZobrist(result)

func initEmptyBoard*(chess960 = false): Board =
  ## Creates an empty board with white to move.
  result.turn = Color.White
  result.fullmoveNumber = 1
  result.chess960 = chess960
  result.zobristHash = computeZobrist(result)

func clearStack*(board: var Board) =
  ## Clears the move stack.
  board.moveStack = @[]
  board.stack = @[]

func resetBoard*(board: var Board) =
  ## Puts the pieces back in the starting position and clears the move stack.
  setBase(board, initBaseBoard())
  clearStack(board)
  board.zobristHash = computeZobrist(board)

func clearBoard*(board: var Board) =
  ## Removes all pieces from the board and clears the move stack.
  setBase(board, BaseBoard())
  clearStack(board)
  board.zobristHash = computeZobrist(board)

func reset*(board: var Board) =
  ## Restores the starting position.
  board.turn = Color.White
  board.castlingRights = bbCorners
  board.epSquare = none(Square)
  board.halfmoveClock = 0
  board.fullmoveNumber = 1
  resetBoard(board)

func clear*(board: var Board) =
  ## Clears the board. White to move, no castling rights, counters reset.
  ##
  ## In order to be in a valid state, at least kings need to be put back on
  ## the board.
  board.turn = Color.White
  board.castlingRights = bbEmpty
  board.epSquare = none(Square)
  board.halfmoveClock = 0
  board.fullmoveNumber = 1
  clearBoard(board)

func root*(board: Board): Board =
  ## Gets a copy of the root position, without the move stack.
  if board.stack.len > 0:
    result = initEmptyBoard(board.chess960)
    restore(result, board.stack[0])
  else:
    result = board
    clearStack(result)

func ply*(board: Board): int =
  ## Gets the number of half-moves since the start of the game, as indicated
  ## by `fullmoveNumber` and `turn`.
  2 * (board.fullmoveNumber - 1) + (if board.turn == Color.Black: 1 else: 0)

func pieceCount*(board: Board): int = pieceCount(base(board))

func piecesMask*(board: Board, pieceType: PieceType,
                 color: Color): Bitboard =
  piecesMask(base(board), pieceType, color)

func pieces*(board: Board, pieceType: PieceType, color: Color): SquareSet =
  pieces(base(board), pieceType, color)

func pieceTypeAt*(board: Board, square: Square): Option[PieceType] =
  pieceTypeAt(base(board), square)

func colorAt*(board: Board, square: Square): Option[Color] =
  colorAt(base(board), square)

func pieceAt*(board: Board, square: Square): Option[Piece] =
  pieceAt(base(board), square)

func king*(board: Board, color: Color): Option[Square] =
  king(base(board), color)

func attacksMask*(board: Board, square: Square): Bitboard =
  attacksMask(base(board), square)

func attacks*(board: Board, square: Square): SquareSet =
  attacks(base(board), square)

func attackersMask*(board: Board, color: Color, square: Square,
                    occupied: Bitboard): Bitboard =
  attackersMask(base(board), color, square, occupied)

func attackersMask*(board: Board, color: Color, square: Square): Bitboard =
  attackersMask(base(board), color, square)

func attackers*(board: Board, color: Color, square: Square): SquareSet =
  attackers(base(board), color, square)

func attackers*(board: Board, color: Color, square: Square,
                occupied: Bitboard): SquareSet =
  attackers(base(board), color, square, occupied)

func isAttackedBy*(board: Board, color: Color, square: Square): bool =
  isAttackedBy(base(board), color, square)

func isAttackedBy*(board: Board, color: Color, square: Square,
                   occupied: Bitboard): bool =
  isAttackedBy(base(board), color, square, occupied)

func pinMask*(board: Board, color: Color, square: Square): Bitboard =
  pinMask(base(board), color, square)

func pin*(board: Board, color: Color, square: Square): SquareSet =
  pin(base(board), color, square)

func isPinned*(board: Board, color: Color, square: Square): bool =
  isPinned(base(board), color, square)

func boardFen*(board: Board, promoted = false): string =
  boardFen(base(board), promoted)

func chess960Pos*(board: Board): Option[int] =
  chess960Pos(base(board))

func `$`*(board: Board): string =
  $base(board)

func unicode*(board: Board, invertColor = false, borders = false,
              emptySquare = "⭘", orientation = Color.White): string =
  unicode(base(board), invertColor, borders, emptySquare, orientation)

iterator pieceMap*(board: Board, mask: Bitboard = bbAll):
    tuple[square: Square, piece: Piece] =
  ## Yields the pieces on the board with their squares, from high to low.
  for square in scanReversed(board.occupied and mask):
    yield (square, pieceAt(board, square).get)

func isVariantEnd*(board: Board): bool =
  ## Checks if the game is over by a variant rule. Always false for
  ## standard chess.
  false

func isVariantLoss*(board: Board): bool = false

func isVariantWin*(board: Board): bool = false

func isVariantDraw*(board: Board): bool = false

func cleanCastling(board: Board, chess960: bool): Bitboard =
  let castling = board.castlingRights and board.rooks
  var whiteCastling = castling and bbRank1 and board.occupiedCo[Color.White]
  var blackCastling = castling and bbRank8 and board.occupiedCo[Color.Black]

  if not chess960:
    # The rooks must be on a1, h1, a8 or h8, and the kings on e1 or e8.
    whiteCastling = whiteCastling and (bbA1 or bbH1)
    blackCastling = blackCastling and (bbA8 or bbH8)

    if king(board, Color.White) != some(Square.E1):
      whiteCastling = bbEmpty
    if king(board, Color.Black) != some(Square.E8):
      blackCastling = bbEmpty

    return whiteCastling or blackCastling

  # There must be a unique king on the back rank.
  let whiteKing = king(board, Color.White)
  let blackKing = king(board, Color.Black)
  let whiteKingBit =
    if whiteKing.isSome and squareRank(whiteKing.get) == 0:
      fastLog2(bbSquares[whiteKing.get])
    else:
      -1
  let blackKingBit =
    if blackKing.isSome and squareRank(blackKing.get) == 7:
      fastLog2(bbSquares[blackKing.get])
    else:
      -1

  if whiteKingBit < 0:
    whiteCastling = bbEmpty
  if blackKingBit < 0:
    blackCastling = bbEmpty

  # There are only two ways of castling, a-side and h-side, and the king
  # must be between the rooks.
  var whiteASide = whiteCastling and (0'u64 - whiteCastling)
  var whiteHSide =
    if whiteCastling != bbEmpty: bbSquares[Square(fastLog2(whiteCastling))]
    else: bbEmpty

  if whiteASide != bbEmpty and fastLog2(whiteASide) > whiteKingBit:
    whiteASide = bbEmpty
  if whiteHSide != bbEmpty and fastLog2(whiteHSide) < whiteKingBit:
    whiteHSide = bbEmpty

  var blackASide = blackCastling and (0'u64 - blackCastling)
  var blackHSide =
    if blackCastling != bbEmpty: bbSquares[Square(fastLog2(blackCastling))]
    else: bbEmpty

  if blackASide != bbEmpty and fastLog2(blackASide) > blackKingBit:
    blackASide = bbEmpty
  if blackHSide != bbEmpty and fastLog2(blackHSide) < blackKingBit:
    blackHSide = bbEmpty

  blackASide or blackHSide or whiteASide or whiteHSide

func cleanCastlingRights*(board: Board): Bitboard =
  ## Gets valid castling rights filtered from `castlingRights`.
  ##
  ## While the move stack is not empty, `castlingRights` are assumed to have
  ## been validated already.
  if board.stack.len > 0:
    board.castlingRights
  else:
    cleanCastling(board, board.chess960)

func hasCastlingRights*(board: Board, color: Color): bool =
  ## Checks if the given side has castling rights.
  let backrank = if color == Color.White: bbRank1 else: bbRank8
  (cleanCastlingRights(board) and backrank) != bbEmpty

func hasKingsideCastlingRights*(board: Board, color: Color): bool =
  ## Checks if the given side has kingside (h-side) castling rights.
  let backrank = if color == Color.White: bbRank1 else: bbRank8
  let kingMask = board.kings and board.occupiedCo[color] and backrank
  if kingMask == bbEmpty:
    return false

  var castlingRights = cleanCastlingRights(board) and backrank
  while castlingRights != bbEmpty:
    let rook = castlingRights and (0'u64 - castlingRights)
    if rook > kingMask:
      return true
    castlingRights = castlingRights and (castlingRights - 1)

  false

func hasQueensideCastlingRights*(board: Board, color: Color): bool =
  ## Checks if the given side has queenside (a-side) castling rights.
  let backrank = if color == Color.White: bbRank1 else: bbRank8
  let kingMask = board.kings and board.occupiedCo[color] and backrank
  if kingMask == bbEmpty:
    return false

  var castlingRights = cleanCastlingRights(board) and backrank
  while castlingRights != bbEmpty:
    let rook = castlingRights and (0'u64 - castlingRights)
    if rook < kingMask:
      return true
    castlingRights = castlingRights and (castlingRights - 1)

  false

func hasChess960CastlingRights*(board: Board): bool =
  ## Checks if there are castling rights that are only possible in Chess960.
  let castling = cleanCastling(board, true)

  # Standard chess castling rights can only be on the standard
  # starting rook squares.
  if (castling and not bbCorners) != bbEmpty:
    return true

  # If there are any castling rights in standard chess, the king must be
  # on e1 or e8.
  if (castling and bbRank1) != bbEmpty and
      (board.occupiedCo[Color.White] and board.kings and bbE1) == bbEmpty:
    return true
  if (castling and bbRank8) != bbEmpty and
      (board.occupiedCo[Color.Black] and board.kings and bbE8) == bbEmpty:
    return true

  false

func validCastlingFen(castlingFen: string): bool =
  if castlingFen == "-":
    return true

  var upper = 0
  var lower = 0
  var seenLower = false
  for c in castlingFen:
    if c in {'K', 'Q'} or c in {'A'..'H'}:
      if seenLower:
        return false
      inc upper
    elif c in {'k', 'q'} or c in {'a'..'h'}:
      seenLower = true
      inc lower
    else:
      return false
    if upper > 2 or lower > 2:
      return false

  upper + lower > 0

func setCastlingFenUnchecked(board: var Board,
                             castlingFen: string): Result[void, string] =
  if castlingFen == "" or castlingFen == "-":
    board.castlingRights = bbEmpty
    return ok()

  if not validCastlingFen(castlingFen):
    return err("invalid castling fen: " & castlingFen)

  board.castlingRights = bbEmpty

  for flag in castlingFen:
    let color = if flag in {'A'..'Z'}: Color.White else: Color.Black
    let backrank = if color == Color.White: bbRank1 else: bbRank8
    let rooks = board.occupiedCo[color] and board.rooks and backrank
    let kingSquare = king(board, color)

    if flag in {'q', 'Q'}:
      # Select the leftmost rook.
      if kingSquare.isSome and rooks != bbEmpty and
          lsb(rooks).get < kingSquare.get:
        board.castlingRights =
          board.castlingRights or (rooks and (0'u64 - rooks))
      else:
        board.castlingRights = board.castlingRights or (bbFileA and backrank)
    elif flag in {'k', 'K'}:
      # Select the rightmost rook.
      let rook = msb(rooks)
      if kingSquare.isSome and rook.isSome and kingSquare.get < rook.get:
        board.castlingRights = board.castlingRights or bbSquares[rook.get]
      else:
        board.castlingRights = board.castlingRights or (bbFileH and backrank)
    else:
      # A file letter selects the rook on that file.
      let file = ord(flag.toLowerAscii) - ord('a')
      board.castlingRights =
        board.castlingRights or (bbFiles[FileIndex(file)] and backrank)

  board.zobristHash = computeZobrist(board)
  ok()

func setCastlingFen*(board: var Board, castlingFen: string): Result[void, string] =
  ## Sets the castling rights from a string in FEN notation, like `Qqk` or
  ## `HAha`, and clears the move stack.
  ? setCastlingFenUnchecked(board, castlingFen)
  clearStack(board)
  ok()

func castlingShredderFen*(board: Board): string =
  ## Gets the castling part of a FEN in Shredder notation, like `HAha`.
  let castling = cleanCastlingRights(board)
  if castling == bbEmpty:
    return "-"

  var parts: seq[string]
  for square in scanReversed(castling and bbRank1):
    parts.add(fileName(squareFile(square)).toUpperAscii)
  for square in scanReversed(castling and bbRank8):
    parts.add(fileName(squareFile(square)))
  parts.join()

func castlingXfen*(board: Board): string =
  ## Gets the castling part of a FEN in X-FEN notation, like `KQkq`.
  var parts: seq[string]

  for color in [Color.White, Color.Black]:
    let kingSquare = king(board, color)
    if kingSquare.isNone:
      continue

    let kingFile = squareFile(kingSquare.get)
    let backrank = if color == Color.White: bbRank1 else: bbRank8

    for rookSquare in scanReversed(cleanCastlingRights(board) and backrank):
      let rookFile = squareFile(rookSquare)
      let aSide = rookFile < kingFile

      let otherRooks = board.occupiedCo[color] and board.rooks and backrank and
        not bbSquares[rookSquare]

      var useFileLetter = false
      for other in scanReversed(otherRooks):
        if (squareFile(other) < rookFile) == aSide:
          useFileLetter = true
          break

      let ch =
        if useFileLetter: fileName(rookFile)
        elif aSide: "q"
        else: "k"
      parts.add(if color == Color.White: ch.toUpperAscii else: ch)

  if parts.len > 0: parts.join() else: "-"

func isEnPassant*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move is an en passant capture.
  board.epSquare == some(move.toSquare) and
    (board.pawns and bbSquares[move.fromSquare]) != bbEmpty and
    abs(move.toSquare.ord - move.fromSquare.ord) in {7, 9} and
    (board.occupied and bbSquares[move.toSquare]) == bbEmpty

func isCapture*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move is a capture.
  let touched = bbSquares[move.fromSquare] xor bbSquares[move.toSquare]
  (touched and board.occupiedCo[opponent(board.turn)]) != bbEmpty or
    isEnPassant(board, move)

func isZeroing*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move is a capture or pawn move.
  let touched = bbSquares[move.fromSquare] xor bbSquares[move.toSquare]
  (touched and board.pawns) != bbEmpty or
    (touched and board.occupiedCo[opponent(board.turn)]) != bbEmpty or
    move.drop == some(PieceType.Pawn)

func reducesCastlingRights(board: Board, move: Move): bool =
  let castling = cleanCastlingRights(board)
  let touched = bbSquares[move.fromSquare] xor bbSquares[move.toSquare]
  (touched and castling) != bbEmpty or
    ((castling and bbRank1) != bbEmpty and
      (touched and board.kings and board.occupiedCo[Color.White]) != bbEmpty) or
    ((castling and bbRank8) != bbEmpty and
      (touched and board.kings and board.occupiedCo[Color.Black]) != bbEmpty)

func isCastling*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move is a castling move.
  if (board.kings and bbSquares[move.fromSquare]) != bbEmpty:
    let diff = squareFile(move.fromSquare) - squareFile(move.toSquare)
    return abs(diff) > 1 or
      (board.rooks and board.occupiedCo[board.turn] and
        bbSquares[move.toSquare]) != bbEmpty
  false

func isKingsideCastling*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move is a kingside castling move.
  isCastling(board, move) and squareFile(move.toSquare) > squareFile(move.fromSquare)

func isQueensideCastling*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move is a queenside castling move.
  isCastling(board, move) and squareFile(move.toSquare) < squareFile(move.fromSquare)

func checkersMask*(board: Board): Bitboard =
  ## Gets a bitboard of the pieces currently giving check.
  let placement = base(board)
  for king in scanReversed(board.kings and board.occupiedCo[board.turn]):
    result = result or attackersMask(placement, opponent(board.turn), king)

func checkers*(board: Board): SquareSet =
  ## Gets the set of pieces currently giving check.
  SquareSet(checkersMask(board))

func isCheck*(board: Board): bool =
  ## Checks if the current side to move is in check.
  checkersMask(board) != bbEmpty

func wasIntoCheck*(board: Board): bool =
  ## Checks if the side that made the last move was in check.
  let kings = board.kings and board.occupiedCo[opponent(board.turn)]
  for king in scanReversed(kings):
    if isAttackedBy(board, board.turn, king):
      return true
  false

func removePiece(board: var Board, square: Square): Option[PieceType] =
  ## Removes the piece from a square, without touching the move stack.
  let mask = bbSquares[square]

  if (board.occupied and mask) == 0:
    return none(PieceType)

  let color =
    if (board.occupiedCo[Color.White] and mask) != 0: Color.White
    else: Color.Black

  var pieceType: PieceType
  if (board.pawns and mask) != 0:
    board.pawns = board.pawns and not mask
    pieceType = PieceType.Pawn
  elif (board.knights and mask) != 0:
    board.knights = board.knights and not mask
    pieceType = PieceType.Knight
  elif (board.bishops and mask) != 0:
    board.bishops = board.bishops and not mask
    pieceType = PieceType.Bishop
  elif (board.rooks and mask) != 0:
    board.rooks = board.rooks and not mask
    pieceType = PieceType.Rook
  elif (board.queens and mask) != 0:
    board.queens = board.queens and not mask
    pieceType = PieceType.Queen
  else:
    board.kings = board.kings and not mask
    pieceType = PieceType.King

  result = some(pieceType)
  board.zobristHash = board.zobristHash xor
    zobristPieceKeys[color][pieceType][square]
  board.occupied = board.occupied and not mask
  board.occupiedCo[Color.White] = board.occupiedCo[Color.White] and not mask
  board.occupiedCo[Color.Black] = board.occupiedCo[Color.Black] and not mask
  board.promoted = board.promoted and not mask

func setPiece(board: var Board, square: Square, pieceType: PieceType,
              color: Color, promoted = false) =
  ## Puts a piece on a square, without touching the move stack.
  discard removePiece(board, square)

  let mask = bbSquares[square]
  case pieceType
  of PieceType.Pawn: board.pawns = board.pawns or mask
  of PieceType.Knight: board.knights = board.knights or mask
  of PieceType.Bishop: board.bishops = board.bishops or mask
  of PieceType.Rook: board.rooks = board.rooks or mask
  of PieceType.Queen: board.queens = board.queens or mask
  of PieceType.King: board.kings = board.kings or mask
  board.zobristHash = board.zobristHash xor
    zobristPieceKeys[color][pieceType][square]
  board.occupied = board.occupied or mask
  board.occupiedCo[color] = board.occupiedCo[color] or mask
  if promoted:
    board.promoted = board.promoted or mask

func removePieceAt*(board: var Board, square: Square): Option[Piece] {.discardable.} =
  ## Removes the piece from a square and clears the move stack.
  result = pieceAt(board, square)
  if result.isSome:
    discard removePiece(board, square)
    clearStack(board)
    board.zobristHash = computeZobrist(board)

func setPieceAt*(board: var Board, square: Square, piece: Piece,
                 promoted = false) =
  ## Puts a piece on a square and clears the move stack.
  discard removePiece(board, square)
  setPiece(board, square, piece.pieceType, piece.color, promoted)
  clearStack(board)
  board.zobristHash = computeZobrist(board)

func setBoardFen*(board: var Board, fen: string): Result[void, string] =
  ## Parses the board part of a FEN, puts the pieces on the board and
  ## clears the move stack.
  var placement = BaseBoard()
  ? setBoardFen(placement, fen)
  setBase(board, placement)
  clearStack(board)
  board.zobristHash = computeZobrist(board)
  ok()

func setPieceMap*(board: var Board, pieces: openArray[(Square, Piece)]) =
  ## Replaces all pieces on the board and clears the move stack.
  var placement = BaseBoard()
  setPieceMap(placement, pieces)
  setBase(board, placement)
  clearStack(board)
  board.zobristHash = computeZobrist(board)

func setChess960Pos*(board: var Board, scharnagl: int) =
  ## Puts the pieces of a Chess960 starting position on the board and
  ## clears the move stack.
  var placement = BaseBoard()
  placement.setChess960Pos(scharnagl)
  setBase(board, placement)
  board.chess960 = true
  board.turn = Color.White
  board.castlingRights = board.rooks
  board.epSquare = none(Square)
  board.halfmoveClock = 0
  board.fullmoveNumber = 1
  clearStack(board)
  board.zobristHash = computeZobrist(board)

func fromChess960(board: Board, chess960: bool, fromSquare, toSquare: Square,
                  promotion: Option[PieceType] = none(PieceType),
                  drop: Option[PieceType] = none(PieceType)): Move =
  ## Normalizes a move between the king and a rook to standard castling
  ## notation, if `chess960` is false.
  if not chess960 and promotion.isNone and drop.isNone:
    if fromSquare == Square.E1 and (board.kings and bbE1) != bbEmpty:
      if toSquare == Square.H1:
        return Move(fromSquare: Square.E1, toSquare: Square.G1)
      elif toSquare == Square.A1:
        return Move(fromSquare: Square.E1, toSquare: Square.C1)
    elif fromSquare == Square.E8 and (board.kings and bbE8) != bbEmpty:
      if toSquare == Square.H8:
        return Move(fromSquare: Square.E8, toSquare: Square.G8)
      elif toSquare == Square.A8:
        return Move(fromSquare: Square.E8, toSquare: Square.C8)

  Move(fromSquare: fromSquare, toSquare: toSquare, promotion: promotion,
       drop: drop)

func fromChess960*(board: Board, fromSquare, toSquare: Square,
                   promotion: Option[PieceType] = none(PieceType),
                   drop: Option[PieceType] = none(PieceType)): Move =
  ## Normalizes a move between the king and a rook using the notation mode of
  ## the board.
  fromChess960(board, board.chess960, fromSquare, toSquare, promotion, drop)

func toChess960(board: Board, move: Move): Move =
  ## Normalizes a castling move to the king-takes-rook notation used
  ## internally.
  if move.fromSquare == Square.E1 and (board.kings and bbE1) != bbEmpty:
    if move.toSquare == Square.G1 and (board.rooks and bbG1) == bbEmpty:
      return Move(fromSquare: Square.E1, toSquare: Square.H1)
    elif move.toSquare == Square.C1 and (board.rooks and bbC1) == bbEmpty:
      return Move(fromSquare: Square.E1, toSquare: Square.A1)
  elif move.fromSquare == Square.E8 and (board.kings and bbE8) != bbEmpty:
    if move.toSquare == Square.G8 and (board.rooks and bbG8) == bbEmpty:
      return Move(fromSquare: Square.E8, toSquare: Square.H8)
    elif move.toSquare == Square.C8 and (board.rooks and bbC8) == bbEmpty:
      return Move(fromSquare: Square.E8, toSquare: Square.A8)

  move

func attackedForKing(board: Board, path, occupied: Bitboard): bool =
  let placement = base(board)
  for square in scanReversed(path):
    if attackersMask(placement, opponent(board.turn), square, occupied) != bbEmpty:
      return true
  false

iterator generateCastlingMoves*(board: Board, fromMask: Bitboard = bbAll,
                                toMask: Bitboard = bbAll): Move =
  ## Yields the legal castling moves.
  let backrank = if board.turn == Color.White: bbRank1 else: bbRank8
  let candidates = cleanCastlingRights(board) and backrank and toMask

  if candidates != bbEmpty and not board.isVariantEnd:
    var kingMask = board.occupiedCo[board.turn] and board.kings and backrank and
      fromMask
    kingMask = kingMask and (0'u64 - kingMask)
    if kingMask != bbEmpty:
      let kingSquare = Square(fastLog2(kingMask))

      for candidate in scanReversed(candidates):
        let rook = bbSquares[candidate]
        let aSide = rook < kingMask

        let kingTo = backrank and (if aSide: bbFileC else: bbFileG)
        let rookTo = backrank and (if aSide: bbFileD else: bbFileF)

        let kingPath = between(kingSquare, Square(fastLog2(kingTo)))
        let rookPath = between(candidate, Square(fastLog2(rookTo)))

        let blocked = (board.occupied xor kingMask xor rook) and
          (kingPath or rookPath or kingTo or rookTo)
        if blocked == bbEmpty and
           not attackedForKing(board, kingPath or kingMask,
                               board.occupied xor kingMask) and
           not attackedForKing(board, kingTo,
                               board.occupied xor kingMask xor rook xor rookTo):
          yield fromChess960(board, kingSquare, candidate)

iterator generatePseudoLegalEp*(board: Board, fromMask: Bitboard = bbAll,
                                toMask: Bitboard = bbAll): Move =
  ## Yields the pseudo-legal en passant captures.
  if board.epSquare.isSome:
    let epSquare = board.epSquare.get

    if (bbSquares[epSquare] and toMask) != bbEmpty and
        (bbSquares[epSquare] and board.occupied) == bbEmpty:
      let capturers = board.pawns and board.occupiedCo[board.turn] and
        fromMask and bbPawnAttacks[opponent(board.turn)][epSquare] and
        (if board.turn == Color.White: bbRank5 else: bbRank4)

      for capturer in scanReversed(capturers):
        yield Move(fromSquare: capturer, toSquare: epSquare)

func sliderBlockers(board: Board, king: Square): Bitboard =
  ## Gets the pieces of the side to move that block a sliding attack on the
  ## king.
  let rooksAndQueens = board.rooks or board.queens
  let bishopsAndQueens = board.bishops or board.queens

  let snipers = (rankAttacks(king, bbEmpty) and rooksAndQueens) or
    (fileAttacks(king, bbEmpty) and rooksAndQueens) or
    (diagonalAttacks(king, bbEmpty) and bishopsAndQueens)

  result = bbEmpty
  for sniper in scanReversed(snipers and board.occupiedCo[opponent(board.turn)]):
    let blockers = between(king, sniper) and board.occupied

    # Add to blockers if there is exactly one piece in between.
    if blockers != bbEmpty and bbSquares[Square(fastLog2(blockers))] == blockers:
      result = result or blockers

  result = result and board.occupiedCo[board.turn]

func epSkewered(board: Board, king, capturer: Square): bool =
  ## Handles the special case where the king would be in check if the
  ## pawn and its capturer disappeared from the rank.
  let epSquare = board.epSquare.get
  let lastDouble =
    Square(epSquare.ord + (if board.turn == Color.White: -8 else: 8))

  let occupancy = (board.occupied and not bbSquares[lastDouble] and
    not bbSquares[capturer]) or bbSquares[epSquare]

  # Horizontal attack on the fifth or fourth rank.
  let horizontalAttackers =
    board.occupiedCo[opponent(board.turn)] and (board.rooks or board.queens)
  if (rankAttacks(king, occupancy) and horizontalAttackers) != bbEmpty:
    return true

  # Diagonal skewers. These are not actually possible in a real game,
  # because if the latest double pawn move covered a diagonal attack,
  # then the other side would have been in check already.
  let diagonalAttackers =
    board.occupiedCo[opponent(board.turn)] and (board.bishops or board.queens)
  if (diagonalAttacks(king, occupancy) and diagonalAttackers) != bbEmpty:
    return true

  false

func isSafe(board: Board, king: Square, blockers: Bitboard, move: Move): bool =
  ## Checks if the king would be safe after the given move.
  if move.fromSquare == king:
    if isCastling(board, move):
      return true
    else:
      return not isAttackedBy(board, opponent(board.turn), move.toSquare)
  elif isEnPassant(board, move):
    return (pinMask(board, board.turn, move.fromSquare) and
        bbSquares[move.toSquare]) != bbEmpty and
      not epSkewered(board, king, move.fromSquare)
  else:
    return (blockers and bbSquares[move.fromSquare]) == bbEmpty or
      (ray(move.fromSquare, move.toSquare) and bbSquares[king]) != bbEmpty

iterator generateMoves(board: Board, fromMask, toMask: Bitboard,
                       king: Option[Square], blockers: Bitboard): Move =
  ## Yields the pseudo-legal moves. If a king and its slider blockers are
  ## given, only the legal moves are yielded.
  let placement = base(board)
  let ourPieces = board.occupiedCo[board.turn]

  # Piece moves.
  let nonPawns = ourPieces and not board.pawns and fromMask
  for fromSquare in scanReversed(nonPawns):
    var moves = attacksMask(placement, fromSquare) and not ourPieces and toMask
    if king.isSome and fromSquare == king.get:
      # The king must not move to an attacked square.
      for toSquare in scanReversed(moves):
        if attackersMask(placement, opponent(board.turn), toSquare) == bbEmpty:
          yield Move(fromSquare: fromSquare, toSquare: toSquare)
    else:
      if king.isSome and (blockers and bbSquares[fromSquare]) != bbEmpty:
        # Pinned pieces must stay aligned with the king.
        moves = moves and ray(king.get, fromSquare)
      for toSquare in scanReversed(moves):
        yield Move(fromSquare: fromSquare, toSquare: toSquare)

  # Castling moves.
  if (fromMask and board.kings) != bbEmpty:
    for move in generateCastlingMoves(board, fromMask, toMask):
      yield move

  # Pawn moves.
  var pawns = board.pawns and ourPieces and fromMask
  if pawns != bbEmpty:
    # Pawn captures.
    let targets = board.occupiedCo[opponent(board.turn)] and toMask
    let capturers =
      if board.turn == Color.White:
        pawns and (shiftDownLeft(targets) or shiftDownRight(targets))
      else:
        pawns and (shiftUpLeft(targets) or shiftUpRight(targets))

    for fromSquare in scanReversed(capturers):
      var moves = bbPawnAttacks[board.turn][fromSquare] and targets
      if king.isSome and (blockers and bbSquares[fromSquare]) != bbEmpty:
        moves = moves and ray(king.get, fromSquare)
      for toSquare in scanReversed(moves):
        if (bbSquares[toSquare] and bbBackranks) != bbEmpty:
          yield Move(fromSquare: fromSquare, toSquare: toSquare,
                     promotion: some(PieceType.Queen))
          yield Move(fromSquare: fromSquare, toSquare: toSquare,
                     promotion: some(PieceType.Rook))
          yield Move(fromSquare: fromSquare, toSquare: toSquare,
                     promotion: some(PieceType.Bishop))
          yield Move(fromSquare: fromSquare, toSquare: toSquare,
                     promotion: some(PieceType.Knight))
        else:
          yield Move(fromSquare: fromSquare, toSquare: toSquare)

    # Pinned pawns can only advance if they stay aligned with the king.
    if king.isSome:
      pawns = pawns and ((not blockers) or bbFiles[squareFile(king.get)])

    # Pawn advances.
    let singleMoves: Bitboard =
      if board.turn == Color.White:
        (pawns shl 8) and not board.occupied
      else:
        (pawns shr 8) and not board.occupied
    let doubleMoves: Bitboard =
      if board.turn == Color.White:
        (singleMoves shl 8) and not board.occupied and (bbRank3 or bbRank4)
      else:
        (singleMoves shr 8) and not board.occupied and (bbRank6 or bbRank5)
    let single = singleMoves and toMask
    let double = doubleMoves and toMask

    for toSquare in scanReversed(single):
      let fromSquare =
        Square(toSquare.ord + (if board.turn == Color.Black: 8 else: -8))
      if (bbSquares[toSquare] and bbBackranks) != bbEmpty:
        yield Move(fromSquare: fromSquare, toSquare: toSquare,
                   promotion: some(PieceType.Queen))
        yield Move(fromSquare: fromSquare, toSquare: toSquare,
                   promotion: some(PieceType.Rook))
        yield Move(fromSquare: fromSquare, toSquare: toSquare,
                   promotion: some(PieceType.Bishop))
        yield Move(fromSquare: fromSquare, toSquare: toSquare,
                   promotion: some(PieceType.Knight))
      else:
        yield Move(fromSquare: fromSquare, toSquare: toSquare)

    for toSquare in scanReversed(double):
      let fromSquare =
        Square(toSquare.ord + (if board.turn == Color.Black: 16 else: -16))
      yield Move(fromSquare: fromSquare, toSquare: toSquare)

    # En passant captures.
    if board.epSquare.isSome:
      for move in generatePseudoLegalEp(board, fromMask, toMask):
        if king.isNone or isSafe(board, king.get, blockers, move):
          yield move

iterator generatePseudoLegalMoves*(board: Board, fromMask: Bitboard = bbAll,
                                   toMask: Bitboard = bbAll): Move =
  ## Yields the pseudo-legal moves.
  for move in generateMoves(board, fromMask, toMask, none(Square), bbEmpty):
    yield move

iterator generatePseudoLegalCaptures*(board: Board,
                                      fromMask: Bitboard = bbAll,
                                      toMask: Bitboard = bbAll): Move =
  ## Yields the pseudo-legal captures.
  for move in generatePseudoLegalMoves(board, fromMask,
      toMask and board.occupiedCo[opponent(board.turn)]):
    yield move
  for move in generatePseudoLegalEp(board, fromMask, toMask):
    yield move

func quietTargetMask(board: Board): Bitboard =
  ## Target squares for non-capture moves. Castling rook squares are included
  ## because castling generation uses the rook square as its target, and the
  ## en passant square is excluded because en passant is a capture.
  let epMask =
    if board.epSquare.isSome: bbSquares[board.epSquare.get] else: bbEmpty
  let castling = board.cleanCastlingRights and board.occupiedCo[board.turn]
  ((not board.occupied) or castling) and not epMask

iterator generatePseudoLegalQuietMoves*(board: Board,
                                        fromMask: Bitboard = bbAll,
                                        toMask: Bitboard = bbAll): Move =
  ## Yields the pseudo-legal non-captures, including castling and non-capture
  ## promotions.
  for move in generatePseudoLegalMoves(board, fromMask,
      toMask and quietTargetMask(board)):
    yield move

iterator generateEvasions(board: Board, king: Square, checkers: Bitboard,
                          fromMask: Bitboard = bbAll,
                          toMask: Bitboard = bbAll): Move =
  ## Yields the pseudo-legal moves that evade a check.
  let sliders = checkers and (board.bishops or board.rooks or board.queens)

  var attacked = bbEmpty
  for checker in scanReversed(sliders):
    attacked = attacked or (ray(king, checker) and not bbSquares[checker])

  if (bbSquares[king] and fromMask) != bbEmpty:
    for toSquare in scanReversed(bbKingAttacks[king] and
        not board.occupiedCo[board.turn] and not attacked and toMask):
      yield Move(fromSquare: king, toSquare: toSquare)

  let checker = msb(checkers)
  if checker.isSome and bbSquares[checker.get] == checkers:
    # Capture or block a single checker.
    let target = between(king, checker.get) or checkers

    for move in generateMoves(board, not board.kings and fromMask,
        target and toMask, none(Square), bbEmpty):
      yield move

    # Capture the checking pawn en passant (but avoid yielding
    # duplicate moves).
    if board.epSquare.isSome and
        (bbSquares[board.epSquare.get] and target) == bbEmpty:
      let lastDouble = Square(board.epSquare.get.ord +
        (if board.turn == Color.White: -8 else: 8))
      if lastDouble == checker.get:
        for move in generatePseudoLegalEp(board, fromMask, toMask):
          yield move

func push*(board: var Board, move: Move) =
  ## Updates the position with the given move and puts it onto the move
  ## stack.
  ##
  ## Moves are not checked for legality. It is the caller's responsibility
  ## to ensure that the move is at least pseudo-legal or a null move.
  let move = toChess960(board, move)
  let oldEpKey = epZobristContribution(board)
  let oldRights = board.castlingRights
  let boardState = save(board)
  board.castlingRights = cleanCastlingRights(board)
  board.moveStack.add(fromChess960(board, move.fromSquare, move.toSquare,
                                   move.promotion, move.drop))
  board.stack.add(boardState)

  # Reset the en passant square.
  let epSquare = board.epSquare
  board.epSquare = none(Square)

  # Increment the move counters.
  inc board.halfmoveClock
  if board.turn == Color.Black:
    inc board.fullmoveNumber

  # A null move only swaps the turn.
  if move.isNull:
    discard
  elif move.drop.isSome:
    setPiece(board, move.toSquare, move.drop.get, board.turn)
  else:
    # Zero the half-move clock.
    if isZeroing(board, move):
      board.halfmoveClock = 0

    let fromBb = bbSquares[move.fromSquare]
    let toBb = bbSquares[move.toSquare]

    let wasPromotedPiece = (board.promoted and fromBb) != bbEmpty
    var promoted = wasPromotedPiece
    let movedPieceType = removePiece(board, move.fromSquare)
    doAssert movedPieceType.isSome,
      "push() expects move to be pseudo-legal, but got " & $move &
      " in " & board.boardFen()
    var pieceType = movedPieceType.get
    var captureSquare = move.toSquare
    var capturedPieceType = pieceTypeAt(board, captureSquare)

    # Update castling rights.
    board.castlingRights = board.castlingRights and not toBb and not fromBb
    if pieceType == PieceType.King and not wasPromotedPiece:
      if board.turn == Color.White:
        board.castlingRights = board.castlingRights and not bbRank1
      else:
        board.castlingRights = board.castlingRights and not bbRank8
    elif capturedPieceType == some(PieceType.King):
      if board.turn == Color.White and squareRank(move.toSquare) == 7:
        board.castlingRights = board.castlingRights and not bbRank8
      elif board.turn == Color.Black and squareRank(move.toSquare) == 0:
        board.castlingRights = board.castlingRights and not bbRank1

    # Handle special pawn moves.
    if pieceType == PieceType.Pawn:
      let diff = move.toSquare.ord - move.fromSquare.ord

      if diff == 16 and squareRank(move.fromSquare) == 1:
        board.epSquare = some(Square(move.fromSquare.ord + 8))
      elif diff == -16 and squareRank(move.fromSquare) == 6:
        board.epSquare = some(Square(move.fromSquare.ord - 8))
      elif epSquare.isSome and move.toSquare == epSquare.get and
          abs(diff) in {7, 9} and capturedPieceType.isNone:
        # Remove the pawn captured en passant.
        let down = if board.turn == Color.White: -8 else: 8
        captureSquare = Square(move.toSquare.ord + down)
        capturedPieceType = removePiece(board, captureSquare)

    # Promotion.
    if move.promotion.isSome:
      promoted = true
      pieceType = move.promotion.get

    # Castling.
    let castling = pieceType == PieceType.King and
      (board.occupiedCo[board.turn] and toBb) != bbEmpty
    if castling:
      let aSide = squareFile(move.toSquare) < squareFile(move.fromSquare)

      discard removePiece(board, move.fromSquare)
      discard removePiece(board, move.toSquare)

      let kingTo =
        if aSide:
          if board.turn == Color.White: Square.C1 else: Square.C8
        else:
          if board.turn == Color.White: Square.G1 else: Square.G8
      let rookTo =
        if aSide:
          if board.turn == Color.White: Square.D1 else: Square.D8
        else:
          if board.turn == Color.White: Square.F1 else: Square.F8
      setPiece(board, kingTo, PieceType.King, board.turn)
      setPiece(board, rookTo, PieceType.Rook, board.turn)

    # Put the piece on the target square.
    if not castling:
      setPiece(board, move.toSquare, pieceType, board.turn, promoted)

  # Swap the turn.
  board.turn = opponent(board.turn)
  board.zobristHash = board.zobristHash xor zobristTurnKey

  # Update the en passant and castling rights contributions.
  board.zobristHash = board.zobristHash xor oldEpKey xor
    epZobristContribution(board)
  for square in scanForward(oldRights xor board.castlingRights):
    board.zobristHash = board.zobristHash xor zobristCastlingKeys[square]

func pop*(board: var Board): Move =
  ## Restores the previous position and returns the last move from the stack.
  ##
  ## Raises `IndexDefect` if the move stack is empty.
  result = board.moveStack.pop()
  let state = board.stack.pop()
  restore(board, state)

func peek*(board: Board): Move =
  ## Gets the last move from the stack.
  ##
  ## Raises `IndexDefect` if the move stack is empty.
  board.moveStack[^1]

func isIntoCheckSlow(board: Board, move: Move): bool =
  ## Checks by making the move on a copy of the board.
  # Can not castle out of check.
  if isCastling(board, move) and board.isCheck:
    return true

  var copy = board
  copy.push(move)
  copy.wasIntoCheck

func isIntoCheck*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move would put your own king in check.
  let kings = board.kings and board.occupiedCo[board.turn]
  if kings == bbEmpty:
    return false
  elif (kings and (kings - 1'u64)) != bbEmpty:
    return isIntoCheckSlow(board, move)
  let king = Square(fastLog2(kings))

  # If already in check, look if the move is an evasion.
  let checkers = attackersMask(board, opponent(board.turn), king)
  if checkers != bbEmpty:
    var isEvasion = false
    for evasion in generateEvasions(board, king, checkers,
                                     bbSquares[move.fromSquare],
                                     bbSquares[move.toSquare]):
      if evasion == move:
        isEvasion = true
        break
    if not isEvasion:
      return true

  not isSafe(board, king, sliderBlockers(board, king), move)

iterator generateLegalMoves*(board: Board, fromMask: Bitboard = bbAll,
                             toMask: Bitboard = bbAll): Move =
  ## Yields the legal moves.
  ##
  ## The board is iterated by value, so it can be mutated while iterating.
  if not board.isVariantEnd:
    let kings = board.kings and board.occupiedCo[board.turn]
    if (kings and (kings - 1'u64)) != bbEmpty:
      # Multiple kings (invalid position). Slow but simple.
      for move in generatePseudoLegalMoves(board, fromMask, toMask):
        if not isIntoCheckSlow(board, move):
          yield move
    elif kings != bbEmpty:
      let king = Square(fastLog2(kings))
      let blockers = sliderBlockers(board, king)
      let checkers = attackersMask(board, opponent(board.turn), king)
      if checkers != bbEmpty:
        # Only moves of the king, moves of pinned pieces and en passant
        # captures can expose the king.
        var delicate = kings or blockers
        if board.epSquare.isSome:
          delicate = delicate or
            (bbPawnAttacks[opponent(board.turn)][board.epSquare.get] and
              board.pawns)

        for move in generateEvasions(board, king, checkers, fromMask, toMask):
          if (delicate and bbSquares[move.fromSquare]) == bbEmpty or
              isSafe(board, king, blockers, move):
            yield move
      else:
        for move in generateMoves(board, fromMask, toMask, some(king),
                                  blockers):
          yield move
    else:
      for move in generatePseudoLegalMoves(board, fromMask, toMask):
        yield move

iterator generateLegalEp*(board: Board, fromMask: Bitboard = bbAll,
                         toMask: Bitboard = bbAll): Move =
  ## Yields the legal en passant captures.
  if not board.isVariantEnd:
    for move in generatePseudoLegalEp(board, fromMask, toMask):
      if not isIntoCheck(board, move):
        yield move

func hasPseudoLegalEnPassant*(board: Board): bool =
  ## Checks if there is a pseudo-legal en passant capture.
  if board.epSquare.isNone:
    return false
  for move in generatePseudoLegalEp(board):
    return true
  false

func hasLegalEnPassant*(board: Board): bool =
  ## Checks if there is a legal en passant capture.
  if board.epSquare.isNone:
    return false
  for move in generateLegalEp(board):
    return true
  false

iterator generateLegalCaptures*(board: Board, fromMask: Bitboard = bbAll,
                                toMask: Bitboard = bbAll): Move =
  ## Yields the legal captures.
  for move in generateLegalMoves(board, fromMask,
      toMask and board.occupiedCo[opponent(board.turn)]):
    yield move
  for move in generateLegalEp(board, fromMask, toMask):
    yield move

iterator generateLegalQuietMoves*(board: Board,
                                  fromMask: Bitboard = bbAll,
                                  toMask: Bitboard = bbAll): Move =
  ## Yields the legal non-captures, including castling and non-capture
  ## promotions.
  for move in generateLegalMoves(board, fromMask,
      toMask and quietTargetMask(board)):
    yield move

iterator legalMoves*(board: Board): Move =
  ## Yields the legal moves.
  for move in generateLegalMoves(board):
    yield move

iterator pseudoLegalMoves*(board: Board): Move =
  ## Yields the pseudo-legal moves.
  for move in generatePseudoLegalMoves(board):
    yield move

func isIrreversible*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move is irreversible.
  ##
  ## In standard chess, pawn moves, captures, moves that destroy castling
  ## rights and moves that cede en passant are irreversible.
  isZeroing(board, move) or reducesCastlingRights(board, move) or
    hasLegalEnPassant(board)

func isPseudoLegal*(board: Board, move: Move): bool =
  ## Checks if a move is pseudo-legal in the current position.
  # Null moves are not pseudo-legal.
  if move.isNull:
    return false

  # Drops are not pseudo-legal.
  if move.drop.isSome:
    return false

  # Source square must not be vacant.
  let piece = pieceTypeAt(board, move.fromSquare)
  if piece.isNone:
    return false

  # Check turn.
  if (board.occupiedCo[board.turn] and bbSquares[move.fromSquare]) == bbEmpty:
    return false

  # Only pawns can promote, and only on the backrank.
  if move.promotion.isSome:
    if piece.get != PieceType.Pawn:
      return false
    if board.turn == Color.White and squareRank(move.toSquare) != 7:
      return false
    elif board.turn == Color.Black and squareRank(move.toSquare) != 0:
      return false

  # Handle castling.
  if piece.get == PieceType.King:
    let castling = fromChess960(board, move.fromSquare, move.toSquare)
    for candidate in generateCastlingMoves(board):
      if candidate == castling:
        return true

  # Destination square can not be occupied by own pieces.
  if (board.occupiedCo[board.turn] and bbSquares[move.toSquare]) != bbEmpty:
    return false

  # Handle pawn moves.
  if piece.get == PieceType.Pawn:
    for candidate in generatePseudoLegalMoves(board, bbSquares[move.fromSquare],
                                              bbSquares[move.toSquare]):
      if candidate == move:
        return true
    return false

  # Handle all other pieces.
  (attacksMask(board, move.fromSquare) and bbSquares[move.toSquare]) != bbEmpty

func isLegal*(board: Board, move: Move): bool =
  ## Checks if a move is legal in the current position.
  not board.isVariantEnd and isPseudoLegal(board, move) and
    not isIntoCheck(board, move)

func givesCheck*(board: Board, move: Move): bool =
  ## Checks if the given pseudo-legal move would put the opponent in check.
  var copy = board
  clearStack(copy)
  copy.push(move)
  copy.isCheck

func transpositionKey(board: Board): auto =
  ## The pieces, turn, cleaned castling rights and the en passant square
  ## if it is legal.
  (board.pawns, board.knights, board.bishops, board.rooks, board.queens,
   board.kings, board.occupiedCo[Color.White], board.occupiedCo[Color.Black],
   board.turn, cleanCastlingRights(board),
   if hasLegalEnPassant(board): board.epSquare else: none(Square))

func isCheckmate*(board: Board): bool =
  ## Checks if the current position is a checkmate.
  if not isCheck(board):
    return false
  for _ in generateLegalMoves(board):
    return false
  true

func isStalemate*(board: Board): bool =
  ## Checks if the current position is a stalemate.
  if isCheck(board):
    return false
  for _ in generateLegalMoves(board):
    return false
  true

func hasInsufficientMaterial*(board: Board, color: Color): bool =
  ## Checks if the given side has insufficient winning material.
  ##
  ## This is guaranteed to return false if the side can still win the game.
  ## The converse does not necessarily hold: only the material is considered,
  ## including the colors of bishops, but not the piece positions. So fortress
  ## positions or positions with forced lines may return false, even though
  ## there is no possible winning line.
  if (board.occupiedCo[color] and
      (board.pawns or board.rooks or board.queens)) != bbEmpty:
    return false

  # Knights are only insufficient material if the side has no other pieces
  # and the opponent has no pieces that could allow a selfmate.
  if (board.occupiedCo[color] and board.knights) != bbEmpty:
    return popcount(board.occupiedCo[color]) <= 2 and
      (board.occupiedCo[opponent(color)] and not board.kings and
        not board.queens) == bbEmpty

  # Bishops are only insufficient material if all bishops are on the same
  # color and there are no pawns or knights.
  if (board.occupiedCo[color] and board.bishops) != bbEmpty:
    let sameColor = (board.bishops and bbDarkSquares) == bbEmpty or
      (board.bishops and bbLightSquares) == bbEmpty
    return sameColor and board.pawns == bbEmpty and board.knights == bbEmpty

  true

func isInsufficientMaterial*(board: Board): bool =
  ## Checks if neither side has sufficient winning material.
  for color in Color:
    if not hasInsufficientMaterial(board, color):
      return false
  true

func isHalfmoves(board: Board, n: int): bool =
  ## Checks if the halfmove clock reached n and no move ends the game.
  if board.halfmoveClock < n:
    return false
  for _ in generateLegalMoves(board):
    return true
  false

func isSeventyfiveMoves*(board: Board): bool =
  ## Checks if the game is automatically drawn by the seventy-five-move
  ## rule.
  ##
  ## A game is automatically drawn if the halfmove clock since a capture or
  ## pawn move is at least 150. Other means of ending the game take
  ## precedence.
  isHalfmoves(board, 150)

func isFiftyMoves*(board: Board): bool =
  ## Checks if the halfmove clock since the last capture or pawn move is at
  ## least 100 and no other means of ending the game take precedence.
  isHalfmoves(board, 100)

func canClaimFiftyMoves*(board: Board): bool =
  ## Checks if the player to move can claim a draw by the fifty-move rule.
  ##
  ## In addition to `isFiftyMoves`, the claim can also be made if a legal
  ## move would achieve the condition.
  if isFiftyMoves(board):
    return true

  if board.halfmoveClock >= 99:
    # The claim can also be made ahead of a move that would itself give
    # checkmate or stalemate (FIDE 9.3): it is declared, not played.
    for move in generateLegalMoves(board):
      if not isZeroing(board, move):
        return true

  false

func countOccurrences[T](items: openArray[T], item: T): int =
  for x in items:
    if x == item:
      inc result

func canClaimThreefoldRepetition*(board: Board): bool =
  ## Checks if the player to move can claim a draw by threefold repetition.
  ##
  ## In addition to the position having occurred for the third time, the
  ## claim can also be made if a legal move reaches the third repetition.
  ##
  ## This can be slow: positions are not stored incrementally, so the game
  ## may need to be replayed.
  let key = transpositionKey(board)
  var positions = @[key]

  # Replay the game backwards until the last irreversible move.
  var replayed = board
  while replayed.moveStack.len > 0:
    let move = replayed.pop()
    if replayed.isIrreversible(move):
      break
    positions.add(transpositionKey(replayed))

  # The position has already occurred for the third time.
  if countOccurrences(positions, key) >= 3:
    return true

  # A legal move reaches the third repetition.
  var nextPosition = board
  for move in generateLegalMoves(board):
    nextPosition.push(move)
    if countOccurrences(positions, transpositionKey(nextPosition)) >= 2:
      return true
    discard nextPosition.pop()

  false

func isRepetition*(board: Board, count = 3): bool =
  ## Checks if the current position occurred at least the given number of
  ## times.
  ##
  ## Unlike `canClaimThreefoldRepetition`, this does not consider a
  ## repetition that can be reached with the next move.
  ##
  ## This can be slow: positions are not stored incrementally, so the game
  ## may need to be replayed.
  if count <= 1:
    return true

  # Fast check, based on occupancy only.
  var maybeRepetitions = 1
  for i in countdown(board.stack.len - 1, 0):
    if board.stack[i].occupied == board.occupied:
      inc maybeRepetitions
      if maybeRepetitions >= count:
        break
  if maybeRepetitions < count:
    return false

  # Check the full position, replaying the game backwards.
  let key = transpositionKey(board)
  var remaining = count
  var replayed = board
  while remaining > 1 and replayed.moveStack.len >= remaining - 1:
    let move = replayed.pop()
    if replayed.isIrreversible(move):
      break
    if transpositionKey(replayed) == key:
      dec remaining
  remaining <= 1

func isFivefoldRepetition*(board: Board): bool =
  ## Checks if the current position occurred for the fifth time.
  ##
  ## A game is automatically drawn if a position occurs for the fifth time.
  ## The positions do not have to occur on consecutive alternating moves.
  isRepetition(board, 5)

func canClaimDraw*(board: Board): bool =
  ## Checks if the player to move can claim a draw by the fifty-move rule or
  ## by threefold repetition.
  ##
  ## This can be slow: threefold repetition requires replaying the game.
  canClaimFiftyMoves(board) or canClaimThreefoldRepetition(board)

func outcome*(board: Board, claimDraw = false): Option[Outcome] =
  ## Checks if the game is over and returns the outcome.
  ##
  ## The game is not considered to be over by the fifty-move rule or
  ## threefold repetition unless `claimDraw` is true. Checking the latter
  ## can be slow.
  if isCheckmate(board):
    return some(Outcome(termination: Termination.Checkmate,
      winner: some(opponent(board.turn))))
  if isInsufficientMaterial(board):
    return some(Outcome(termination: Termination.InsufficientMaterial,
      winner: none(Color)))
  if isStalemate(board):
    return some(Outcome(termination: Termination.Stalemate,
      winner: none(Color)))
  if isSeventyfiveMoves(board):
    return some(Outcome(termination: Termination.SeventyfiveMoves,
      winner: none(Color)))
  if isFivefoldRepetition(board):
    return some(Outcome(termination: Termination.FivefoldRepetition,
      winner: none(Color)))

  if claimDraw:
    if canClaimFiftyMoves(board):
      return some(Outcome(termination: Termination.FiftyMoves,
        winner: none(Color)))
    if canClaimThreefoldRepetition(board):
      return some(Outcome(termination: Termination.ThreefoldRepetition,
        winner: none(Color)))

  none(Outcome)

func isGameOver*(board: Board, claimDraw = false): bool =
  ## Checks if the game is over by any rule.
  ##
  ## The game is not considered to be over by the fifty-move rule or
  ## threefold repetition unless `claimDraw` is true.
  outcome(board, claimDraw).isSome

func result*(board: Board, claimDraw = false): string =
  ## Gets the result of the game: `1-0`, `0-1`, `1/2-1/2` or `*`.
  ##
  ## The game is not considered to be over by the fifty-move rule or
  ## threefold repetition unless `claimDraw` is true.
  let gameOutcome = outcome(board, claimDraw)
  if gameOutcome.isSome: gameOutcome.get.result else: "*"

func validEpSquare(board: Board): Option[Square] =
  ## Gets the en passant square if it is consistent with the position.
  if board.epSquare.isNone:
    return none(Square)
  let ep = board.epSquare.get

  let (epRank, pawnMask, passedMask) =
    if board.turn == Color.White:
      (squareRank(Square.A6), shiftDown(bbSquares[ep]), shiftUp(bbSquares[ep]))
    else:
      (squareRank(Square.A3), shiftUp(bbSquares[ep]), shiftDown(bbSquares[ep]))

  # The en passant square must be on the third or sixth rank, and the pawn
  # that allegedly made the double push must be present.
  if squareRank(ep) != epRank or
      (board.pawns and board.occupiedCo[opponent(board.turn)] and
        pawnMask) == bbEmpty:
    return none(Square)

  # The en passant square and the square the pawn passed through must be
  # empty.
  if (board.occupied and bbSquares[ep]) != bbEmpty or
      (board.occupied and passedMask) != bbEmpty:
    return none(Square)

  some(ep)

func isStandardMaterial(board: Board, color: Color): bool =
  ## Checks if the material of one side can be reached from the starting
  ## position, including promotions.
  let ours = board.occupiedCo[color]
  let promoted =
    max(popcount(board.kings and ours) - 1, 0) +
    max(popcount(board.queens and ours) - 1, 0) +
    max(popcount(board.rooks and ours) - 2, 0) +
    max(popcount(board.knights and ours) - 2, 0) +
    max(popcount(board.bishops and ours and bbLightSquares) - 1, 0) +
    max(popcount(board.bishops and ours and bbDarkSquares) - 1, 0)
  popcount(board.pawns and ours) + promoted <= 8

func status*(board: Board): set[Status] =
  ## Gets the set of reasons why the position is invalid.
  ##
  ## The position is valid if the set is empty. This does not imply that the
  ## position is reachable with a series of legal moves from the starting
  ## position.
  if board.castlingRights != cleanCastlingRights(board):
    result.incl Status.InvalidCastlingRights

  let validEp = validEpSquare(board)
  if board.epSquare != validEp:
    result.incl Status.InvalidEpSquare

  if board.occupied == bbEmpty:
    result.incl Status.EmptyBoard
  if (board.pawns and bbBackranks) != bbEmpty:
    result.incl Status.PawnsOnBackrank

  for color in Color:
    # There must be exactly one king of each color.
    let kings = board.kings and board.occupiedCo[color]
    if kings == bbEmpty:
      result.incl Status.MissingKing
    elif popcount(kings) > 1:
      result.incl Status.TooManyKings

    # The material must be reachable with promotions.
    if not isStandardMaterial(board, color):
      result.incl Status.TooMuchMaterial

  # The side not to move must not be in check.
  if wasIntoCheck(board):
    result.incl Status.OppositeCheck

  let checkers = checkersMask(board)
  let ourKings = board.kings and board.occupiedCo[board.turn]
  if checkers != bbEmpty:
    if validEp.isSome:
      # The pushed pawn must be the only checker, or it has uncovered check
      # by a single sliding piece.
      let ep = validEp.get
      let pushedTo = Square(ord(ep) xor ord(Square.A2))
      let pushedFrom = Square(ord(ep) xor ord(Square.A4))
      let occupiedBefore = (board.occupied and not bbSquares[pushedTo]) or
        bbSquares[pushedFrom]
      if popcount(checkers) > 1 or
          (msb(checkers).get != pushedTo and
            attackedForKing(board, ourKings, occupiedBefore)):
        result.incl Status.ImpossibleCheck
    else:
      # There can be at most two checkers, and discovered checkers cannot be
      # aligned with the king.
      if popcount(checkers) > 2 or
          (popcount(checkers) == 2 and
            (ray(lsb(checkers).get, msb(checkers).get) and
              ourKings) != bbEmpty):
        result.incl Status.ImpossibleCheck

    # Multiple stepping pieces cannot be checkers.
    let steppers = board.pawns or board.knights or board.kings
    if popcount(checkers and steppers) > 1:
      result.incl Status.ImpossibleCheck

func isValid*(board: Board): bool =
  ## Checks the basic validity requirements of the position.
  ##
  ## This does not imply that the position is reachable with a series of
  ## legal moves from the starting position. See `status` for details.
  card(status(board)) == 0

func findMove*(board: Board, fromSquare, toSquare: Square,
               promotion: Option[PieceType] = none(PieceType)): Option[Move] =
  ## Finds a matching legal move for an origin square, a target square and
  ## an optional promotion piece type.
  ##
  ## For pawn moves to the backrank, the promotion piece type defaults to
  ## queen, unless otherwise specified.
  var promotion = promotion
  if promotion.isNone and
      (board.pawns and bbSquares[fromSquare]) != bbEmpty and
      (bbSquares[toSquare] and bbBackranks) != bbEmpty:
    promotion = some(PieceType.Queen)

  let move = fromChess960(board, fromSquare, toSquare, promotion)
  if not isLegal(board, move):
    return none(Move)
  some(move)

func epSquareFor(board: Board, mode: EnPassantMode): Option[Square] =
  ## Gets the en passant square to include in FEN and EPD output.
  case mode
  of EnPassantMode.Legal:
    if hasLegalEnPassant(board): board.epSquare else: none(Square)
  of EnPassantMode.Fen:
    board.epSquare
  of EnPassantMode.Xfen:
    if hasPseudoLegalEnPassant(board): board.epSquare else: none(Square)

func epdPosition(board: Board, shredder = false,
                 enPassant = EnPassantMode.Legal,
                 promoted = false): string =
  ## Gets the position part of an EPD, without the move counters.
  ##
  ## By default only fully legal en passant squares are included. Pass
  ## `EnPassantMode.Fen` to always include the en passant square after a
  ## double pawn push, or `EnPassantMode.Xfen` to include it if the capture
  ## is pseudo-legal.
  ##
  ## If `shredder` is true, castling rights are encoded by the file of the
  ## rook, like `HAha`, instead of `KQkq`. If `promoted` is true, promoted
  ## pieces are marked with `~`.
  let ep = epSquareFor(board, enPassant)
  @[
    boardFen(board, promoted),
    (if board.turn == Color.White: "w" else: "b"),
    (if shredder: castlingShredderFen(board) else: castlingXfen(board)),
    (if ep.isSome: squareName(ep.get) else: "-"),
  ].join(" ")

func fen*(board: Board, shredder = false,
          enPassant = EnPassantMode.Legal, promoted = false): string =
  ## Gets a FEN representation of the position.
  ##
  ## By default only fully legal en passant squares are included. See `epd`
  ## for the formatting options.
  @[
    epdPosition(board, shredder, enPassant, promoted),
    $board.halfmoveClock,
    $board.fullmoveNumber,
  ].join(" ")

func shredderFen*(board: Board, enPassant = EnPassantMode.Legal,
                  promoted = false): string =
  ## Gets a FEN representation with castling rights encoded by the file of
  ## the rook, like `HAha`.
  fen(board, shredder = true, enPassant = enPassant, promoted = promoted)

func uci*(board: Board, move: Move, chess960: bool): string =
  ## Gets the UCI notation of the move.
  ##
  ## If `chess960` is true, castling moves are encoded as king-takes-rook.
  let move = toChess960(board, move)
  fromChess960(board, chess960, move.fromSquare, move.toSquare,
               move.promotion, move.drop).uci

func uci*(board: Board, move: Move): string =
  ## Gets the UCI notation of the move in the notation mode of the board.
  uci(board, move, board.chess960)

func parseUci*(board: Board, uci: string): Result[Move, string] =
  ## Parses a UCI move in the context of the position.
  ##
  ## Both standard and Chess960 castling notation are accepted. Returns an
  ## error if the move is syntactically invalid or illegal.
  let parsed = Move.fromUci(uci)
  if parsed.isNone:
    return err("invalid uci: " & uci)

  let move = parsed.get
  if move.isNull:
    return ok(move)

  let candidate = toChess960(board, move)
  let normalized = fromChess960(board, board.chess960, candidate.fromSquare,
    candidate.toSquare, candidate.promotion, candidate.drop)
  if not isLegal(board, normalized):
    return err("illegal uci: " & uci & " in " & board.fen)
  ok(normalized)

func pushUci*(board: var Board, uci: string): Result[Move, string] =
  ## Parses a UCI move, pushes it onto the move stack and returns it.
  ##
  ## Returns an error and leaves the board unchanged if the move is invalid or
  ## illegal.
  let move = ? board.parseUci(uci)
  board.push(move)
  ok(move)

const sanRegex = re2(r"^([NBKRQ])?([a-h])?([1-8])?[\-x]?([a-h][1-8])(=?[nbrqkNBRQK])?[\+#]?\z")

func groupText(s: string, m: RegexMatch2, i: int): string =
  ## Gets the text of a capture group, or an empty string if it did not
  ## participate in the match.
  let bounds = regex.group(m, i)
  if bounds.a > bounds.b: "" else: s[bounds]

func pieceTypeFromLetter(c: char): Option[PieceType] =
  ## Gets the piece type for a SAN piece or promotion letter.
  case c.toUpperAscii
  of 'N': some(PieceType.Knight)
  of 'B': some(PieceType.Bishop)
  of 'R': some(PieceType.Rook)
  of 'Q': some(PieceType.Queen)
  of 'K': some(PieceType.King)
  else: none(PieceType)

func algebraicWithoutSuffix(board: Board, move: Move, long: bool): string =
  if move.drop.isSome:
    let dropped = move.drop.get
    let symbol =
      if dropped == PieceType.Pawn: ""
      else: pieceSymbol(dropped).toUpperAscii
    return symbol & "@" & squareName(move.toSquare)

  # Castling.
  if isCastling(board, move):
    if squareFile(move.toSquare) < squareFile(move.fromSquare):
      return "O-O-O"
    return "O-O"

  let pieceType = pieceTypeAt(board, move.fromSquare)
  doAssert pieceType.isSome,
    "san and lan expect a pseudo-legal or null move, but got " & move.uci &
    " in " & board.fen

  let capture = isCapture(board, move)
  if pieceType.get != PieceType.Pawn:
    result.add(pieceSymbol(pieceType.get).toUpperAscii)

  if long:
    result.add(squareName(move.fromSquare))
  elif pieceType.get != PieceType.Pawn:
    # Disambiguate against other legal moves of the same piece type to the
    # same square.
    var others = bbEmpty
    let fromMask = piecesMask(board, pieceType.get, board.turn) and
      not bbSquares[move.fromSquare]
    for candidate in generateLegalMoves(board, fromMask,
                                        bbSquares[move.toSquare]):
      others = others or bbSquares[candidate.fromSquare]

    if others != bbEmpty:
      var row = false
      var column = false
      if (others and bbRanks[squareRank(move.fromSquare)]) != bbEmpty:
        column = true
      if (others and bbFiles[squareFile(move.fromSquare)]) != bbEmpty:
        row = true
      else:
        column = true
      if column:
        result.add(fileName(squareFile(move.fromSquare)))
      if row:
        result.add(rankName(squareRank(move.fromSquare)))
  elif capture:
    result.add(fileName(squareFile(move.fromSquare)))

  if capture:
    result.add("x")
  elif long:
    result.add("-")

  result.add(squareName(move.toSquare))
  if move.promotion.isSome:
    result.add("=" & pieceSymbol(move.promotion.get).toUpperAscii)

func algebraic(board: Board, move: Move, long: bool): string =
  if move.isNull:
    return "--"

  result = algebraicWithoutSuffix(board, move, long)

  var copy = board
  copy.push(move)
  if copy.isCheck:
    result.add(if copy.isCheckmate: "#" else: "+")

func san*(board: Board, move: Move): string =
  ## Gets the standard algebraic notation of the move in the context of the
  ## position.
  ##
  ## The move must be pseudo-legal or a null move.
  algebraic(board, move, long = false)

func lan*(board: Board, move: Move): string =
  ## Gets the long algebraic notation of the move in the context of the
  ## position.
  ##
  ## The move must be pseudo-legal or a null move.
  algebraic(board, move, long = true)

func parseSan*(board: Board, san: string): Result[Move, string] =
  ## Parses a move in standard algebraic notation in the context of the
  ## position.
  ##
  ## Returns an error if the notation is invalid, ambiguous or illegal.
  # Castling.
  if san in ["O-O", "O-O+", "O-O#", "0-0", "0-0+", "0-0#"]:
    for move in generateCastlingMoves(board):
      if isKingsideCastling(board, move):
        return ok(move)
    return err("illegal san: " & san & " in " & board.fen)

  if san in ["O-O-O", "O-O-O+", "O-O-O#", "0-0-0", "0-0-0+", "0-0-0#"]:
    for move in generateCastlingMoves(board):
      if isQueensideCastling(board, move):
        return ok(move)
    return err("illegal san: " & san & " in " & board.fen)

  # Null moves.
  if san in ["--", "Z0", "0000", "@@@@"]:
    return ok(Move.null)

  var m = RegexMatch2()
  if not regex.match(san, sanRegex, m):
    if ',' in san:
      return err("unsupported multi-leg move: " & san)
    return err("invalid san: " & san)

  let piecePart = groupText(san, m, 0)
  let filePart = groupText(san, m, 1)
  let rankPart = groupText(san, m, 2)
  let toPart = groupText(san, m, 3)
  let promotionPart = groupText(san, m, 4)

  let toSquare = parseSquare(toPart).get

  var promotion = none(PieceType)
  if promotionPart.len > 0:
    promotion = pieceTypeFromLetter(promotionPart[^1])

  var pieceType = none(PieceType)
  var fromFile = none(FileIndex)
  var fromRank = none(RankIndex)
  if piecePart.len > 0:
    pieceType = pieceTypeFromLetter(piecePart[0])
  if filePart.len > 0:
    fromFile = some(FileIndex(ord(filePart[0]) - ord('a')))
  if rankPart.len > 0:
    fromRank = some(RankIndex(ord(rankPart[0]) - ord('1')))

  # Fully specified moves, even if they are not pawn moves, including
  # castling moves.
  if pieceType.isNone and fromFile.isSome and fromRank.isSome:
    let fromSquare = square(fromFile.get, fromRank.get)
    let move = findMove(board, fromSquare, toSquare, promotion)
    if move.isNone:
      return err("illegal san: " & san & " in " & board.fen)
    if move.get.promotion != promotion:
      return err("missing promotion piece type: " & san & " in " & board.fen)
    return ok(move.get)

  var fromMask = bbAll
  if fromFile.isSome:
    fromMask = fromMask and bbFiles[fromFile.get]
  if fromRank.isSome:
    fromMask = fromMask and bbRanks[fromRank.get]
  let toMask = bbSquares[toSquare] and not board.occupiedCo[board.turn]

  if pieceType.isSome:
    fromMask = fromMask and piecesMask(board, pieceType.get, board.turn)
  else:
    fromMask = fromMask and board.pawns
    # Do not allow pawn captures if the file is not specified.
    if fromFile.isNone:
      fromMask = fromMask and bbFiles[squareFile(toSquare)]

  var matched = none(Move)
  for move in generateLegalMoves(board, fromMask, toMask):
    if move.promotion != promotion:
      continue
    if matched.isSome:
      return err("ambiguous san: " & san & " in " & board.fen)
    matched = some(move)

  if matched.isNone:
    return err("illegal san: " & san & " in " & board.fen)
  ok(matched.get)

func pushSan*(board: var Board, san: string): Result[Move, string] =
  ## Parses a move in standard algebraic notation, pushes it onto the move
  ## stack and returns it.
  ##
  ## Returns an error and leaves the board unchanged if the notation is
  ## invalid, ambiguous or illegal.
  let move = ? board.parseSan(san)
  board.push(move)
  ok(move)

func variationSan*(board: Board,
                   moves: openArray[Move]): Result[string, string] =
  ## Formats a variation in standard algebraic notation, including move
  ## numbers.
  ##
  ## Returns an error if a move is illegal.
  var position = board
  clearStack(position)
  var parts: seq[string]
  for move in moves:
    if not isLegal(position, move):
      return err("illegal move " & move.uci & " in " & position.fen)

    let notation = san(position, move)
    if position.turn == Color.White:
      parts.add($position.fullmoveNumber & ". " & notation)
    elif parts.len == 0:
      parts.add($position.fullmoveNumber & "... " & notation)
    else:
      parts.add(notation)
    position.push(move)

  ok(parts.join(" "))

func setFen*(board: var Board, fen: string): Result[void, string] =
  ## Parses a FEN and sets up the position.
  let parts = fen.split()
  if parts.len == 0:
    return err("empty fen")

  # Board part.
  let boardPart = parts[0]
  var i = 1

  # Turn.
  var turn = Color.White
  if i < parts.len:
    case parts[i]
    of "w": turn = Color.White
    of "b": turn = Color.Black
    else: return err("expected 'w' or 'b' for turn part of fen: " & fen)
    inc i

  # Castling.
  var castlingPart = "-"
  if i < parts.len:
    castlingPart = parts[i]
    if not validCastlingFen(castlingPart):
      return err("invalid castling part in fen: " & fen)
    inc i

  # En passant square.
  var epSquare = none(Square)
  if i < parts.len:
    let epPart = parts[i]
    if epPart != "-":
      let parsed = parseSquare(epPart)
      if parsed.isNone:
        return err("invalid en passant part in fen: " & fen)
      epSquare = parsed
    inc i

  # Half-move clock.
  var halfmoveClock = 0
  if i < parts.len:
    if not parseWholeInt(parts[i], halfmoveClock):
      return err("invalid half-move clock in fen: " & fen)
    if halfmoveClock < 0:
      return err("half-move clock cannot be negative: " & fen)
    inc i

  # Fullmove number. 0 is allowed for compatibility, but replaced with 1.
  var fullmoveNumber = 1
  if i < parts.len:
    if not parseWholeInt(parts[i], fullmoveNumber):
      return err("invalid fullmove number in fen: " & fen)
    if fullmoveNumber < 0:
      return err("fullmove number cannot be negative: " & fen)
    fullmoveNumber = max(fullmoveNumber, 1)
    inc i

  # All parts should be consumed now.
  if i != parts.len:
    return err("fen string has more parts than expected: " & fen)

  # Validate the board part and set everything.
  var placement = BaseBoard()
  let res = setBoardFen(placement, boardPart)
  if res.isErr:
    return err(res.error)

  setBase(board, placement)
  board.turn = turn
  ? setCastlingFenUnchecked(board, castlingPart)
  board.epSquare = epSquare
  board.halfmoveClock = halfmoveClock
  board.fullmoveNumber = fullmoveNumber
  clearStack(board)
  board.zobristHash = computeZobrist(board)
  ok()

func fromFen*(_: typedesc[Board], fen: string,
              chess960 = false): Result[Board, string] =
  ## Creates a board from a FEN.
  var board = initEmptyBoard(chess960)
  ? board.setFen(fen)
  ok(board)

func fromChess960Pos*(_: typedesc[Board],
                      scharnagl: int): Result[Board, string] =
  ## Creates a board with the pieces of a Chess960 starting position.
  if scharnagl notin 0..959:
    return err("chess960 position index not 0 <= " & $scharnagl & " <= 959")
  var board = initEmptyBoard(chess960 = true)
  board.setChess960Pos(scharnagl)
  ok(board)

func validateEpdOpcode(opcode: string): Result[void, string] =
  ## Validates an EPD opcode.
  if opcode.len == 0:
    return err("empty string is not a valid epd opcode")
  if opcode == "-":
    return err("dash (-) is not a valid epd opcode")
  if opcode[0] notin {'a'..'z', 'A'..'Z'}:
    return err("expected epd opcode to start with a letter, got: " & opcode)
  for c in opcode:
    if c in {' ', '\t', '\r', '\n'}:
      return err("invalid character in epd opcode: " & opcode)
  ok()

func escapeEpdString(text: string): string =
  ## Escapes a string operand for EPD output.
  result = text.replace("\\", "\\\\")
  result = result.replace("\t", "\\t")
  result = result.replace("\r", "\\r")
  result = result.replace("\n", "\\n")
  result = result.replace("\"", "\\\"")

func epdValue*(): EpdValue =
  ## Creates an EPD operand without a value.
  EpdValue(kind: EpdValueKind.Empty)

func epdValue*(text: string): EpdValue =
  ## Creates a string EPD operand.
  EpdValue(kind: EpdValueKind.Text, text: text)

func epdValue*(number: int): EpdValue =
  ## Creates an integer EPD operand.
  EpdValue(kind: EpdValueKind.Integer, integer: number)

func epdValue*(number: float): EpdValue =
  ## Creates a floating point EPD operand.
  EpdValue(kind: EpdValueKind.Decimal, decimal: number)

func epdValue*(move: Move): EpdValue =
  ## Creates a single move EPD operand.
  EpdValue(kind: EpdValueKind.SingleMove, move: move)

func epdValue*(moves: openArray[Move]): EpdValue =
  ## Creates a move list EPD operand.
  EpdValue(kind: EpdValueKind.MoveList, moves: @moves)

func epdOperations(board: Board,
                   operations: openArray[(string, EpdValue)]): string =
  ## Formats EPD operations, including the trailing semicolons.
  var parts: seq[string]
  for (opcode, operand) in operations:
    doAssert validateEpdOpcode(opcode).isOk,
      "invalid epd opcode: " & opcode

    var entry = opcode
    case operand.kind
    of EpdValueKind.Empty:
      discard
    of EpdValueKind.Text:
      entry.add(" \"" & escapeEpdString(operand.text) & "\"")
    of EpdValueKind.Integer:
      entry.add(" " & $operand.integer)
    of EpdValueKind.Decimal:
      doAssert classify(operand.decimal) notin {fcNan, fcInf, fcNegInf},
        "expected numeric epd operand to be finite"
      entry.add(" " & $operand.decimal)
    of EpdValueKind.SingleMove:
      entry.add(" " & board.san(operand.move))
    of EpdValueKind.MoveList:
      if opcode == "pv":
        var position = board
        clearStack(position)
        for move in operand.moves:
          entry.add(" " & position.san(move))
          position.push(move)
      elif opcode in ["am", "bm"]:
        var notations: seq[string]
        for move in operand.moves:
          notations.add(board.san(move))
        notations.sort()
        for notation in notations:
          entry.add(" " & notation)
      else:
        doAssert false,
          "epd operation " & opcode & " does not accept multiple moves"
    parts.add(entry & ";")

  parts.join(" ")

func epd*(board: Board, operations: openArray[(string, EpdValue)] = [],
          shredder = false, enPassant = EnPassantMode.Legal,
          promoted = false): string =
  ## Gets an EPD representation of the position with optional operations.
  ##
  ## The operations are given as opcode and operand pairs. Move operands are
  ## formatted in standard algebraic notation. The `pv` operation accepts a
  ## move list and `am` and `bm` accept a move list that is sorted by
  ## notation.
  ##
  ## See `epdPosition` for the position formatting options.
  result = epdPosition(board, shredder, enPassant, promoted)
  if operations.len > 0:
    result.add(" " & epdOperations(board, operations))

func numberOperand(value: EpdValue): Option[string] =
  case value.kind
  of EpdValueKind.Integer: some($value.integer)
  of EpdValueKind.Decimal: some($value.decimal)
  of EpdValueKind.Text: some(value.text)
  else: none(string)

func parseEpdOperations(operationsPart: string,
                        baseFen: string,
                        chess960: bool): Result[EpdOperations, string] =
  ## Parses the operation part of an EPD.
  type State = enum Opcode, AfterOpcode, Numeric, Quoted, QuotedEscape, San

  var operations: EpdOperations
  var state = State.Opcode
  var opcode = ""
  var operand = ""

  var position = Board()
  var hasPosition = false

  template ensurePosition() =
    if not hasPosition:
      let res = Board.fromFen(baseFen, chess960)
      if res.isErr:
        return err(res.error)
      position = res.get
      hasPosition = true

  for i in 0 .. operationsPart.len:
    let atEnd = i == operationsPart.len
    let ch = if atEnd: '\0' else: operationsPart[i]

    case state
    of State.Opcode:
      if atEnd or ch == ';':
        if opcode == "-":
          opcode = ""
        elif opcode.len > 0:
          let check = validateEpdOpcode(opcode)
          if check.isErr:
            return err(check.error)
          operations[opcode] =
            if opcode in ["pv", "am", "bm"]:
              EpdValue(kind: EpdValueKind.MoveList)
            else:
              EpdValue(kind: EpdValueKind.Empty)
          opcode = ""
      elif ch in {' ', '\t', '\r', '\n'}:
        if opcode == "-":
          opcode = ""
        elif opcode.len > 0:
          let check = validateEpdOpcode(opcode)
          if check.isErr:
            return err(check.error)
          state = State.AfterOpcode
      else:
        opcode.add(ch)

    of State.AfterOpcode:
      if atEnd or ch == ';':
        if opcode.len > 0:
          operations[opcode] =
            if opcode in ["pv", "am", "bm"]:
              EpdValue(kind: EpdValueKind.MoveList)
            else:
              EpdValue(kind: EpdValueKind.Empty)
          opcode = ""
        state = State.Opcode
      elif ch in {' ', '\t', '\r', '\n'}:
        discard
      elif ch == '"':
        state = State.Quoted
      elif ch in {'+', '-', '.', '0'..'9'}:
        operand = $ch
        state = State.Numeric
      else:
        operand = $ch
        state = State.San

    of State.Numeric:
      if operand == "-" and ch == '-':
        operand.add(ch)
        state = State.San
      elif atEnd or ch == ';':
        if '.' in operand or 'e' in operand or 'E' in operand:
          var value: float
          if parseFloat(operand, value) != operand.len:
            return err("invalid numeric operand for epd operation " &
              opcode & ": " & operand)
          if classify(value) in {fcNan, fcInf, fcNegInf}:
            return err("expected numeric epd operand to be finite, got: " &
              operand)
          operations[opcode] = EpdValue(kind: EpdValueKind.Decimal,
                                        decimal: value)
        else:
          var value: int
          if not parseWholeInt(operand, value):
            return err("invalid numeric operand for epd operation " &
              opcode & ": " & operand)
          operations[opcode] = EpdValue(kind: EpdValueKind.Integer,
                                        integer: value)
        opcode = ""
        operand = ""
        state = State.Opcode
      else:
        operand.add(ch)

    of State.Quoted:
      if atEnd or ch == '"':
        operations[opcode] = EpdValue(kind: EpdValueKind.Text, text: operand)
        opcode = ""
        operand = ""
        state = State.Opcode
      elif ch == '\\':
        state = State.QuotedEscape
      else:
        operand.add(ch)

    of State.QuotedEscape:
      if atEnd:
        operations[opcode] = EpdValue(kind: EpdValueKind.Text, text: operand)
        opcode = ""
        operand = ""
        state = State.Opcode
      elif ch == 'r':
        operand.add('\r')
        state = State.Quoted
      elif ch == 'n':
        operand.add('\n')
        state = State.Quoted
      elif ch == 't':
        operand.add('\t')
        state = State.Quoted
      else:
        operand.add(ch)
        state = State.Quoted

    of State.San:
      if atEnd or ch == ';':
        ensurePosition()
        if opcode == "pv":
          var moves: seq[Move]
          var variation = position
          for token in operand.splitWhitespace():
            let parsed = variation.parseSan(token)
            if parsed.isErr:
              return err(parsed.error)
            moves.add(parsed.get)
            variation.push(parsed.get)
          operations[opcode] = EpdValue(kind: EpdValueKind.MoveList,
                                        moves: moves)
        elif opcode in ["am", "bm"]:
          var moves: seq[Move]
          for token in operand.splitWhitespace():
            let parsed = position.parseSan(token)
            if parsed.isErr:
              return err(parsed.error)
            moves.add(parsed.get)
          operations[opcode] = EpdValue(kind: EpdValueKind.MoveList,
                                        moves: moves)
        else:
          let parsed = position.parseSan(operand)
          if parsed.isErr:
            return err(parsed.error)
          operations[opcode] = EpdValue(kind: EpdValueKind.SingleMove,
                                        move: parsed.get)
        opcode = ""
        operand = ""
        state = State.Opcode
      else:
        operand.add(ch)

  ok(operations)

func setEpd*(board: var Board,
             epd: string): Result[EpdOperations, string] =
  ## Parses an EPD and sets up the position.
  ##
  ## If present, `hmvc` and `fmvn` set the halfmove clock and fullmove
  ## number. Otherwise they default to `0` and `1`. Returns the parsed
  ## operations.
  let stripped = epd.strip()
  let cleaned = stripped.strip(leading = false, chars = {';'})
  let parts = cleaned.splitWhitespace(4)

  if parts.len > 4:
    let operationsPart = parts[^1]
    let base = parts[0 ..< 4]
    let baseFen = base.join(" ") & " 0 1"
    let operations = ? parseEpdOperations(operationsPart, baseFen,
                                          board.chess960)

    var halfmove = "0"
    var fullmove = "1"
    if operations.hasKey("hmvc"):
      let value = numberOperand(operations["hmvc"])
      if value.isNone:
        return err("expected a number for epd operation hmvc")
      halfmove = value.get
    if operations.hasKey("fmvn"):
      let value = numberOperand(operations["fmvn"])
      if value.isNone:
        return err("expected a number for epd operation fmvn")
      fullmove = value.get

    ? board.setFen(base.join(" ") & " " & halfmove & " " & fullmove)
    ok(operations)
  else:
    ? board.setFen(epd)
    ok(EpdOperations())

func fromEpd*(_: typedesc[Board], epd: string,
              chess960 = false): Result[(Board, EpdOperations), string] =
  ## Creates a board and operations from an EPD.
  var board = initEmptyBoard(chess960)
  let operations = ? board.setEpd(epd)
  ok((board, operations))

func writeLeb128(data: var string, number: int) =
  ## Appends a non-negative number in LEB128 encoding.
  var n = number
  while n > 127:
    data.add(char((n and 127) or 128))
    n = n shr 7
  data.add(char(n))

func readLeb128(data: string, offset: var int): int =
  ## Reads an LEB128 encoded number and advances the offset.
  var shift = 0
  for _ in 0 ..< 5:
    let byte = ord(data[offset])
    inc offset
    result = result or ((byte and 127) shl shift)
    shift += 7
    if (byte and 128) == 0:
      break

func pack*(board: Board, enPassant = EnPassantMode.Legal,
           ignoreCounters = false): Result[string, string] =
  ## Packs the position into a stable binary representation.
  ##
  ## The representation contains the pieces, side to move, castling rights,
  ## en passant square and move counters, but not the move stack or the
  ## `chess960` flag.
  ##
  ## If `ignoreCounters` is true, the position is packed as if the halfmove
  ## clock was 0 and the fullmove number was 1.
  ##
  ## Returns an error if the position cannot be packed losslessly, for
  ## example because the move counters are out of range or the selected en
  ## passant square has no corresponding pushed pawn.
  let halfmove = if ignoreCounters: 0 else: board.halfmoveClock
  let fullmove = if ignoreCounters: 1 else: board.fullmoveNumber
  if halfmove < 0 or halfmove > 0xFFFF_FFFF:
    return err("half-move clock out of range for packed setup: " & $halfmove)
  if fullmove < 1 or fullmove > 0xFFFF_FFFF:
    return err("fullmove number out of range for packed setup: " & $fullmove)

  let ep = epSquareFor(board, enPassant)
  var pawnPushedTo =
    if ep.isSome: some(Square(ord(ep.get) xor ord(Square.A2)))
    else: none(Square)
  let castling = cleanCastlingRights(board)

  var nibbles: seq[int]
  for square in scanForward(board.occupied):
    let mask = bbSquares[square]
    let pieceType = pieceTypeAt(board, square).get
    let isWhite = (board.occupiedCo[Color.White] and mask) != bbEmpty
    if pieceType == PieceType.Pawn and pawnPushedTo.isSome and
        square == pawnPushedTo.get and isWhite == (squareRank(square) <= 3):
      nibbles.add(12)
      pawnPushedTo = none(Square)
    elif pieceType == PieceType.Rook and (castling and mask) != bbEmpty:
      nibbles.add(if isWhite: 13 else: 14)
    elif pieceType == PieceType.King and not isWhite and
        board.turn == Color.Black:
      nibbles.add(15)
    else:
      nibbles.add((ord(pieceType) - 1) * 2 + (if isWhite: 0 else: 1))

  if pawnPushedTo.isSome:
    return err("en passant square without corresponding pawn: " &
      squareName(ep.get))

  var data: string
  for i in countdown(7, 0):
    data.add(char((board.occupied shr (i * 8)) and 0xFF))
  nibbles.add(0)
  var i = 0
  while i + 1 < nibbles.len:
    data.add(char(nibbles[i] or (nibbles[i + 1] shl 4)))
    i += 2

  let ply = 2 * (fullmove - 1) +
    (if board.turn == Color.Black: 1 else: 0)
  let brokenTurn = board.turn == Color.Black and
    (board.kings and board.occupiedCo[Color.Black]) == bbEmpty
  if halfmove > 0 or ply > 1 or brokenTurn:
    writeLeb128(data, halfmove)
  if ply > 1 or brokenTurn:
    writeLeb128(data, ply)

  while data.len > 0 and data[^1] == '\0':
    data.setLen(data.len - 1)
  ok(data)

func unpack*(board: var Board, packed: string): Result[void, string] =
  ## Sets the position from a packed binary representation.
  ##
  ## Clears the move stack and does not change the `chess960` flag.
  ## Returns an error if the data is too long, encodes a different variant,
  ## or uses move counters outside of the representable ranges.
  if packed.len > 69:
    return err("packed setup too long: " & $packed.len & " bytes")

  # Pad so that malformed or truncated counters still read as zero bytes.
  var buf = packed
  while buf.len < 80:
    buf.add('\0')

  var occupied: uint64
  for i in 0 ..< 8:
    occupied = (occupied shl 8) or uint64(ord(buf[i]))

  var offset = 8
  var nibbles: seq[int]
  for _ in 0 ..< (popcount(occupied) + 1) div 2:
    let byte = ord(buf[offset])
    nibbles.add(byte and 0x0F)
    nibbles.add(byte shr 4)
    inc offset

  let halfmove = readLeb128(buf, offset)
  let ply = readLeb128(buf, offset)
  let variant = ord(buf[offset])

  if halfmove > 0xFFFF_FFFF:
    return err("half-move clock out of range in packed setup: " & $halfmove)
  let fullmove = 1 + ply div 2
  if fullmove > 0xFFFF_FFFF:
    return err("fullmove number out of range in packed setup: " & $fullmove)
  if variant != 0 and variant != 2 and variant != 3:
    return err("unexpected variant in packed setup: " & $variant)

  board.clear()
  var i = 0
  for square in scanForward(occupied):
    let nibble = nibbles[i]
    inc i
    case nibble
    of 0..11:
      setPiece(board, square, PieceType(nibble div 2 + 1),
        if nibble mod 2 == 0: Color.White else: Color.Black)
    of 12:
      board.epSquare = some(Square(ord(square) xor ord(Square.A2)))
      setPiece(board, square, PieceType.Pawn,
        if squareRank(square) <= 3: Color.White else: Color.Black)
    of 13, 14:
      board.castlingRights = board.castlingRights or bbSquares[square]
      setPiece(board, square, PieceType.Rook,
        if nibble == 13: Color.White else: Color.Black)
    of 15:
      board.turn = Color.Black
      setPiece(board, square, PieceType.King, Color.Black)
    else:
      discard

  if (ply and 1) != 0:
    board.turn = Color.Black
  board.halfmoveClock = halfmove
  board.fullmoveNumber = fullmove
  board.zobristHash = computeZobrist(board)
  ok()

func fromPacked*(_: typedesc[Board], packed: string,
                 chess960 = false): Result[Board, string] =
  ## Creates a board from a packed binary representation.
  var board = initEmptyBoard(chess960)
  ? board.unpack(packed)
  ok(board)

func `==`*(a, b: Board): bool =
  ## Boards are equal if their positions, ignoring the move stacks, are
  ## equal.
  a.halfmoveClock == b.halfmoveClock and
    a.fullmoveNumber == b.fullmoveNumber and
    a.chess960 == b.chess960 and
    transpositionKey(a) == transpositionKey(b)

proc applyTransform*(board: var Board,
                     transform: proc (bb: Bitboard): Bitboard {.nimcall.}) =
  ## Applies a bitboard transformation to the board in place and clears the
  ## move stack.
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
  clearStack(board)
  if board.epSquare.isSome:
    board.epSquare = msb(transform(bbSquares[board.epSquare.get]))
  board.castlingRights = transform(board.castlingRights)
  board.zobristHash = computeZobrist(board)

proc transform*(board: Board,
                transform: proc (bb: Bitboard): Bitboard {.nimcall.}): Board =
  ## Gets a transformed copy of the board, without the move stack.
  result = board
  clearStack(result)
  applyTransform(result, transform)

proc applyMirror*(board: var Board) =
  ## Mirrors the board vertically, swaps the piece colors, the en passant
  ## square, the castling rights and the turn in place, and clears the move
  ## stack.
  applyTransform(board, flipVertical)
  swap(board.occupiedCo[Color.White], board.occupiedCo[Color.Black])
  board.turn = opponent(board.turn)
  board.zobristHash = computeZobrist(board)

proc mirror*(board: Board): Board =
  ## Gets a vertically mirrored copy of the board with piece colors
  ## swapped, so that the position is equivalent modulo color.
  result = board
  applyMirror(result)
