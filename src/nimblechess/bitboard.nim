## Squares, files, ranks and bitboards.
##
## A bitboard is a 64-bit integer where every bit stands for a square. Bit 0
## is `a1`, bit 7 is `h1`, bit 8 is `a2` and bit 63 is `h8`.

import std/[bitops, options]
import ./piece
export options

type
  Square* {.pure.} = enum
    ## A square on the board, indexed from `a1` (0) to `h8` (63).
    A1, B1, C1, D1, E1, F1, G1, H1
    A2, B2, C2, D2, E2, F2, G2, H2
    A3, B3, C3, D3, E3, F3, G3, H3
    A4, B4, C4, D4, E4, F4, G4, H4
    A5, B5, C5, D5, E5, F5, G5, H5
    A6, B6, C6, D6, E6, F6, G6, H6
    A7, B7, C7, D7, E7, F7, G7, H7
    A8, B8, C8, D8, E8, F8, G8, H8

  FileIndex* = range[0..7]
    ## A file, where 0 is the a-file.

  RankIndex* = range[0..7]
    ## A rank, where 0 is the first rank.

  Bitboard* = uint64
    ## A set of squares, stored as a 64-bit integer.

const
  bbEmpty*: Bitboard = 0
  bbAll*: Bitboard = 0xFFFF_FFFF_FFFF_FFFF'u64

  bbA1* = 0x0000_0000_0000_0001'u64
  bbB1* = 0x0000_0000_0000_0002'u64
  bbC1* = 0x0000_0000_0000_0004'u64
  bbD1* = 0x0000_0000_0000_0008'u64
  bbE1* = 0x0000_0000_0000_0010'u64
  bbF1* = 0x0000_0000_0000_0020'u64
  bbG1* = 0x0000_0000_0000_0040'u64
  bbH1* = 0x0000_0000_0000_0080'u64
  bbA2* = 0x0000_0000_0000_0100'u64
  bbB2* = 0x0000_0000_0000_0200'u64
  bbC2* = 0x0000_0000_0000_0400'u64
  bbD2* = 0x0000_0000_0000_0800'u64
  bbE2* = 0x0000_0000_0000_1000'u64
  bbF2* = 0x0000_0000_0000_2000'u64
  bbG2* = 0x0000_0000_0000_4000'u64
  bbH2* = 0x0000_0000_0000_8000'u64
  bbA3* = 0x0000_0000_0001_0000'u64
  bbB3* = 0x0000_0000_0002_0000'u64
  bbC3* = 0x0000_0000_0004_0000'u64
  bbD3* = 0x0000_0000_0008_0000'u64
  bbE3* = 0x0000_0000_0010_0000'u64
  bbF3* = 0x0000_0000_0020_0000'u64
  bbG3* = 0x0000_0000_0040_0000'u64
  bbH3* = 0x0000_0000_0080_0000'u64
  bbA4* = 0x0000_0000_0100_0000'u64
  bbB4* = 0x0000_0000_0200_0000'u64
  bbC4* = 0x0000_0000_0400_0000'u64
  bbD4* = 0x0000_0000_0800_0000'u64
  bbE4* = 0x0000_0000_1000_0000'u64
  bbF4* = 0x0000_0000_2000_0000'u64
  bbG4* = 0x0000_0000_4000_0000'u64
  bbH4* = 0x0000_0000_8000_0000'u64
  bbA5* = 0x0000_0001_0000_0000'u64
  bbB5* = 0x0000_0002_0000_0000'u64
  bbC5* = 0x0000_0004_0000_0000'u64
  bbD5* = 0x0000_0008_0000_0000'u64
  bbE5* = 0x0000_0010_0000_0000'u64
  bbF5* = 0x0000_0020_0000_0000'u64
  bbG5* = 0x0000_0040_0000_0000'u64
  bbH5* = 0x0000_0080_0000_0000'u64
  bbA6* = 0x0000_0100_0000_0000'u64
  bbB6* = 0x0000_0200_0000_0000'u64
  bbC6* = 0x0000_0400_0000_0000'u64
  bbD6* = 0x0000_0800_0000_0000'u64
  bbE6* = 0x0000_1000_0000_0000'u64
  bbF6* = 0x0000_2000_0000_0000'u64
  bbG6* = 0x0000_4000_0000_0000'u64
  bbH6* = 0x0000_8000_0000_0000'u64
  bbA7* = 0x0001_0000_0000_0000'u64
  bbB7* = 0x0002_0000_0000_0000'u64
  bbC7* = 0x0004_0000_0000_0000'u64
  bbD7* = 0x0008_0000_0000_0000'u64
  bbE7* = 0x0010_0000_0000_0000'u64
  bbF7* = 0x0020_0000_0000_0000'u64
  bbG7* = 0x0040_0000_0000_0000'u64
  bbH7* = 0x0080_0000_0000_0000'u64
  bbA8* = 0x0100_0000_0000_0000'u64
  bbB8* = 0x0200_0000_0000_0000'u64
  bbC8* = 0x0400_0000_0000_0000'u64
  bbD8* = 0x0800_0000_0000_0000'u64
  bbE8* = 0x1000_0000_0000_0000'u64
  bbF8* = 0x2000_0000_0000_0000'u64
  bbG8* = 0x4000_0000_0000_0000'u64
  bbH8* = 0x8000_0000_0000_0000'u64

  bbSquares*: array[Square, Bitboard] = [
    bbA1, bbB1, bbC1, bbD1, bbE1, bbF1, bbG1, bbH1,
    bbA2, bbB2, bbC2, bbD2, bbE2, bbF2, bbG2, bbH2,
    bbA3, bbB3, bbC3, bbD3, bbE3, bbF3, bbG3, bbH3,
    bbA4, bbB4, bbC4, bbD4, bbE4, bbF4, bbG4, bbH4,
    bbA5, bbB5, bbC5, bbD5, bbE5, bbF5, bbG5, bbH5,
    bbA6, bbB6, bbC6, bbD6, bbE6, bbF6, bbG6, bbH6,
    bbA7, bbB7, bbC7, bbD7, bbE7, bbF7, bbG7, bbH7,
    bbA8, bbB8, bbC8, bbD8, bbE8, bbF8, bbG8, bbH8,
  ]

  bbLightSquares* = 0x55AA_55AA_55AA_55AA'u64
  bbDarkSquares* = 0xAA55_AA55_AA55_AA55'u64

  bbFileA* = 0x0101_0101_0101_0101'u64
  bbFileB* = 0x0202_0202_0202_0202'u64
  bbFileC* = 0x0404_0404_0404_0404'u64
  bbFileD* = 0x0808_0808_0808_0808'u64
  bbFileE* = 0x1010_1010_1010_1010'u64
  bbFileF* = 0x2020_2020_2020_2020'u64
  bbFileG* = 0x4040_4040_4040_4040'u64
  bbFileH* = 0x8080_8080_8080_8080'u64

  bbFiles*: array[FileIndex, Bitboard] =
    [bbFileA, bbFileB, bbFileC, bbFileD, bbFileE, bbFileF, bbFileG, bbFileH]

  bbRank1* = 0x0000_0000_0000_00FF'u64
  bbRank2* = 0x0000_0000_0000_FF00'u64
  bbRank3* = 0x0000_0000_00FF_0000'u64
  bbRank4* = 0x0000_0000_FF00_0000'u64
  bbRank5* = 0x0000_00FF_0000_0000'u64
  bbRank6* = 0x0000_FF00_0000_0000'u64
  bbRank7* = 0x00FF_0000_0000_0000'u64
  bbRank8* = 0xFF00_0000_0000_0000'u64

  bbRanks*: array[RankIndex, Bitboard] =
    [bbRank1, bbRank2, bbRank3, bbRank4, bbRank5, bbRank6, bbRank7, bbRank8]

  bbBackranks* = bbRank1 or bbRank8
  bbCorners* = bbA1 or bbH1 or bbA8 or bbH8
  bbCenter* = bbD4 or bbE4 or bbD5 or bbE5

