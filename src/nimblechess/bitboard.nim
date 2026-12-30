## Squares, files, ranks and bitboards.
##
## A bitboard is a set of squares, stored as a 64-bit integer where every bit
## stands for a square. Bit 0 is `a1`, bit 7 is `h1`, bit 8 is `a2` and bit 63
## is `h8`.

import std/[hashes, options, strutils]
import ./piece
import ./private/bits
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

  FileIndex* {.pure.} = enum
    ## A file on the board, from the a-file (0) to the h-file (7).
    FileA, FileB, FileC, FileD, FileE, FileF, FileG, FileH

  RankIndex* {.pure.} = enum
    ## A rank on the board, from the first rank (0) to the eighth rank (7).
    Rank1, Rank2, Rank3, Rank4, Rank5, Rank6, Rank7, Rank8

  Bitboard* = object
    ## A set of squares.
    ##
    ## Combine bitboards with `and`, `or`, `xor` and `not`.
    bits*: uint64
      ## The squares as an integer, with the bit `1 shl square.ord` set for
      ## every square in the set.

# These operators are templates so that they are as fast as on integers, and so
# that the compiler can use a check such as `bb != bbEmpty` to prove that `lsb`,
# `msb` and `pop` are safe to call.

template `==`*(a, b: Bitboard): bool =
  a.bits == b.bits

template `and`*(a, b: Bitboard): Bitboard =
  ## Gets the squares in both bitboards.
  Bitboard(bits: a.bits and b.bits)

template `or`*(a, b: Bitboard): Bitboard =
  ## Gets the squares in at least one of two bitboards.
  Bitboard(bits: a.bits or b.bits)

template `xor`*(a, b: Bitboard): Bitboard =
  ## Gets the squares in exactly one of two bitboards.
  Bitboard(bits: a.bits xor b.bits)

template `not`*(bb: Bitboard): Bitboard =
  ## Gets the squares that are not in a bitboard.
  Bitboard(bits: not bb.bits)

func `shl`*(bb: Bitboard, amount: int): Bitboard {.
    requires: amount >= 0 and amount < 64.} =
  ## Shifts a bitboard towards `h8`.
  Bitboard(bits: bb.bits shl amount)

func `shr`*(bb: Bitboard, amount: int): Bitboard {.
    requires: amount >= 0 and amount < 64.} =
  ## Shifts a bitboard towards `a1`.
  Bitboard(bits: bb.bits shr amount)

