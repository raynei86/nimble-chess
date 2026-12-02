import std/[options, unittest]
import nimblechess

suite "SquareSet":
  test "equality":
    let a1 = SquareSet(bbRank4)
    let a2 = SquareSet(bbRank4)
    let b1 = SquareSet(bbRank5 or bbRank6)
    let b2 = SquareSet(bbRank5 or bbRank6)

    check a1 == a2
    check b1 == b2
    check a1 != b1
    check a2 != b2

    check SquareSet(bbAll) == SquareSet(bbAll)
    check SquareSet(999'u64).mask == 999
    check initSquareSet({Square.B8}) == SquareSet(bbB8)

  test "string conversion":
    let expected = """. . . . . . . 1
. 1 . . . . . .
. . . . . . . .
. . . . . . . .
. . . . . . . .
. . . . . . . .
. . . . . . . .
1 1 1 1 1 1 1 1"""

    let bb = SquareSet(bbH8 or bbB7 or bbRank1)
    check $bb == expected

  test "iteration":
    let bb = SquareSet(bbG7 or bbG8)
    var forward: seq[Square]
    for square in bb:
      forward.add(square)
    check forward == @[Square.G7, Square.G8]

    var reversed: seq[Square]
    for square in bb.itemsReversed:
      reversed.add(square)
    check reversed == @[Square.G8, Square.G7]

  test "arithmetic":
    check SquareSet(bbRank2) * SquareSet(bbFileD) == SquareSet(bbD2)
    check SquareSet(bbAll) + SquareSet(bbEmpty) == SquareSet(bbAll)
    check SquareSet(bbC1) + SquareSet(bbFileC) == SquareSet(bbFileC)

    var bb = SquareSet(bbEmpty)
    bb = bb.symmetricDifference(SquareSet(bbAll))
    check bb == SquareSet(bbAll)
    bb = bb * SquareSet(bbE4)
    check bb == SquareSet(bbE4)
    bb = bb + SquareSet(bbRank4)
    check bb == SquareSet(bbRank4)

    check (SquareSet(bbF3) << 1) == SquareSet(bbG3)
    check (SquareSet(bbC8) >> 2) == SquareSet(bbA8)

    bb = SquareSet(bbD1)
    bb = bb << 1
    check bb == SquareSet(bbE1)
    bb = bb >> 2
    check bb == SquareSet(bbC1)

  test "set operations":
    let examples = [
      bbEmpty, bbA1, bbA2, bbRank1, bbRank2, bbFileA, bbFileE,
    ]
    for a in examples:
      check SquareSet(a).mask == a

    check SquareSet(bbA1) <= SquareSet(bbA1 or bbH1)
    check SquareSet(bbA1) < SquareSet(bbA1 or bbH1)
    check not (SquareSet(bbA1) < SquareSet(bbA1))
    check SquareSet(bbA1 or bbH1) >= SquareSet(bbA1)
    check (SquareSet(bbA1) * SquareSet(bbH1)) == initSquareSet()

  test "mutable operations":
    var squares = SquareSet(bbA1)
    squares = squares + SquareSet(bbFileH)
    check squares == SquareSet(bbA1 or bbFileH)

    squares = squares * SquareSet(bbRank8)
    check squares == SquareSet(bbH8)

    squares = squares - SquareSet(bbA1)
    check squares == SquareSet(bbH8)

    squares = squares.symmetricDifference(SquareSet(bbA1))
    check squares == SquareSet(bbA1 or bbH8)

    squares.incl(Square.A3)
    check squares == SquareSet(bbA1 or bbA3 or bbH8)

    squares.excl(Square.H8)
    check squares == SquareSet(bbA1 or bbA3)

    squares.excl(Square.H8)
    squares.excl(Square.A1)
    check squares == SquareSet(bbA3)

    squares.clear()
    check squares == initSquareSet()

    check squares.pop() == none(Square)
    squares.incl(Square.C7)
    check squares.pop() == some(Square.C7)
    check squares == initSquareSet()

  test "from square":
    check SquareSet.fromSquare(Square.H5).mask == bbH5
    check SquareSet.fromSquare(Square.C2).mask == bbC2

  test "carry rippler":
    var count = 0
    for subset in SquareSet(bbD1).carryRippler:
      inc count
    check count == 2

    count = 0
    for subset in SquareSet(bbFileB).carryRippler:
      inc count
    check count == 256

  test "mirror":
    check SquareSet(0x00A2_0900_0004_A600'u64).mirror().mask ==
      0x00A6_0400_0009_A200'u64
    check SquareSet(0x1E22_2212_0E0A_1222'u64).mirror().mask ==
      0x2212_0A0E_1222_221E'u64

  test "length and complement":
    check len(not SquareSet(bbAll)) == 0
    check len(not SquareSet(bbBackranks)) == 48
    check card(SquareSet(bbCenter)) == 4

  test "ray and between":
    check SquareSet.ray(Square.E2, Square.B5) ==
      SquareSet(bbA6 or bbB5 or bbC4 or bbD3 or bbE2 or bbF1)
    check SquareSet.between(Square.E2, Square.B5) ==
      SquareSet(bbD3 or bbC4)
    check SquareSet.ray(Square.E2, Square.G7) == initSquareSet()