func squareFile*(square: Square): FileIndex =
  ## Gets the file of a square.
  FileIndex(square.ord and 7)

func squareRank*(square: Square): RankIndex =
  ## Gets the rank of a square.
  RankIndex(square.ord shr 3)

func square*(file: FileIndex, rank: RankIndex): Square =
  ## Gets the square at a file and rank.
  Square(int(rank) * 8 + int(file))

func fileName*(file: FileIndex): string =
  ## Gets the name of a file, such as `a`.
  $chr(ord('a') + int(file))

func rankName*(rank: RankIndex): string =
  ## Gets the name of a rank, such as `1`.
  $chr(ord('1') + int(rank))

func squareName*(square: Square): string =
  ## Gets the name of a square, such as `a3`.
  fileName(squareFile(square)) & rankName(squareRank(square))

func parseFile*(name: string): Option[FileIndex] =
  ## Parses a file name, such as `a`.
  if name.len == 1:
    let file = ord(name[0]) - ord('a')
    if file in 0..7:
      return some(FileIndex(file))
  none(FileIndex)

func parseRank*(name: string): Option[RankIndex] =
  ## Parses a rank name, such as `1`.
  if name.len == 1:
    let rank = ord(name[0]) - ord('1')
    if rank in 0..7:
      return some(RankIndex(rank))
  none(RankIndex)

