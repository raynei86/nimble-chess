## Reading and writing positions in Forsyth-Edwards Notation (FEN).

import std/strutils
import ./board
import ./private/parsing

const
  startingFen* = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
    ## The FEN of the standard starting position.

  castlingSymbols: array[CastlingRight, char] = ['K', 'Q', 'k', 'q']

type
  EnPassantMode* {.pure.} = enum
    ## When the en passant square is written.
    Legal
      ## If there is a legal en passant capture.
    PseudoLegal
      ## If there is a pseudo-legal en passant capture.
    Always
      ## After every pawn move of two squares.

func epSquare*(board: Board, mode: EnPassantMode): Option[Square] =
  ## Gets the en passant square, or none if it is not written in this mode.
  let isWritten =
    case mode
    of EnPassantMode.Legal: board.hasLegalEnPassant
    of EnPassantMode.PseudoLegal: board.hasPseudoLegalEnPassant
    of EnPassantMode.Always: true
  if isWritten: board.epSquare else: none[Square]()

func epd*(board: Board, enPassant = EnPassantMode.Legal): string =
  ## Gets the position as an EPD, which is a FEN without the move counters.
  ##
  ## Castling rights that are impossible in the position are left out.
  result = board.boardFen
  result.add(if board.turn == White: " w " else: " b ")

  let rights = board.cleanCastlingRights
  for right in CastlingRight:
    if right in rights:
      result.add(castlingSymbols[right])
  if rights == {}:
    result.add('-')

  let epSquare = board.epSquare(enPassant)
  result.add(' ')
  result.add(if epSquare.isSome: epSquare.get.name else: "-")

func fen*(board: Board, enPassant = EnPassantMode.Legal): string =
  ## Gets the FEN of the position.
  ##
  ## Castling rights that are impossible in the position are left out.
  result = board.epd(enPassant)
  result.add(' ')
  result.add($board.halfmoveClock)
  result.add(' ')
  result.add($board.fullmoveNumber)

func parseCastlingRights(text: string): Option[set[CastlingRight]] =
  ## Reads the castling part of a FEN, with the letters in any order.
  var rights: set[CastlingRight] = {}
  if text != "-":
    for c in text:
      var known = false
      for right in CastlingRight:
        if c == castlingSymbols[right] and right notin rights:
          rights.incl(right)
          known = true
      if not known:
        return none[set[CastlingRight]]()
  some(rights)

func fromFen*(_: typedesc[Board], fen: string): Result[Board, string] =
  ## Creates a board from a FEN.
  ##
  ## Only the part with the pieces is required. Without the others, white is to
  ## move, nobody can castle or capture en passant, and the game starts.
  ##
  ## The position may be impossible. See `status`.
  const defaults = ["", "w", "-", "-", "0", "1"]
  var parts = fen.splitWhitespace()
  if parts.len == 0:
    return err("empty fen")
  if parts.len > defaults.len:
    return err("expected at most 6 parts in fen: " & fen)
  for i in parts.len ..< defaults.len:
    parts.add(defaults[i])

  let base = ? BaseBoard.fromBoardFen(parts[0])

  if parts[1] != "w" and parts[1] != "b":
    return err("expected 'w' or 'b' for turn part of fen: " & fen)
  let turn = if parts[1] == "w": White else: Black

  let castlingRights = parseCastlingRights(parts[2])
  if castlingRights.isNone:
    return err("invalid castling part in fen: " & fen)

  let epSquare = Square.fromName(parts[3])
  if epSquare.isNone and parts[3] != "-":
    return err("invalid en passant part in fen: " & fen)

  let halfmoveClock = parseCount(parts[4])
  if halfmoveClock.isNone:
    return err("invalid half-move clock in fen: " & fen)

  # Some programs start counting the moves at 0.
  let fullmoveNumber = parseCount(parts[5])
  if fullmoveNumber.isNone:
    return err("invalid fullmove number in fen: " & fen)

  return ok(initBoard(base, turn, castlingRights.get, epSquare,
                      halfmoveClock.get, max(fullmoveNumber.get, 1)))
