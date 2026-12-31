## Shorthands for positions and moves in tests.

import nimblechess/[board, fen]
import ./minitest

proc position*(fen: string): Board =
  ## Creates a board from a valid FEN.
  valueOf(Board.fromFen(fen))

proc move*(uci: string): Move =
  ## Creates a move from a valid UCI string.
  Move.fromUci(uci).get
