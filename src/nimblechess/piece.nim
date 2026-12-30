## Pieces, piece types and colors.

import std/[hashes, options, strutils]
export options

type
  Color* {.pure.} = enum
    ## The color of a piece or the side to move.
    Black = 0
    White = 1

  PieceType* {.pure.} = enum
    ## The type of a piece, without its color.
    Pawn = 1
    Knight
    Bishop
    Rook
    Queen
    King

  Piece* = object
    ## A piece with a type and a color.
    pieceType*: PieceType
    color*: Color

const
  pieceSymbols: array[PieceType, char] = ['p', 'n', 'b', 'r', 'q', 'k']
  unicodePieceSymbols: array[Color, array[PieceType, string]] = [
    ["♟", "♞", "♝", "♜", "♛", "♚"],
    ["♙", "♘", "♗", "♖", "♕", "♔"],
  ]

func opponent*(color: Color): Color =
  ## Gets the opposite color.
  if color == White: Black else: White

func symbol*(pieceType: PieceType): char =
  ## Gets the lowercase symbol of a piece type, such as `p` or `k`.
  pieceSymbols[pieceType]

func symbol*(piece: Piece): char =
  ## Gets the symbol of a piece: uppercase for white pieces, lowercase for
  ## black pieces.
  let symbol = piece.pieceType.symbol
  if piece.color == White: symbol.toUpperAscii() else: symbol

func unicodeSymbol*(piece: Piece, invertColor = false): string =
  ## Gets the Unicode symbol of a piece.
  ##
  ## If `invertColor` is true, the symbol of the opposite color is returned.
  let color = if invertColor: opponent(piece.color) else: piece.color
  unicodePieceSymbols[color][piece.pieceType]

func fromSymbol*(_: typedesc[PieceType], symbol: char): Option[PieceType] =
  ## Gets the piece type for a symbol such as `N` or `q`, ignoring its case.
  ##
  ## Returns none if the symbol is not one of `pnbrqkPNBRQK`.
  let lower = symbol.toLowerAscii()
  for pieceType in PieceType:
    if pieceSymbols[pieceType] == lower:
      return some(pieceType)

  none[PieceType]()

func fromSymbol*(_: typedesc[Piece], symbol: char): Option[Piece] =
  ## Creates a piece from a symbol such as `N` or `q`.
  ##
  ## Returns none if the symbol is not one of `pnbrqkPNBRQK`.
  let pieceType = PieceType.fromSymbol(symbol)
  if pieceType.isNone:
    return none[Piece]()

  let color = if symbol in {'A'..'Z'}: White else: Black
  some(Piece(pieceType: pieceType.get, color: color))

func hash*(piece: Piece): Hash =
  hash(ord(piece.pieceType) * 2 + ord(piece.color))

func `$`*(piece: Piece): string =
  $piece.symbol
