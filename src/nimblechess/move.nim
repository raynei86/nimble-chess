## Chess moves, including promotions.

import std/[hashes, options, strutils]
import ./piece
import ./bitboard
export piece, bitboard

type
  Move* = object
    ## A move from one square to another, optionally promoting a pawn.
    fromSquare*: Square
    toSquare*: Square
    promotion*: Option[PieceType]

func null*(_: typedesc[Move]): Move =
  ## Gets the null move, which passes the turn.
  Move(fromSquare: Square.A1, toSquare: Square.A1)

func isNull*(move: Move): bool =
  ## Tests if a move is the null move.
  move.fromSquare == Square.A1 and move.toSquare == Square.A1 and
    move.promotion.isNone

func uci*(move: Move): string =
  ## Gets the UCI string of a move.
  if move.promotion.isSome:
    move.fromSquare.name & move.toSquare.name & move.promotion.get.symbol
  elif not move.isNull:
    move.fromSquare.name & move.toSquare.name
  else:
    "0000"

func pack*(move: Move): uint16 =
  ## Packs a move into its 16-bit binary representation.
  if not move.isNull:
    let promotion =
      if move.promotion.isSome: uint16(move.promotion.get.ord) else: 0'u16
    uint16(move.fromSquare.ord) or
      (uint16(move.toSquare.ord) shl 6) or
      (promotion shl 12)
  else:
    0x8000'u16

func fromPacked*(_: typedesc[Move], packed: uint16): Move =
  ## Unpacks a move from its 16-bit binary representation.
  ##
  ## Returns the null move if the highest bit is set.
  if (packed and 0x8000) != 0:
    return Move.null

  let fromSquare = Square(int(packed and 0x3F))
  let toSquare = Square(int((packed shr 6) and 0x3F))
  let pieceType = (packed shr 12) and 0x7

  let promotion =
    if pieceType in 1'u16..6'u16:
      some(PieceType(int(pieceType)))
    else:
      none[PieceType]()
  Move(fromSquare: fromSquare, toSquare: toSquare, promotion: promotion)

func fromUci*(_: typedesc[Move], uci: string): Option[Move] =
  ## Parses a UCI move string.
  ##
  ## Returns none if the string is malformed or if both squares are the same.
  ## The null move is `0000`, but `a1a1` is accepted as well.
  if uci == "0000":
    return some(Move.null)

  if uci.len in 4..5:
    let fromSquare = Square.fromName(uci[0..1])
    let toSquare = Square.fromName(uci[2..3])
    if fromSquare.isNone or toSquare.isNone:
      return none[Move]()

    var promotion = none[PieceType]()
    if uci.len == 5:
      promotion = PieceType.fromSymbol(uci[4])
      if promotion.isNone:
        return none[Move]()

    if fromSquare.get == toSquare.get and fromSquare.get != Square.A1:
      return none[Move]()

    return some(Move(fromSquare: fromSquare.get, toSquare: toSquare.get,
                     promotion: promotion))

  none[Move]()

func hash*(move: Move): Hash =
  result = hash(ord(move.fromSquare))
  result = result !& hash(ord(move.toSquare))
  result = result !& hash(
    if move.promotion.isSome: ord(move.promotion.get) else: 0)
  result = !$result

func `$`*(move: Move): string =
  move.uci()
