## Pieces, piece types and colors.

import std/[hashes, strutils]
import results
export results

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
  pieceSymbols: array[PieceType, string] = ["p", "n", "b", "r", "q", "k"]
  unicodePieceSymbols: array[Color, array[PieceType, string]] = [
    ["♟", "♞", "♝", "♜", "♛", "♚"],
    ["♙", "♘", "♗", "♖", "♕", "♔"],
  ]

func opponent*(color: Color): Color =
  ## Gets the opposite color.
  if color == White: Black else: White

func pieceSymbol*(pieceType: PieceType): string =
  ## Gets the lowercase symbol of a piece type, such as `p` or `k`.
  pieceSymbols[pieceType]

func symbol*(piece: Piece): string =
  ## Gets the symbol of a piece: uppercase for white pieces, lowercase for
  ## black pieces.
  if piece.color == White:
    pieceSymbol(piece.pieceType).toUpperAscii()
  else:
    pieceSymbol(piece.pieceType)

func unicodeSymbol*(piece: Piece, invertColor = false): string =
  ## Gets the Unicode symbol of a piece.
  ##
  ## If `invertColor` is true, the symbol of the opposite color is returned.
  let color = if invertColor: opponent(piece.color) else: piece.color
  unicodePieceSymbols[color][piece.pieceType]

func fromSymbol*(_: typedesc[Piece], symbol: string): Result[Piece, string] =
  ## Creates a piece from a symbol such as `N` or `q`.
  ##
  ## Returns an error if the symbol is not one of `pnbrqkPNBRQK`.
  if symbol.len == 1:
    let lower = symbol.toLowerAscii()
    for pieceType in PieceType:
      if pieceSymbols[pieceType] == lower:
        let color = if symbol[0] in {'A'..'Z'}: White else: Black
        return ok(Piece(pieceType: pieceType, color: color))
  return err("invalid piece symbol: " & symbol)

func hash*(piece: Piece): Hash =
  hash(ord(piece.pieceType) * 2 + ord(piece.color))

func `$`*(piece: Piece): string =
  piece.symbol()
