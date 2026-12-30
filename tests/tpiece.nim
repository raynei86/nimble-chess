import std/[hashes, sets]
import nimblechess/piece
import ./minitest

suite "Piece":
  test "equality":
    let a = Piece(pieceType: PieceType.Bishop, color: Color.White)
    let b = Piece(pieceType: PieceType.King, color: Color.Black)
    let c = Piece(pieceType: PieceType.King, color: Color.White)
    let d1 = Piece(pieceType: PieceType.Bishop, color: Color.White)
    let d2 = Piece(pieceType: PieceType.Bishop, color: Color.White)

    var pieces = initHashSet[Piece]()
    for piece in [a, b, c, d1, d2]:
      pieces.incl(piece)
    check pieces.len == 3

    check a == d1
    check d1 == a
    check d1 == d2
    check a != b
    check b != c
    check b != d1
    check a != c

  test "piece type symbols":
    check PieceType.Pawn.symbol == 'p'
    check PieceType.Knight.symbol == 'n'
    check PieceType.Bishop.symbol == 'b'
    check PieceType.Rook.symbol == 'r'
    check PieceType.Queen.symbol == 'q'
    check PieceType.King.symbol == 'k'

    for pieceType in PieceType:
      check PieceType.fromSymbol(pieceType.symbol) == some(pieceType)
    check PieceType.fromSymbol('N') == some(PieceType.Knight)
    check PieceType.fromSymbol('x').isNone

  test "from symbol":
    let whiteKnight = Piece.fromSymbol('N').get
    check whiteKnight.color == Color.White
    check whiteKnight.pieceType == PieceType.Knight
    check whiteKnight.symbol == 'N'
    check $whiteKnight == "N"

    let blackQueen = Piece.fromSymbol('q').get
    check blackQueen.color == Color.Black
    check blackQueen.pieceType == PieceType.Queen
    check blackQueen.symbol == 'q'
    check $blackQueen == "q"

  test "only piece letters are symbols":
    for code in 0..255:
      let symbol = chr(code)
      let piece = Piece.fromSymbol(symbol)
      check piece.isSome == (symbol in "pnbrqkPNBRQK")
      check PieceType.fromSymbol(symbol).isSome == piece.isSome
      if piece.isSome:
        check piece.get.symbol == symbol

  test "hash":
    var pieces = initHashSet[Piece]()
    for symbol in "pnbrqkPNBRQK":
      pieces.incl(Piece.fromSymbol(symbol).get)
    check pieces.len == 12

    var hashes = initHashSet[Hash]()
    for piece in pieces:
      hashes.incl(hash(piece))
    check hashes.len == 12

  test "unicode symbol":
    check Piece.fromSymbol('N').get.unicodeSymbol == "♘"
    check Piece.fromSymbol('q').get.unicodeSymbol == "♛"
    check Piece.fromSymbol('N').get.unicodeSymbol(invertColor = true) == "♞"
    check Piece.fromSymbol('q').get.unicodeSymbol(invertColor = true) == "♕"
