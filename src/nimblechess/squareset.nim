## Sets of squares packed into a bitboard.

import std/[hashes, options, strutils]
import ./bitboard
export bitboard, options

type
  SquareSet* = distinct Bitboard
    ## A set of squares, stored as a bitboard.

func mask*(squares: SquareSet): Bitboard =
  ## Gets the raw bitboard behind a set.
  Bitboard(squares)

func `==`*(a, b: SquareSet): bool {.borrow.}

func hash*(squares: SquareSet): Hash =
  hash(squares.mask)

func contains*(squares: SquareSet, square: Square): bool =
  (squares.mask and bbSquares[square]) != 0

func card*(squares: SquareSet): int =
  ## Counts the squares in the set.
  popcount(squares.mask)

func len*(squares: SquareSet): int =
  card(squares)

iterator items*(squares: SquareSet): Square =
  ## Yields the squares from lowest to highest.
  for square in scanForward(squares.mask):
    yield square

iterator itemsReversed*(squares: SquareSet): Square =
  ## Yields the squares from highest to lowest.
  for square in scanReversed(squares.mask):
    yield square

func incl*(squares: var SquareSet, square: Square) =
  ## Adds a square to the set.
  squares = SquareSet(squares.mask or bbSquares[square])

func excl*(squares: var SquareSet, square: Square) =
  ## Removes a square from the set.
  squares = SquareSet(squares.mask and not bbSquares[square])

func clear*(squares: var SquareSet) =
  ## Removes all squares from the set.
  squares = SquareSet(bbEmpty)

func pop*(squares: var SquareSet): Option[Square] =
  ## Removes and returns the lowest square, if any.
  result = lsb(squares.mask)
  if result.isSome:
    squares.excl(result.get)

func initSquareSet*(): SquareSet =
  ## Creates an empty set.
  SquareSet(bbEmpty)

func initSquareSet*(squares: set[Square]): SquareSet =
  ## Creates a set from a set literal.
  cast[SquareSet](cast[Bitboard](squares))

func initSquareSet*(squares: openArray[Square]): SquareSet =
  ## Creates a set from a list of squares.
  for square in squares:
    result.incl(square)

func fromSquare*(_: typedesc[SquareSet], square: Square): SquareSet =
  ## Creates a set containing a single square.
  SquareSet(bbSquares[square])

func `+`*(a, b: SquareSet): SquareSet =
  ## Gets the union of two sets.
  SquareSet(a.mask or b.mask)

func `*`*(a, b: SquareSet): SquareSet =
  ## Gets the intersection of two sets.
  SquareSet(a.mask and b.mask)

func `-`*(a, b: SquareSet): SquareSet =
  ## Gets the difference of two sets.
  SquareSet(a.mask and not b.mask)

func symmetricDifference*(a, b: SquareSet): SquareSet =
  ## Gets the squares in exactly one of two sets.
  SquareSet(a.mask xor b.mask)

func `not`*(squares: SquareSet): SquareSet =
  ## Gets the complement of a set.
  SquareSet(not squares.mask)

func `<=`*(a, b: SquareSet): bool =
  ## Tests if every square of `a` is in `b`.
  (a.mask and not b.mask) == 0

func `<`*(a, b: SquareSet): bool =
  ## Tests if `a` is a strict subset of `b`.
  a <= b and a != b

func `<<`*(squares: SquareSet, amount: int): SquareSet =
  ## Shifts the set towards higher square indices.
  SquareSet(squares.mask shl amount)

func `>>`*(squares: SquareSet, amount: int): SquareSet =
  ## Shifts the set towards lower square indices.
  SquareSet(squares.mask shr amount)

func mirror*(squares: SquareSet): SquareSet =
  ## Mirrors the set vertically.
  SquareSet(flipVertical(squares.mask))

iterator carryRippler*(squares: SquareSet): Bitboard =
  ## Yields every subset of the set.
  var subset = bbEmpty
  while true:
    yield subset
    subset = (subset - squares.mask) and squares.mask
    if subset == bbEmpty:
      break

func `$`*(squares: SquareSet): string =
  ## Renders the set as an eight by eight grid.
  var parts: seq[string]
  for square in squaresMirrored:
    parts.add(if squares.contains(square): "1" else: ".")
    if squareFile(square) != 7:
      parts.add(" ")
    elif square != Square.H1:
      parts.add("\n")
  parts.join()

func ray*(_: typedesc[SquareSet], a, b: Square): SquareSet =
  ## Gets all squares on the rank, file or diagonal through two squares.
  SquareSet(ray(a, b))

func between*(_: typedesc[SquareSet], a, b: Square): SquareSet =
  ## Gets the squares strictly between two aligned squares.
  SquareSet(between(a, b))
