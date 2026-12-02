import std/[options, random, unittest]
import nimblechess

func refSliding(square: Square, occupied: Bitboard,
                deltas: openArray[int]): Bitboard =
  ## Walks each ray until it leaves the board or hits an occupied square.
  for delta in deltas:
    var current = square.ord
    while true:
      current += delta
      if current < 0 or current >= 64 or
          squareDistance(Square(current), Square(current - delta)) > 2:
        break
      result = result or bbSquares[Square(current)]
      if (occupied and bbSquares[Square(current)]) != 0:
        break

func refRay(a, b: Square): Bitboard =
  if a == b:
    return bbEmpty

  let fileA = int(squareFile(a))
  let fileB = int(squareFile(b))
  let rankA = int(squareRank(a))
  let rankB = int(squareRank(b))
  let fileDelta = fileB - fileA
  let rankDelta = rankB - rankA

  if fileDelta != 0 and rankDelta != 0 and abs(fileDelta) != abs(rankDelta):
    return bbEmpty

  let fileStep =
    if fileDelta == 0: 0
    elif fileDelta > 0: 1
    else: -1
  let rankStep =
    if rankDelta == 0: 0
    elif rankDelta > 0: 1
    else: -1

  var file = fileA
  var rank = rankA
  while file in 0..7 and rank in 0..7:
    result = result or bbSquares[square(FileIndex(file), RankIndex(rank))]
    file += fileStep
    rank += rankStep

  file = fileA - fileStep
  rank = rankA - rankStep
  while file in 0..7 and rank in 0..7:
    result = result or bbSquares[square(FileIndex(file), RankIndex(rank))]
    file -= fileStep
    rank -= rankStep

func refBetween(a, b: Square): Bitboard =
  if a == b:
    return bbEmpty

  let fileA = int(squareFile(a))
  let fileB = int(squareFile(b))
  let rankA = int(squareRank(a))
  let rankB = int(squareRank(b))
  let fileDelta = fileB - fileA
  let rankDelta = rankB - rankA

  if fileDelta != 0 and rankDelta != 0 and abs(fileDelta) != abs(rankDelta):
    return bbEmpty

  let fileStep =
    if fileDelta == 0: 0
    elif fileDelta > 0: 1
    else: -1
  let rankStep =
    if rankDelta == 0: 0
    elif rankDelta > 0: 1
    else: -1

  var file = fileA + fileStep
  var rank = rankA + rankStep
  while file != fileB or rank != rankB:
    result = result or bbSquares[square(FileIndex(file), RankIndex(rank))]
    file += fileStep
    rank += rankStep

suite "Square":
  test "square, file and rank":
    for square in Square:
      check square(squareFile(square), squareRank(square)) == square
      check parseSquare(squareName(square)) == some(square)

  test "parse square":
    check parseSquare("a1") == some(Square.A1)
    check parseSquare("h8") == some(Square.H8)
    check parseSquare("A1").isNone
    check parseSquare("a0").isNone
    check parseSquare("a9").isNone
    check parseSquare("").isNone

  test "parse file":
    for file in low(FileIndex)..high(FileIndex):
      check parseFile(fileName(file)) == some(file)
    check parseFile("A").isNone
    check parseFile("i").isNone

  test "parse rank":
    for rank in low(RankIndex)..high(RankIndex):
      check parseRank(rankName(rank)) == some(rank)
    check parseRank("0").isNone
    check parseRank("9").isNone

  test "distances":
    check squareDistance(Square.A1, Square.A1) == 0
    check squareDistance(Square.A1, Square.H8) == 7
    check squareDistance(Square.E1, Square.E8) == 7
    check squareDistance(Square.A4, Square.H4) == 7
    check squareDistance(Square.D4, Square.E5) == 1

    check squareManhattanDistance(Square.A1, Square.A1) == 0
    check squareManhattanDistance(Square.A1, Square.H8) == 14
    check squareManhattanDistance(Square.E1, Square.E8) == 7
    check squareManhattanDistance(Square.A4, Square.H4) == 7
    check squareManhattanDistance(Square.D4, Square.E5) == 2

    check squareKnightDistance(Square.A1, Square.A1) == 0
    check squareKnightDistance(Square.A1, Square.H8) == 6
    check squareKnightDistance(Square.G1, Square.F3) == 1
    check squareKnightDistance(Square.E1, Square.E8) == 5
    check squareKnightDistance(Square.A4, Square.H4) == 5
    check squareKnightDistance(Square.A1, Square.B1) == 3
    check squareKnightDistance(Square.A1, Square.C3) == 4
    check squareKnightDistance(Square.A1, Square.B2) == 4
    check squareKnightDistance(Square.C1, Square.B2) == 2

  test "flip":
    check squareFlipVertical(Square.B1) == Square.B8
    check squareFlipHorizontal(Square.B1) == Square.G1
    check squareFlipDiagonal(Square.B1) == Square.A2
    check squareFlipAntiDiagonal(Square.B1) == Square.H7

    for square in Square:
      check squareFlipVertical(squareFlipVertical(square)) == square
      check squareFlipHorizontal(squareFlipHorizontal(square)) == square
      check squareFlipDiagonal(squareFlipDiagonal(square)) == square
      check squareFlipAntiDiagonal(squareFlipAntiDiagonal(square)) == square
      check bbSquares[squareFlipVertical(square)] ==
        flipVertical(bbSquares[square])
      check bbSquares[squareFlipHorizontal(square)] ==
        flipHorizontal(bbSquares[square])
      check bbSquares[squareFlipDiagonal(square)] ==
        flipDiagonal(bbSquares[square])
      check bbSquares[squareFlipAntiDiagonal(square)] ==
        flipAntiDiagonal(bbSquares[square])

  test "rotate":
    check squareRotate90(Square.A1) == Square.A8
    check squareRotate90(Square.A3) == Square.C8
    check squareRotate180(Square.A1) == Square.H8
    check squareRotate180(Square.A3) == Square.H6
    check squareRotate270(Square.A1) == Square.H1
    check squareRotate270(Square.A3) == Square.F1

    for square in Square:
      check squareRotate90(squareRotate90(square)) == squareRotate180(square)
      check squareRotate90(squareRotate270(square)) == square
      check squareRotate180(squareRotate180(square)) == square
      check bbSquares[squareRotate90(square)] == rotate90(bbSquares[square])
      check bbSquares[squareRotate180(square)] == rotate180(bbSquares[square])
      check bbSquares[squareRotate270(square)] == rotate270(bbSquares[square])

  test "mirror":
    for square in Square:
      check squareMirror(square) == squareFlipVertical(square)
      check squaresMirrored[square] == squareFlipVertical(square)

