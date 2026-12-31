## Sets up positions for tests, until `board.nim` can read a FEN again.

import std/strutils
import nimblechess/board
import ./minitest

proc number(text: string): int =
  result = 0
  for digit in text:
    result = result * 10 + ord(digit) - ord('0')

proc position*(fen: string): Board =
  ## Creates a board from a valid FEN with all six parts.
  let parts = fen.split(' ')
  result = Board()
  result.base = valueOf(BaseBoard.fromBoardFen(parts[0]))
  result.turn = if parts[1] == "w": White else: Black

  var rights: set[CastlingRight] = {}
  if 'K' in parts[2]: rights.incl(WhiteKingside)
  if 'Q' in parts[2]: rights.incl(WhiteQueenside)
  if 'k' in parts[2]: rights.incl(BlackKingside)
  if 'q' in parts[2]: rights.incl(BlackQueenside)
  result.castlingRights = rights

  result.epSquare = Square.fromName(parts[3])
  result.halfmoveClock = number(parts[4])
  result.fullmoveNumber = number(parts[5])

proc move*(uci: string): Move =
  ## Creates a move from a valid UCI string.
  Move.fromUci(uci).get