const
  bbEmpty* = Bitboard(bits: 0'u64)
  bbAll* = Bitboard(bits: 0xFFFF_FFFF_FFFF_FFFF'u64)

  bbA1* = Bitboard(bits: 0x0000_0000_0000_0001'u64)
  bbB1* = Bitboard(bits: 0x0000_0000_0000_0002'u64)
  bbC1* = Bitboard(bits: 0x0000_0000_0000_0004'u64)
  bbD1* = Bitboard(bits: 0x0000_0000_0000_0008'u64)
  bbE1* = Bitboard(bits: 0x0000_0000_0000_0010'u64)
  bbF1* = Bitboard(bits: 0x0000_0000_0000_0020'u64)
  bbG1* = Bitboard(bits: 0x0000_0000_0000_0040'u64)
  bbH1* = Bitboard(bits: 0x0000_0000_0000_0080'u64)
  bbA2* = Bitboard(bits: 0x0000_0000_0000_0100'u64)
  bbB2* = Bitboard(bits: 0x0000_0000_0000_0200'u64)
  bbC2* = Bitboard(bits: 0x0000_0000_0000_0400'u64)
  bbD2* = Bitboard(bits: 0x0000_0000_0000_0800'u64)
  bbE2* = Bitboard(bits: 0x0000_0000_0000_1000'u64)
  bbF2* = Bitboard(bits: 0x0000_0000_0000_2000'u64)
  bbG2* = Bitboard(bits: 0x0000_0000_0000_4000'u64)
  bbH2* = Bitboard(bits: 0x0000_0000_0000_8000'u64)
  bbA3* = Bitboard(bits: 0x0000_0000_0001_0000'u64)
  bbB3* = Bitboard(bits: 0x0000_0000_0002_0000'u64)
  bbC3* = Bitboard(bits: 0x0000_0000_0004_0000'u64)
  bbD3* = Bitboard(bits: 0x0000_0000_0008_0000'u64)
  bbE3* = Bitboard(bits: 0x0000_0000_0010_0000'u64)
  bbF3* = Bitboard(bits: 0x0000_0000_0020_0000'u64)
  bbG3* = Bitboard(bits: 0x0000_0000_0040_0000'u64)
  bbH3* = Bitboard(bits: 0x0000_0000_0080_0000'u64)
  bbA4* = Bitboard(bits: 0x0000_0000_0100_0000'u64)
  bbB4* = Bitboard(bits: 0x0000_0000_0200_0000'u64)
  bbC4* = Bitboard(bits: 0x0000_0000_0400_0000'u64)
  bbD4* = Bitboard(bits: 0x0000_0000_0800_0000'u64)
  bbE4* = Bitboard(bits: 0x0000_0000_1000_0000'u64)
  bbF4* = Bitboard(bits: 0x0000_0000_2000_0000'u64)
  bbG4* = Bitboard(bits: 0x0000_0000_4000_0000'u64)
  bbH4* = Bitboard(bits: 0x0000_0000_8000_0000'u64)
  bbA5* = Bitboard(bits: 0x0000_0001_0000_0000'u64)
  bbB5* = Bitboard(bits: 0x0000_0002_0000_0000'u64)
  bbC5* = Bitboard(bits: 0x0000_0004_0000_0000'u64)
  bbD5* = Bitboard(bits: 0x0000_0008_0000_0000'u64)
  bbE5* = Bitboard(bits: 0x0000_0010_0000_0000'u64)
  bbF5* = Bitboard(bits: 0x0000_0020_0000_0000'u64)
  bbG5* = Bitboard(bits: 0x0000_0040_0000_0000'u64)
  bbH5* = Bitboard(bits: 0x0000_0080_0000_0000'u64)
  bbA6* = Bitboard(bits: 0x0000_0100_0000_0000'u64)
  bbB6* = Bitboard(bits: 0x0000_0200_0000_0000'u64)
  bbC6* = Bitboard(bits: 0x0000_0400_0000_0000'u64)
  bbD6* = Bitboard(bits: 0x0000_0800_0000_0000'u64)
  bbE6* = Bitboard(bits: 0x0000_1000_0000_0000'u64)
  bbF6* = Bitboard(bits: 0x0000_2000_0000_0000'u64)
  bbG6* = Bitboard(bits: 0x0000_4000_0000_0000'u64)
  bbH6* = Bitboard(bits: 0x0000_8000_0000_0000'u64)
  bbA7* = Bitboard(bits: 0x0001_0000_0000_0000'u64)
  bbB7* = Bitboard(bits: 0x0002_0000_0000_0000'u64)
  bbC7* = Bitboard(bits: 0x0004_0000_0000_0000'u64)
  bbD7* = Bitboard(bits: 0x0008_0000_0000_0000'u64)
  bbE7* = Bitboard(bits: 0x0010_0000_0000_0000'u64)
  bbF7* = Bitboard(bits: 0x0020_0000_0000_0000'u64)
  bbG7* = Bitboard(bits: 0x0040_0000_0000_0000'u64)
  bbH7* = Bitboard(bits: 0x0080_0000_0000_0000'u64)
  bbA8* = Bitboard(bits: 0x0100_0000_0000_0000'u64)
  bbB8* = Bitboard(bits: 0x0200_0000_0000_0000'u64)
  bbC8* = Bitboard(bits: 0x0400_0000_0000_0000'u64)
  bbD8* = Bitboard(bits: 0x0800_0000_0000_0000'u64)
  bbE8* = Bitboard(bits: 0x1000_0000_0000_0000'u64)
  bbF8* = Bitboard(bits: 0x2000_0000_0000_0000'u64)
  bbG8* = Bitboard(bits: 0x4000_0000_0000_0000'u64)
  bbH8* = Bitboard(bits: 0x8000_0000_0000_0000'u64)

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

  bbLightSquares* = Bitboard(bits: 0x55AA_55AA_55AA_55AA'u64)
  bbDarkSquares* = Bitboard(bits: 0xAA55_AA55_AA55_AA55'u64)

  bbFileA* = Bitboard(bits: 0x0101_0101_0101_0101'u64)
  bbFileB* = Bitboard(bits: 0x0202_0202_0202_0202'u64)
  bbFileC* = Bitboard(bits: 0x0404_0404_0404_0404'u64)
  bbFileD* = Bitboard(bits: 0x0808_0808_0808_0808'u64)
  bbFileE* = Bitboard(bits: 0x1010_1010_1010_1010'u64)
  bbFileF* = Bitboard(bits: 0x2020_2020_2020_2020'u64)
  bbFileG* = Bitboard(bits: 0x4040_4040_4040_4040'u64)
  bbFileH* = Bitboard(bits: 0x8080_8080_8080_8080'u64)

  bbFiles*: array[FileIndex, Bitboard] =
    [bbFileA, bbFileB, bbFileC, bbFileD, bbFileE, bbFileF, bbFileG, bbFileH]

  bbRank1* = Bitboard(bits: 0x0000_0000_0000_00FF'u64)
  bbRank2* = Bitboard(bits: 0x0000_0000_0000_FF00'u64)
  bbRank3* = Bitboard(bits: 0x0000_0000_00FF_0000'u64)
  bbRank4* = Bitboard(bits: 0x0000_0000_FF00_0000'u64)
  bbRank5* = Bitboard(bits: 0x0000_00FF_0000_0000'u64)
  bbRank6* = Bitboard(bits: 0x0000_FF00_0000_0000'u64)
  bbRank7* = Bitboard(bits: 0x00FF_0000_0000_0000'u64)
  bbRank8* = Bitboard(bits: 0xFF00_0000_0000_0000'u64)

  bbRanks*: array[RankIndex, Bitboard] =
    [bbRank1, bbRank2, bbRank3, bbRank4, bbRank5, bbRank6, bbRank7, bbRank8]

  bbBackranks* = bbRank1 or bbRank8
  bbCorners* = bbA1 or bbH1 or bbA8 or bbH8
  bbCenter* = bbD4 or bbE4 or bbD5 or bbE5

  fileNames: array[FileIndex, char] = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h']
  rankNames: array[RankIndex, char] = ['1', '2', '3', '4', '5', '6', '7', '8']

func contains*(bb: Bitboard, square: Square): bool =
  ## Tests if a square is in a bitboard.
  (bb.bits and bbSquares[square].bits) != 0

func isSubset*(a, b: Bitboard): bool =
  ## Tests if every square of `a` is in `b`.
  (a and not b) == bbEmpty

func incl*(bb: var Bitboard, square: Square) =
  ## Adds a square to a bitboard.
  bb = bb or bbSquares[square]

func excl*(bb: var Bitboard, square: Square) =
  ## Removes a square from a bitboard.
  bb = bb and not bbSquares[square]

func fromSquares*(_: typedesc[Bitboard], squares: openArray[Square]): Bitboard =
  ## Creates a bitboard from a list of squares.
  result = bbEmpty
  for square in squares:
    result.incl(square)

func fromIndex*(_: typedesc[Square], index: int): Square {.
    requires: index >= 0 and index < 64.} =
  ## Gets the square with an index, from `a1` (0) to `h8` (63).
  Square(index)

func fromIndex*(_: typedesc[FileIndex], index: int): FileIndex {.
    requires: index >= 0 and index < 8.} =
  ## Gets the file with an index, from the a-file (0) to the h-file (7).
  FileIndex(index)

func fromIndex*(_: typedesc[RankIndex], index: int): RankIndex {.
    requires: index >= 0 and index < 8.} =
  ## Gets the rank with an index, from the first (0) to the eighth (7).
  RankIndex(index)

func file*(square: Square): FileIndex =
  ## Gets the file of a square.
  FileIndex(square.ord and 7)

func rank*(square: Square): RankIndex =
  ## Gets the rank of a square.
  RankIndex(square.ord shr 3)

func square*(file: FileIndex, rank: RankIndex): Square =
  ## Gets the square at a file and rank.
  Square(rank.ord * 8 + file.ord)

func name*(file: FileIndex): char =
  ## Gets the name of a file, such as `a`.
  fileNames[file]

func name*(rank: RankIndex): char =
  ## Gets the name of a rank, such as `1`.
  rankNames[rank]

func name*(square: Square): string =
  ## Gets the name of a square, such as `a3`.
  $square.file.name & $square.rank.name

func fromName*(_: typedesc[FileIndex], name: char): Option[FileIndex] =
  ## Gets the file with a name such as `a`.
  ##
  ## Returns none if the name is not one of `abcdefgh`.
  if name in {'a'..'h'}:
    some(FileIndex(ord(name) - ord('a')))
  else:
    none[FileIndex]()

func fromName*(_: typedesc[RankIndex], name: char): Option[RankIndex] =
  ## Gets the rank with a name such as `1`.
  ##
  ## Returns none if the name is not one of `12345678`.
  if name in {'1'..'8'}:
    some(RankIndex(ord(name) - ord('1')))
  else:
    none[RankIndex]()

func fromName*(_: typedesc[Square], name: string): Option[Square] =
  ## Gets the square with a name such as `a3`.
  ##
  ## Returns none if the name is not a lowercase file followed by a rank.
  if name.len == 2:
    let file = FileIndex.fromName(name[0])
    let rank = RankIndex.fromName(name[1])
    if file.isSome and rank.isSome:
      return some(square(file.get, rank.get))

  none[Square]()

func fileDistance(a, b: Square): int =
  abs(a.file.ord - b.file.ord)

func rankDistance(a, b: Square): int =
  abs(a.rank.ord - b.rank.ord)

func distance*(a, b: Square): int =
  ## Gets the number of king steps between two squares.
  max(fileDistance(a, b), rankDistance(a, b))

func manhattanDistance*(a, b: Square): int =
  ## Gets the number of orthogonal king steps between two squares.
  fileDistance(a, b) + rankDistance(a, b)

func knightDistance*(a, b: Square): int =
  ## Gets the number of knight moves between two squares.
  let dx = fileDistance(a, b)
  let dy = rankDistance(a, b)

  if dx + dy == 1:
    return 3
  if dx == 2 and dy == 2:
    return 4
  if dx == 1 and dy == 1:
    if a in bbCorners or b in bbCorners:
      return 4

  let m = max(max((dx + 1) div 2, (dy + 1) div 2), (dx + dy + 2) div 3)
  m + (m + dx + dy) mod 2

func flipVertical*(square: Square): Square =
  ## Flips a square vertically, such as `a1` to `a8`.
  Square(square.ord xor 0x38)

func flipHorizontal*(square: Square): Square =
  ## Flips a square horizontally, such as `a1` to `h1`.
  Square(square.ord xor 0x07)

func flipDiagonal*(square: Square): Square =
  ## Flips a square along the `a1`-`h8` diagonal, such as `a8` to `h1`.
  Square(((square.ord shr 3) or (square.ord shl 3)) and 0x3F)

func flipAntiDiagonal*(square: Square): Square =
  ## Flips a square along the `a8`-`h1` anti-diagonal, such as `a1` to `h8`.
  Square(flipDiagonal(square).ord xor 0x3F)

func rotate90*(square: Square): Square =
  ## Rotates a square 90 degrees clockwise.
  Square(flipDiagonal(square).ord xor 0x38)

func rotate180*(square: Square): Square =
  ## Rotates a square 180 degrees.
  Square(square.ord xor 0x3F)

func rotate270*(square: Square): Square =
  ## Rotates a square 270 degrees clockwise.
  Square(flipDiagonal(square).ord xor 0x07)

func buildMirroredSquares(): array[Square, Square] =
  result = default(array[Square, Square])
  for square in Square:
    result[square] = flipVertical(square)

const squaresMirrored* = buildMirroredSquares()
  ## Squares in mirror order, starting from `a8` up to `h1`.

func lsb*(bb: Bitboard): Square {.requires: bb.bits != 0.} =
  ## Gets the least significant square of a bitboard that is not empty.
  Square.fromIndex(lowestBit(bb.bits))

func msb*(bb: Bitboard): Square {.requires: bb.bits != 0.} =
  ## Gets the most significant square of a bitboard that is not empty.
  Square.fromIndex(highestBit(bb.bits))

func pop*(bb: var Bitboard): Square {.requires: bb.bits != 0.} =
  ## Removes and returns the least significant square of a bitboard that is not
  ## empty.
  result = Square.fromIndex(lowestBit(bb.bits))
  bb = Bitboard(bits: bb.bits and (bb.bits - 1))

func len*(bb: Bitboard): int =
  ## Counts the set squares.
  countBits(bb.bits)

iterator items*(bb: Bitboard): Square =
  ## Yields the squares from lowest to highest.
  var remaining = bb
  while remaining != bbEmpty:
    yield remaining.pop()

iterator itemsReversed*(bb: Bitboard): Square =
  ## Yields the squares from highest to lowest.
  var remaining = bb
  while remaining != bbEmpty:
    let square = remaining.msb
    yield square
    remaining.excl(square)

iterator carryRippler*(bb: Bitboard): Bitboard =
  ## Yields every subset of a bitboard, starting with the empty one.
  let mask = bb.bits
  var subset = 0'u64
  while true:
    yield Bitboard(bits: subset)
    subset = (subset - mask) and mask
    if subset == 0:
      break

func hash*(bb: Bitboard): Hash =
  hash(bb.bits)

func `$`*(bb: Bitboard): string =
  ## Renders a bitboard as an eight by eight grid.
  var parts: seq[string] = @[]
  for square in squaresMirrored:
    parts.add(if square in bb: "1" else: ".")
    if square.file != FileH:
      parts.add(" ")
    elif square != Square.H1:
      parts.add("\n")
  parts.join()

func swapBits(bits, mask: uint64, distance: int): uint64 =
  ## Swaps the bits in a mask with those a distance above them.
  ((bits shr distance) and mask) or ((bits and mask) shl distance)

func flipVertical*(bb: Bitboard): Bitboard =
  ## Flips a bitboard vertically, such as `a1` to `a8`.
  var bits = bb.bits
  bits = swapBits(bits, 0x00FF_00FF_00FF_00FF'u64, 8)
  bits = swapBits(bits, 0x0000_FFFF_0000_FFFF'u64, 16)
  Bitboard(bits: (bits shl 32) or (bits shr 32))

func flipHorizontal*(bb: Bitboard): Bitboard =
  ## Flips a bitboard horizontally, such as `a1` to `h1`.
  var bits = bb.bits
  bits = swapBits(bits, 0x5555_5555_5555_5555'u64, 1)
  bits = swapBits(bits, 0x3333_3333_3333_3333'u64, 2)
  Bitboard(bits: swapBits(bits, 0x0F0F_0F0F_0F0F_0F0F'u64, 4))

func flipDiagonal*(bb: Bitboard): Bitboard =
  ## Flips a bitboard along the `a1`-`h8` diagonal, such as `a8` to `h1`.
  var bits = bb.bits
  var t = (bits xor (bits shl 28)) and 0x0F0F_0F0F_0000_0000'u64
  bits = bits xor t xor (t shr 28)
  t = (bits xor (bits shl 14)) and 0x3333_0000_3333_0000'u64
  bits = bits xor t xor (t shr 14)
  t = (bits xor (bits shl 7)) and 0x5500_5500_5500_5500'u64
  Bitboard(bits: bits xor t xor (t shr 7))

func flipAntiDiagonal*(bb: Bitboard): Bitboard =
  ## Flips a bitboard along the `a8`-`h1` anti-diagonal, such as `a1` to `h8`.
  var bits = bb.bits
  var t = bits xor (bits shl 36)
  bits = bits xor ((t xor (bits shr 36)) and 0xF0F0_F0F0_0F0F_0F0F'u64)
  t = (bits xor (bits shl 18)) and 0xCCCC_0000_CCCC_0000'u64
  bits = bits xor t xor (t shr 18)
  t = (bits xor (bits shl 9)) and 0xAA00_AA00_AA00_AA00'u64
  Bitboard(bits: bits xor t xor (t shr 9))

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
  result = bbEmpty
  for delta in deltas:
    var current = square
    while true:
      let index = current.ord + delta
      if index < 0 or index >= 64:
        break
      let next = Square.fromIndex(index)
      if distance(current, next) > 2:
        break
      result.incl(next)
      # `in` does not find `contains` when this module runs code at compile time.
      if occupied.contains(next):
        break
      current = next

func buildStepAttacks(deltas: openArray[int]): array[Square, Bitboard] =
  result = default(array[Square, Bitboard])
  for square in Square:
    result[square] = slidingAttacks(square, bbAll, deltas)

func buildRays(delta: int): array[Square, Bitboard] =
  result = default(array[Square, Bitboard])
  for square in Square:
    result[square] = slidingAttacks(square, bbEmpty, [delta])

func buildLines(delta: int): array[Square, Bitboard] =
  result = default(array[Square, Bitboard])
  for square in Square:
    result[square] =
      slidingAttacks(square, bbEmpty, [delta, -delta]) or bbSquares[square]

const
  bbKnightAttacks* = buildStepAttacks([17, 15, 10, 6, -17, -15, -10, -6])
  bbKingAttacks* = buildStepAttacks([9, 8, 7, 1, -9, -8, -7, -1])
  bbPawnAttacks*: array[Color, array[Square, Bitboard]] =
    [buildStepAttacks([-7, -9]), buildStepAttacks([7, 9])]

  raysNorth = buildRays(8)
  raysSouth = buildRays(-8)
  raysEast = buildRays(1)
  raysWest = buildRays(-1)
  raysNorthEast = buildRays(9)
  raysNorthWest = buildRays(7)
  raysSouthEast = buildRays(-7)
  raysSouthWest = buildRays(-9)

  bbDiagonals = buildLines(9)
  bbAntiDiagonals = buildLines(7)

func positiveRayAttacks(occupied, rayMask, squareBit: Bitboard): Bitboard =
  let blockers = ((occupied and rayMask) or squareBit).bits
  Bitboard(bits: (blockers - (squareBit.bits shl 1)) xor blockers) and rayMask

func negativeRayAttacks(occupied, rayMask: Bitboard): Bitboard =
  # The extra bit stands for an empty ray.
  let blockers = (occupied and rayMask).bits or 1
  {.assume: blockers != 0.}
  let highest = 1'u64 shl highestBit(blockers)
  rayMask and not Bitboard(bits: highest - 1)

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

  let fileDelta = a.file.ord - b.file.ord
  let rankDelta = a.rank.ord - b.rank.ord

  if rankDelta == 0:
    bbRanks[a.rank]
  elif fileDelta == 0:
    bbFiles[a.file]
  elif abs(fileDelta) == abs(rankDelta):
    if fileDelta == rankDelta: bbDiagonals[a] else: bbAntiDiagonals[a]
  else:
    bbEmpty

func between*(a, b: Square): Bitboard =
  ## Gets the squares strictly between two aligned squares.
  let line = ray(a, b)
  let span = (bbAll.bits shl a.ord) xor (bbAll.bits shl b.ord)
  let bits = line.bits and span
  # The lowest bit is one of the two squares.
  Bitboard(bits: bits and (bits - 1))
