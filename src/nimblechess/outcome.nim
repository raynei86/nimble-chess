## Termination reasons and game outcomes.

import std/options
import ./piece
export options

type
  Termination* {.pure.} = enum
    ## A reason for a game to be over.
    Checkmate
    Stalemate
    InsufficientMaterial
    SeventyfiveMoves
    FivefoldRepetition
    FiftyMoves
    ThreefoldRepetition
    VariantWin
    VariantLoss
    VariantDraw

  Outcome* = object
    ## Information about the outcome of an ended game.
    termination*: Termination
    winner*: Option[Color]

func result*(outcome: Outcome): string =
  ## Gets the result as `1-0`, `0-1` or `1/2-1/2`.
  if outcome.winner.isNone:
    "1/2-1/2"
  elif outcome.winner.get == Color.White:
    "1-0"
  else:
    "0-1"
