## Deterministic keys for Zobrist hashing.
##
## The hash of a position is the `xor` of the keys of everything in it, so a
## move only has to `xor` the keys that change.

import ./[piece, bitboard]
export piece, bitboard

type
  Xoshiro256StarStar = object
    ## The xoshiro256** generator by Blackman and Vigna.
    state: array[4, uint64]

  ZobristKeys* = object
    ## A key for every feature of a position that is part of its hash.
    pieces*: array[Color, array[PieceType, array[Square, uint64]]]
      ## The keys for every piece on every square.
    blackToMove*: uint64
      ## The key that is included when black is to move.
    castling*: array[Square, uint64]
      ## The keys for every rook square with castling rights.
    epFile*: array[FileIndex, uint64]
      ## The keys for the file of the en passant square.

func splitmix64(state: var uint64): uint64 =
  ## Advances the state and returns the next value.
  ##
  ## Only used to seed the generator, as recommended by the reference.
  state = state + 0x9E37_79B9_7F4A_7C15'u64
  result = state
  result = (result xor (result shr 30)) * 0xBF58_476D_1CE4_E5B9'u64
  result = (result xor (result shr 27)) * 0x94D0_49BB_1331_11EB'u64
  result = result xor (result shr 31)

func initXoshiro256StarStar(seed: uint64): Xoshiro256StarStar =
  result = Xoshiro256StarStar(state: [0'u64, 0, 0, 0])
  var state = seed
  for i in 0 ..< result.state.len:
    result.state[i] = splitmix64(state)

func rotateLeft(bits: uint64, distance: int): uint64 {.
    requires: distance > 0 and distance < 64.} =
  (bits shl distance) or (bits shr (64 - distance))

func next(rng: var Xoshiro256StarStar): uint64 =
  result = rotateLeft(rng.state[1] * 5, 7) * 9

  let t = rng.state[1] shl 17
  rng.state[2] = rng.state[2] xor rng.state[0]
  rng.state[3] = rng.state[3] xor rng.state[1]
  rng.state[1] = rng.state[1] xor rng.state[2]
  rng.state[0] = rng.state[0] xor rng.state[3]
  rng.state[2] = rng.state[2] xor t
  rng.state[3] = rotateLeft(rng.state[3], 45)

func matchesReference(): bool =
  ## Compares the generator with the output of the reference implementation for
  ## the state `[1, 2, 3, 4]`.
  let expected = [11520'u64, 0, 1509978240, 1215971899390074240'u64,
    1216172134540287360'u64, 607988272756665600'u64]

  var rng = Xoshiro256StarStar(state: [1'u64, 2, 3, 4])
  result = true
  for value in expected:
    if rng.next() != value:
      result = false

# Nimony doesn't support `static` blocks. This does the same compile
# time check I suppose.
when not matchesReference():
  {.error: "the xoshiro256** generator does not match its reference".}

func buildZobristKeys(seed: uint64): ZobristKeys =
  result = default(ZobristKeys)
  var rng = initXoshiro256StarStar(seed)

  for color in Color:
    for pieceType in PieceType:
      for square in Square:
        result.pieces[color][pieceType][square] = rng.next()

  result.blackToMove = rng.next()

  for square in Square:
    result.castling[square] = rng.next()

  for file in FileIndex:
    result.epFile[file] = rng.next()

const zobristKeys* = buildZobristKeys(0x0000_6E69_6D62_6C65'u64)
  ## The keys that every hash is built from.
  ##
  ## They come from a fixed seed (`nimble` in ASCII), so hashes are the same in
  ## every build.
