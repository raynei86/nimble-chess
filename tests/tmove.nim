import std/sets
import nimblechess/move
import ./minitest

suite "Move":
  test "equality":
    let a = Move(fromSquare: Square.A1, toSquare: Square.A2)
    let b = Move(fromSquare: Square.A1, toSquare: Square.A2)
    let c = Move(fromSquare: Square.H7, toSquare: Square.H8,
                 promotion: some(PieceType.Bishop))
    let d1 = Move(fromSquare: Square.H7, toSquare: Square.H8)
    let d2 = Move(fromSquare: Square.H7, toSquare: Square.H8)

    check a == b
    check b == a
    check d1 == d2
    check a != c
    check c != d1
    check b != d1
    check not (d1 != d2)

  test "uci parsing":
    check Move.fromUci("b5c7").get.uci == "b5c7"
    check Move.fromUci("e7e8q").get.uci == "e7e8q"
    check Move.fromUci("P@e4").get.uci == "P@e4"
    check Move.fromUci("B@f4").get.uci == "B@f4"
    check Move.fromUci("0000").get.uci == "0000"

    let promotion = Move.fromUci("e7e8q").get
    check promotion.fromSquare == Square.E7
    check promotion.toSquare == Square.E8
    check promotion.promotion == some(PieceType.Queen)
    check promotion.drop.isNone

    let drop = Move.fromUci("P@e4").get
    check drop.toSquare == Square.E4
    check drop.promotion.isNone
    check drop.drop == some(PieceType.Pawn)

  test "uci ignores the case of pieces":
    check Move.fromUci("e7e8Q").get.uci == "e7e8q"
    check Move.fromUci("q@e4").get.uci == "Q@e4"

  test "uci round trip":
    for fromSquare in Square:
      for toSquare in Square:
        let uci = fromSquare.name & toSquare.name
        let move = Move.fromUci(uci)
        if fromSquare != toSquare:
          check move.get == Move(fromSquare: fromSquare, toSquare: toSquare)
          check move.get.uci == uci
        elif fromSquare != Square.A1:
          check move.isNone

  test "invalid uci":
    for uci in ["", "N", "z1g3", "Q@g9", "e2e2", "e2e", "e2e4qq", "e7e8x",
                "x@e4", "00000", "e2-e4"]:
      check Move.fromUci(uci).isNone

  test "pack":
    check pack(Move.fromUci("g7g8q").get) ==
      (uint16(Square.G7.ord) or (uint16(Square.G8.ord) shl 6) or
        (uint16(PieceType.Queen.ord) shl 12))
    check pack(Move.null) == 0x8000'u16
    check pack(Move.fromUci("N@f3").get) ==
      (uint16(Square.F3.ord) or (uint16(Square.F3.ord) shl 6) or
        (uint16(PieceType.Knight.ord) shl 12) or 0x8000'u16)

    for uci in ["b5c7", "e7e8q", "a2a1k", "P@e4", "K@h8", "0000"]:
      let move = Move.fromUci(uci).get
      check Move.fromPacked(pack(move)) == move

    for packed in 0..0xFFFF:
      let move = Move.fromPacked(uint16(packed))
      check Move.fromPacked(pack(move)) == move

  test "null move":
    check Move.null.isNull
    check Move.fromUci("0000").get.isNull
    check Move.fromUci("a1a1").get.isNull
    check not Move.fromUci("e2e4").get.isNull
    check $Move.null == "0000"

  test "hash":
    var moves = initHashSet[Move]()
    for uci in ["b5c7", "e7e8q", "P@e4", "0000"]:
      moves.incl(Move.fromUci(uci).get)
    check moves.len == 4