func parseSquare*(name: string): Option[Square] =
  ## Parses a square name, such as `a3`.
  if name.len == 2:
    let file = ord(name[0]) - ord('a')
    let rank = ord(name[1]) - ord('1')
    if file in 0..7 and rank in 0..7:
      return some(square(FileIndex(file), RankIndex(rank)))
  none(Square)

func squareDistance*(a, b: Square): int =
  ## Gets the number of king steps between two squares.
  max(abs(int(squareFile(a)) - int(squareFile(b))),
      abs(int(squareRank(a)) - int(squareRank(b))))

func squareManhattanDistance*(a, b: Square): int =
  ## Gets the number of orthogonal king steps between two squares.
  abs(int(squareFile(a)) - int(squareFile(b))) +
    abs(int(squareRank(a)) - int(squareRank(b)))

func squareKnightDistance*(a, b: Square): int =
  ## Gets the number of knight moves between two squares.
  let dx = abs(int(squareFile(a)) - int(squareFile(b)))
  let dy = abs(int(squareRank(a)) - int(squareRank(b)))

  if dx + dy == 1:
    return 3
  if dx == 2 and dy == 2:
    return 4
  if dx == 1 and dy == 1:
    if (bbSquares[a] and bbCorners) != 0 or (bbSquares[b] and bbCorners) != 0:
      return 4

  let m = max(max((dx + 1) div 2, (dy + 1) div 2), (dx + dy + 2) div 3)
  m + (m + dx + dy) mod 2

func squareFlipVertical*(square: Square): Square =
  ## Flips a square vertically, such as `a1` to `a8`.
  Square(square.ord xor 0x38)

func squareFlipHorizontal*(square: Square): Square =
  ## Flips a square horizontally, such as `a1` to `h1`.
  Square(square.ord xor 0x07)

func squareFlipDiagonal*(square: Square): Square =
  ## Flips a square along the `a1`-`h8` diagonal, such as `a8` to `h1`.
  Square(((square.ord shr 3) or (square.ord shl 3)) and 0x3F)

func squareFlipAntiDiagonal*(square: Square): Square =
  ## Flips a square along the `a8`-`h1` anti-diagonal, such as `a1` to `h8`.
  Square(squareFlipDiagonal(square).ord xor 0x3F)

func squareRotate90*(square: Square): Square =
  ## Rotates a square 90 degrees clockwise.
  Square(squareFlipDiagonal(square).ord xor 0x38)

func squareRotate180*(square: Square): Square =
  ## Rotates a square 180 degrees.
  Square(square.ord xor 0x3F)

func squareRotate270*(square: Square): Square =
  ## Rotates a square 270 degrees clockwise.
  Square(squareFlipDiagonal(square).ord xor 0x07)

func squareMirror*(square: Square): Square =
  ## Mirrors a square vertically, such as `a1` to `a8`.
  squareFlipVertical(square)

## Squares in mirror order, starting from `a8` up to `h1`.
const squaresMirrored* = block:
  var mirrored: array[Square, Square]
  for square in Square:
    mirrored[square] = squareMirror(square)
  mirrored

