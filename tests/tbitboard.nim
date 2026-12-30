import std/random
import nimblechess/[bitboard, piece]
import ./minitest

func refSliding(square: Square, occupied: Bitboard,
                deltas: openArray[int]): Bitboard =
  ## Walks each ray until it leaves the board or hits an occupied square.
  result = bbEmpty
  for delta in deltas:
    var current = square.ord
    while true:
      current += delta
      if current < 0 or current >= 64 or
          distance(Square(current), Square(current - delta)) > 2:
        break
      result = result or bbSquares[Square(current)]
      if (occupied and bbSquares[Square(current)]) != 0:
        break

func refRay(a, b: Square): Bitboard =
  result = bbEmpty
  if a == b:
    return bbEmpty

  let fileA = a.file.ord
  let fileB = b.file.ord
  let rankA = a.rank.ord
  let rankB = b.rank.ord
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
  result = bbEmpty
  if a == b:
    return bbEmpty

  let fileA = a.file.ord
  let fileB = b.file.ord
  let rankA = a.rank.ord
  let rankB = b.rank.ord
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

func refSquares(bb: Bitboard): seq[Square] =
  ## Collects the set squares from lowest to highest by testing each one.
  result = @[]
  for square in Square:
    if (bb and bbSquares[square]) != 0:
      result.add(square)

func reversed(squares: seq[Square]): seq[Square] =
  result = @[]
  for i in countdown(squares.len - 1, 0):
    result.add(squares[i])

proc sampleBitboards(count: int): seq[Bitboard] =
  ## Gets a few special bitboards followed by random ones.
  result = @[bbEmpty, bbAll, bbCorners, bbCenter]
  for _ in 0 ..< count:
    result.add((uint64(rand(0xFFFF_FFFF)) shl 32) or uint64(rand(0xFFFF_FFFF)))

suite "Square":
  test "file and rank":
    check Square.A1.file == FileIndex.FileA
    check Square.A1.rank == RankIndex.Rank1
    check Square.E4.file == FileIndex.FileE
    check Square.E4.rank == RankIndex.Rank4
    check Square.H8.file == FileIndex.FileH
    check Square.H8.rank == RankIndex.Rank8
    check square(FileIndex.FileE, RankIndex.Rank4) == Square.E4

    for square in Square:
      check square(square.file, square.rank) == square
      check (bbFiles[square.file] and bbRanks[square.rank]) ==
        bbSquares[square]

  test "square names":
    check Square.A1.name == "a1"
    check Square.E4.name == "e4"
    check Square.H8.name == "h8"
    check Square.fromName("a1") == some(Square.A1)
    check Square.fromName("e4") == some(Square.E4)
    check Square.fromName("").isNone
    check Square.fromName("e").isNone
    check Square.fromName("e44").isNone
    check Square.fromName("E4").isNone

    var valid = 0
    for first in 0..255:
      for second in 0..255:
        let name = $chr(first) & $chr(second)
        let square = Square.fromName(name)
        if square.isSome:
          inc valid
          check square.get.name == name
    check valid == 64

  test "file names":
    check FileIndex.FileA.name == 'a'
    check FileIndex.FileH.name == 'h'
    for code in 0..255:
      let file = FileIndex.fromName(chr(code))
      check file.isSome == (chr(code) in "abcdefgh")
      if file.isSome:
        check file.get.name == chr(code)

  test "rank names":
    check RankIndex.Rank1.name == '1'
    check RankIndex.Rank8.name == '8'
    for code in 0..255:
      let rank = RankIndex.fromName(chr(code))
      check rank.isSome == (chr(code) in "12345678")
      if rank.isSome:
        check rank.get.name == chr(code)

  test "distances":
    check distance(Square.A1, Square.A1) == 0
    check distance(Square.A1, Square.H8) == 7
    check distance(Square.E1, Square.E8) == 7
    check distance(Square.A4, Square.H4) == 7
    check distance(Square.D4, Square.E5) == 1

    check manhattanDistance(Square.A1, Square.A1) == 0
    check manhattanDistance(Square.A1, Square.H8) == 14
    check manhattanDistance(Square.E1, Square.E8) == 7
    check manhattanDistance(Square.A4, Square.H4) == 7
    check manhattanDistance(Square.D4, Square.E5) == 2

    check knightDistance(Square.A1, Square.A1) == 0
    check knightDistance(Square.A1, Square.H8) == 6
    check knightDistance(Square.G1, Square.F3) == 1
    check knightDistance(Square.E1, Square.E8) == 5
    check knightDistance(Square.A4, Square.H4) == 5
    check knightDistance(Square.A1, Square.B1) == 3
    check knightDistance(Square.A1, Square.C3) == 4
    check knightDistance(Square.A1, Square.B2) == 4
    check knightDistance(Square.C1, Square.B2) == 2

  test "flip":
    check flipVertical(Square.B1) == Square.B8
    check flipHorizontal(Square.B1) == Square.G1
    check flipDiagonal(Square.B1) == Square.A2
    check flipAntiDiagonal(Square.B1) == Square.H7

    for square in Square:
      check flipVertical(flipVertical(square)) == square
      check flipHorizontal(flipHorizontal(square)) == square
      check flipDiagonal(flipDiagonal(square)) == square
      check flipAntiDiagonal(flipAntiDiagonal(square)) == square
      check bbSquares[flipVertical(square)] ==
        flipVertical(bbSquares[square])
      check bbSquares[flipHorizontal(square)] ==
        flipHorizontal(bbSquares[square])
      check bbSquares[flipDiagonal(square)] ==
        flipDiagonal(bbSquares[square])
      check bbSquares[flipAntiDiagonal(square)] ==
        flipAntiDiagonal(bbSquares[square])

  test "rotate":
    check rotate90(Square.A1) == Square.A8
    check rotate90(Square.A3) == Square.C8
    check rotate180(Square.A1) == Square.H8
    check rotate180(Square.A3) == Square.H6
    check rotate270(Square.A1) == Square.H1
    check rotate270(Square.A3) == Square.F1

    for square in Square:
      check rotate90(rotate90(square)) == rotate180(square)
      check rotate90(rotate270(square)) == square
      check rotate180(rotate180(square)) == square
      check bbSquares[rotate90(square)] == rotate90(bbSquares[square])
      check bbSquares[rotate180(square)] == rotate180(bbSquares[square])
      check bbSquares[rotate270(square)] == rotate270(bbSquares[square])

  test "mirrored squares":
    check squaresMirrored[Square.A1] == Square.A8
    check squaresMirrored[Square.H8] == Square.H1
    for square in Square:
      check squaresMirrored[square] == flipVertical(square)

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
    randomize(7)
    var bitboards = sampleBitboards(200)
    for square in Square:
      bitboards.add(bbSquares[square])

    for bb in bitboards:
      let expected = refSquares(bb)
      check popcount(bb) == expected.len

      var forward: seq[Square] = @[]
      for square in scanForward(bb):
        forward.add(square)
      check forward == expected

      var backward: seq[Square] = @[]
      for square in scanReversed(bb):
        backward.add(square)
      check backward == reversed(expected)

      if expected.len > 0:
        check lsb(bb) == some(expected[0])
        check msb(bb) == some(expected[expected.len - 1])

  test "attacks":
    randomize(42)
    for occupied in sampleBitboards(100):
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