suite "Bitboard":
  test "shifts":
    let shifts = [
      shiftDown, shift2Down, shiftUp, shift2Up, shiftRight, shift2Right,
      shiftLeft, shift2Left, shiftUpLeft, shiftUpRight, shiftDownLeft,
      shiftDownRight,
    ]
    for shift in shifts:
      for square in Square:
        let shifted = shift(bbSquares[square])
        check popcount(shifted) <= 1
        check popcount(shifted and bbAll) == popcount(shifted)

    check shiftUp(bbSquares[Square.A1]) == bbSquares[Square.A2]
    check shiftDown(bbSquares[Square.H8]) == bbSquares[Square.H7]
    check shiftDown(bbSquares[Square.A1]) == bbEmpty
    check shiftUp(bbSquares[Square.H8]) == bbEmpty
    check shiftRight(bbSquares[Square.H1]) == bbEmpty
    check shiftLeft(bbSquares[Square.A1]) == bbEmpty

  test "flip and rotate":
    let letterR = 0x1E22_2212_0E0A_1222'u64
    check flipVertical(bbAll) == bbAll
    check flipHorizontal(bbAll) == bbAll
    check flipDiagonal(bbAll) == bbAll
    check flipAntiDiagonal(bbAll) == bbAll
    check rotate90(bbAll) == bbAll
    check rotate180(bbAll) == bbAll
    check rotate270(bbAll) == bbAll

    check flipVertical(letterR) == 0x2212_0A0E_1222_221E'u64
    check flipHorizontal(letterR) == 0x7844_4448_7050_4844'u64
    check flipDiagonal(letterR) == 0x0000_6192_8C88_FF00'u64
    check flipAntiDiagonal(letterR) == 0x00FF_1131_4986_0000'u64
    check rotate90(letterR) == 0x00FF_888C_9261_0000'u64
    check rotate180(letterR) == 0x4448_5070_4844_4478'u64
    check rotate270(letterR) == 0x0000_8649_3111_FF00'u64

  test "least and most significant bit":
    check lsb(bbEmpty).isNone
    check msb(bbEmpty).isNone
    check lsb(bbSquares[Square.G7] or bbSquares[Square.G8]) == some(Square.G7)
    check msb(bbSquares[Square.G7] or bbSquares[Square.G8]) == some(Square.G8)

  test "scan":
    let bb = bbSquares[Square.G7] or bbSquares[Square.G8]

    var forward: seq[Square]
    for square in scanForward(bb):
      forward.add(square)
    check forward == @[Square.G7, Square.G8]

    var reversed: seq[Square]
    for square in scanReversed(bb):
      reversed.add(square)
    check reversed == @[Square.G8, Square.G7]

  test "attacks":
    randomize(42)
    var occupancies = @[bbEmpty, bbAll, bbCorners, bbCenter]
    for _ in 0..99:
      occupancies.add((uint64(rand(0xFFFF_FFFF)) shl 32) or
        uint64(rand(0xFFFF_FFFF)))

    for occupied in occupancies:
      for square in Square:
        check diagonalAttacks(square, occupied) ==
          refSliding(square, occupied, [-9, -7, 7, 9])
        check fileAttacks(square, occupied) ==
          refSliding(square, occupied, [-8, 8])
        check rankAttacks(square, occupied) ==
          refSliding(square, occupied, [-1, 1])

    for square in Square:
      check bbKnightAttacks[square] ==
        refSliding(square, bbAll, [17, 15, 10, 6, -17, -15, -10, -6])
      check bbKingAttacks[square] ==
        refSliding(square, bbAll, [9, 8, 7, 1, -9, -8, -7, -1])
      check bbPawnAttacks[Color.White][square] ==
        refSliding(square, bbAll, [7, 9])
      check bbPawnAttacks[Color.Black][square] ==
        refSliding(square, bbAll, [-7, -9])

  test "ray and between":
    for a in Square:
      for b in Square:
        check ray(a, b) == refRay(a, b)
        check between(a, b) == refBetween(a, b)