func lsb*(bb: Bitboard): Option[Square] =
  ## Gets the least significant set square.
  if bb == 0:
    none(Square)
  else:
    some(Square(fastLog2(bb and (0'u64 - bb))))

func msb*(bb: Bitboard): Option[Square] =
  ## Gets the most significant set square.
  if bb == 0:
    none(Square)
  else:
    some(Square(fastLog2(bb)))

func popcount*(bb: Bitboard): int =
  ## Counts the set squares.
  countSetBits(bb)

iterator scanForward*(bb: Bitboard): Square =
  ## Yields the set squares from lowest to highest.
  var remaining = bb
  while remaining != 0:
    yield Square(fastLog2(remaining and (0'u64 - remaining)))
    remaining = remaining and (remaining - 1)

iterator scanReversed*(bb: Bitboard): Square =
  ## Yields the set squares from highest to lowest.
  var remaining = bb
  while remaining != 0:
    let square = Square(fastLog2(remaining))
    yield square
    remaining = remaining xor bbSquares[square]

func flipVertical*(bb: Bitboard): Bitboard =
  ## Flips a bitboard vertically, such as `a1` to `a8`.
  result = bb
  result = ((result and 0x00FF_00FF_00FF_00FF'u64) shl 8) or
           ((result shr 8) and 0x00FF_00FF_00FF_00FF'u64)
  result = ((result and 0x0000_FFFF_0000_FFFF'u64) shl 16) or
           ((result shr 16) and 0x0000_FFFF_0000_FFFF'u64)
  result = (result shl 32) or (result shr 32)

func flipHorizontal*(bb: Bitboard): Bitboard =
  ## Flips a bitboard horizontally, such as `a1` to `h1`.
  result = ((bb shr 1) and 0x5555_5555_5555_5555'u64) or
           ((bb and 0x5555_5555_5555_5555'u64) shl 1)
  result = ((result shr 2) and 0x3333_3333_3333_3333'u64) or
           ((result and 0x3333_3333_3333_3333'u64) shl 2)
  result = ((result shr 4) and 0x0F0F_0F0F_0F0F_0F0F'u64) or
           ((result and 0x0F0F_0F0F_0F0F_0F0F'u64) shl 4)

func flipDiagonal*(bb: Bitboard): Bitboard =
  ## Flips a bitboard along the `a1`-`h8` diagonal, such as `a8` to `h1`.
  var t = (bb xor (bb shl 28)) and 0x0F0F_0F0F_0000_0000'u64
  result = bb xor t xor (t shr 28)
  t = (result xor (result shl 14)) and 0x3333_0000_3333_0000'u64
  result = result xor t xor (t shr 14)
  t = (result xor (result shl 7)) and 0x5500_5500_5500_5500'u64
  result = result xor t xor (t shr 7)

func flipAntiDiagonal*(bb: Bitboard): Bitboard =
  ## Flips a bitboard along the `a8`-`h1` anti-diagonal, such as `a1` to `h8`.
  var t = bb xor (bb shl 36)
  result = bb xor ((t xor (bb shr 36)) and 0xF0F0_F0F0_0F0F_0F0F'u64)
  t = (result xor (result shl 18)) and 0xCCCC_0000_CCCC_0000'u64
  result = result xor t xor (t shr 18)
  t = (result xor (result shl 9)) and 0xAA00_AA00_AA00_AA00'u64
  result = result xor t xor (t shr 9)

func rotate90*(bb: Bitboard): Bitboard =
  ## Rotates a bitboard 90 degrees clockwise.
  flipVertical(flipDiagonal(bb))

func rotate180*(bb: Bitboard): Bitboard =
  ## Rotates a bitboard 180 degrees.
  flipVertical(flipHorizontal(bb))

func rotate270*(bb: Bitboard): Bitboard =
  ## Rotates a bitboard 270 degrees clockwise.
  flipDiagonal(flipVertical(bb))

func shiftDown*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one rank down, discarding squares that fall off the board.
  bb shr 8

func shift2Down*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard two ranks down, discarding squares that fall off the board.
  bb shr 16

func shiftUp*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one rank up, discarding squares that fall off the board.
  bb shl 8

func shift2Up*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard two ranks up, discarding squares that fall off the board.
  bb shl 16

func shiftRight*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one file right, discarding squares that fall off the board.
  (bb shl 1) and not bbFileA

func shift2Right*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard two files right, discarding squares that fall off the board.
  (bb shl 2) and not (bbFileA or bbFileB)

func shiftLeft*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one file left, discarding squares that fall off the board.
  (bb shr 1) and not bbFileH

func shift2Left*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard two files left, discarding squares that fall off the board.
  (bb shr 2) and not (bbFileG or bbFileH)

func shiftUpLeft*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one square up and left, discarding squares that fall off the board.
  (bb shl 7) and not bbFileH

func shiftUpRight*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one square up and right, discarding squares that fall off the board.
  (bb shl 9) and not bbFileA

func shiftDownLeft*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one square down and left, discarding squares that fall off the board.
  (bb shr 9) and not bbFileH

func shiftDownRight*(bb: Bitboard): Bitboard =
  ## Shifts a bitboard one square down and right, discarding squares that fall off the board.
  (bb shr 7) and not bbFileA

func slidingAttacks(square: Square, occupied: Bitboard,
                    deltas: openArray[int]): Bitboard =
  ## Walks each ray until it leaves the board or hits an occupied square.
  ## This is the reference implementation used to build the lookup tables.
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

func stepAttacks(square: Square, deltas: openArray[int]): Bitboard =
  slidingAttacks(square, bbAll, deltas)

const
  bbKnightAttacks* = block:
    var attacks: array[Square, Bitboard]
    for square in Square:
      attacks[square] = stepAttacks(square, [17, 15, 10, 6, -17, -15, -10, -6])
    attacks

  bbKingAttacks* = block:
    var attacks: array[Square, Bitboard]
    for square in Square:
      attacks[square] = stepAttacks(square, [9, 8, 7, 1, -9, -8, -7, -1])
    attacks

  bbPawnAttacks* = block:
    var attacks: array[Color, array[Square, Bitboard]]
    for square in Square:
      attacks[Color.Black][square] = stepAttacks(square, [-7, -9])
      attacks[Color.White][square] = stepAttacks(square, [7, 9])
    attacks

func buildRays(delta: int): array[Square, Bitboard] =
  for square in Square:
    result[square] = slidingAttacks(square, bbEmpty, [delta])

const
  raysNorth = buildRays(8)
  raysSouth = buildRays(-8)
  raysEast = buildRays(1)
  raysWest = buildRays(-1)
  raysNorthEast = buildRays(9)
  raysNorthWest = buildRays(7)
  raysSouthEast = buildRays(-7)
  raysSouthWest = buildRays(-9)

  bbDiagonals = block:
    var diagonals: array[Square, Bitboard]
    for square in Square:
      diagonals[square] =
        slidingAttacks(square, bbEmpty, [9, -9]) or bbSquares[square]
    diagonals

  bbAntiDiagonals = block:
    var diagonals: array[Square, Bitboard]
    for square in Square:
      diagonals[square] =
        slidingAttacks(square, bbEmpty, [7, -7]) or bbSquares[square]
    diagonals

func positiveRayAttacks(occupied, rayMask, squareBit: Bitboard): Bitboard =
  let blockers = (occupied and rayMask) or squareBit
  ((blockers - (squareBit shl 1)) xor blockers) and rayMask

func negativeRayAttacks(occupied, rayMask: Bitboard): Bitboard =
  let blockers = occupied and rayMask
  let highest = 1'u64 shl fastLog2(blockers or 1)
  rayMask and not (highest - 1)

func diagonalAttacks*(square: Square, occupied: Bitboard): Bitboard =
  ## Gets the squares attacked along the diagonals of a square.
  let squareBit = bbSquares[square]
  positiveRayAttacks(occupied, raysNorthEast[square], squareBit) or
    positiveRayAttacks(occupied, raysNorthWest[square], squareBit) or
    negativeRayAttacks(occupied, raysSouthEast[square]) or
    negativeRayAttacks(occupied, raysSouthWest[square])

func fileAttacks*(square: Square, occupied: Bitboard): Bitboard =
  ## Gets the squares attacked along the file of a square.
  positiveRayAttacks(occupied, raysNorth[square], bbSquares[square]) or
    negativeRayAttacks(occupied, raysSouth[square])

func rankAttacks*(square: Square, occupied: Bitboard): Bitboard =
  ## Gets the squares attacked along the rank of a square.
  positiveRayAttacks(occupied, raysEast[square], bbSquares[square]) or
    negativeRayAttacks(occupied, raysWest[square])

func ray*(a, b: Square): Bitboard =
  ## Gets the full rank, file or diagonal through both squares, if aligned.
  if a == b:
    return bbEmpty

  let fileDelta = int(squareFile(a)) - int(squareFile(b))
  let rankDelta = int(squareRank(a)) - int(squareRank(b))

  if rankDelta == 0:
    bbRanks[squareRank(a)]
  elif fileDelta == 0:
    bbFiles[squareFile(a)]
  elif abs(fileDelta) == abs(rankDelta):
    if fileDelta == rankDelta: bbDiagonals[a] else: bbAntiDiagonals[a]
  else:
    bbEmpty

func between*(a, b: Square): Bitboard =
  ## Gets the squares strictly between two aligned squares.
  let line = ray(a, b)
  let span = (bbAll shl a.ord) xor (bbAll shl b.ord)
  let bb = line and span
  bb and (bb - 1)
