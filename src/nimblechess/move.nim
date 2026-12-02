## Chess moves, including promotions and drops.

import std/[hashes, options, strutils]
import ./piece
import ./bitboard
export piece, bitboard

type
  Move* = object
    ## A move from one square to another, optionally promoting or dropping a
    ## piece.
    fromSquare*: Square
    toSquare*: Square
    promotion*: Option[PieceType]
    drop*: Option[PieceType]

func null*(_: typedesc[Move]): Move =
  ## Gets the null move, which passes the turn.
  Move(fromSquare: Square.A1, toSquare: Square.A1)

func isNull*(move: Move): bool =
  ## Tests if a move is the null move.
  move.fromSquare == Square.A1 and move.toSquare == Square.A1 and
    move.promotion.isNone and move.drop.isNone

func uci*(move: Move): string =
  ## Gets the UCI string of a move.
  if move.drop.isSome:
    pieceSymbol(move.drop.get).toUpperAscii() & "@" & squareName(move.toSquare)
  elif move.promotion.isSome:
    squareName(move.fromSquare) & squareName(move.toSquare) &
      pieceSymbol(move.promotion.get)
  elif not move.isNull:
    squareName(move.fromSquare) & squareName(move.toSquare)
  else:
    "0000"

func pack*(move: Move): uint16 =
  ## Packs a move into its 16-bit binary representation.
  if move.drop.isSome:
    uint16(move.toSquare.ord) or
      (uint16(move.toSquare.ord) shl 6) or
      (uint16(move.drop.get.ord) shl 12) or
      0x8000'u16
  elif not move.isNull:
    let promotion =
      if move.promotion.isSome: uint16(move.promotion.get.ord) else: 0'u16
    uint16(move.fromSquare.ord) or
      (uint16(move.toSquare.ord) shl 6) or
      (promotion shl 12)
  else:
    0x8000'u16

func fromPacked*(_: typedesc[Move], packed: uint16): Move =
  ## Unpacks a move from its 16-bit binary representation.
  let fromSquare = Square(int(packed and 0x3F))
  let toSquare = Square(int((packed shr 6) and 0x3F))
  let pieceType = (packed shr 12) and 0x7

  if (packed and 0x8000) == 0:
    let promotion =
      if pieceType in 1'u16..6'u16:
        some(PieceType(int(pieceType)))
      else:
        none(PieceType)
    Move(fromSquare: fromSquare, toSquare: toSquare, promotion: promotion)
  elif pieceType in 1'u16..6'u16:
    Move(fromSquare: toSquare, toSquare: toSquare,
         drop: some(PieceType(int(pieceType))))
  else:
    Move.null

func fromUci*(_: typedesc[Move], uci: string): Option[Move] =
  ## Parses a UCI move string.
  if uci == "0000":
    return some(Move.null)

  if uci.len == 4 and uci[1] == '@':
    let piece = Piece.fromSymbol($uci[0])
    let target = parseSquare(uci[2..3])
    if piece.isSome and target.isSome:
      let square = target.get
      return some(Move(fromSquare: square, toSquare: square,
                       drop: some(piece.get.pieceType)))
    return none(Move)

  if uci.len in 4..5:
    let fromSquare = parseSquare(uci[0..1])
    let toSquare = parseSquare(uci[2..3])
    if fromSquare.isNone or toSquare.isNone:
      return none(Move)

    var promotion = none(PieceType)
    if uci.len == 5:
      let piece = Piece.fromSymbol($uci[4])
      if piece.isNone:
        return none(Move)
      promotion = some(piece.get.pieceType)

    if fromSquare.get == toSquare.get and fromSquare.get != Square.A1:
      return none(Move)

    return some(Move(fromSquare: fromSquare.get, toSquare: toSquare.get,
                     promotion: promotion))

  none(Move)

func hash*(move: Move): Hash =
  result = hash(ord(move.fromSquare))
  result = result !& hash(ord(move.toSquare))
  result = result !& hash(
    if move.promotion.isSome: ord(move.promotion.get) else: 0)
  result = result !& hash(if move.drop.isSome: ord(move.drop.get) else: 0)
  result = !$result

func `$`*(move: Move): string =
  move.uci()
