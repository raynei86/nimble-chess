## Deterministic Zobrist hashing keys.

import ./piece
import ./bitboard
export piece, bitboard

func splitmix64(state: var uint64): uint64 =
  ## Advances the state and returns the next value.
  ##
  ## Only used to seed the generator, as recommended by the reference.
  state = state + 0x9E37_79B9_7F4A_7C15'u64
  var z = state
  z = (z xor (z shr 30)) * 0xBF58_476D_1CE4_E5B9'u64
  z = (z xor (z shr 27)) * 0x94D0_49BB_1331_11EB'u64
  z xor (z shr 31)

type Xoshiro256StarStar = object
  ## The xoshiro256** generator by Blackman and Vigna.
  state: array[4, uint64]

func rotl(x: uint64, k: int): uint64 =
  (x shl k) or (x shr (64 - k))

func initXoshiro256StarStar(seed: uint64): Xoshiro256StarStar =
  var state = seed
  for i in 0..3:
    result.state[i] = splitmix64(state)

func next(rng: var Xoshiro256StarStar): uint64 =
  result = rotl(rng.state[1] * 5, 7) * 9

  let t = rng.state[1] shl 17
  rng.state[2] = rng.state[2] xor rng.state[0]
  rng.state[3] = rng.state[3] xor rng.state[1]
  rng.state[1] = rng.state[1] xor rng.state[2]
  rng.state[0] = rng.state[0] xor rng.state[3]
  rng.state[2] = rng.state[2] xor t
  rng.state[3] = rotl(rng.state[3], 45)

static:
  # Reference vector from the xoshiro256** reference implementation for the
  # state [1, 2, 3, 4].
  var rng = Xoshiro256StarStar(state: [1'u64, 2, 3, 4])
  doAssert rng.next == 11520'u64
  doAssert rng.next == 0'u64
  doAssert rng.next == 1509978240'u64
  doAssert rng.next == 1215971899390074240'u64
  doAssert rng.next == 1216172134540287360'u64
  doAssert rng.next == 607988272756665600'u64

const zobrist = block:
  ## All keys are derived from this fixed seed, so hashes are reproducible.
  var rng = initXoshiro256StarStar(0x0000_6E69_6D62_6C65'u64) # "nimble"
  var keys: tuple[
    pieces: array[Color, array[PieceType, array[Square, uint64]]],
    turn: uint64,
    castling: array[Square, uint64],
    ep: array[FileIndex, uint64],
  ]

  for color in Color:
    for pieceType in PieceType:
      for square in Square:
        keys.pieces[color][pieceType][square] = rng.next()

  keys.turn = rng.next()

  for square in Square:
    keys.castling[square] = rng.next()

  for file in low(FileIndex)..high(FileIndex):
    keys.ep[file] = rng.next()

  keys

const
  zobristPieceKeys* = zobrist.pieces
    ## A key for every piece on every square.
  zobristTurnKey* = zobrist.turn
    ## A key that is included when black is to move.
  zobristCastlingKeys* = zobrist.castling
    ## A key for every rook square with castling rights.
  zobristEpKeys* = zobrist.ep
    ## A key for the file of the en passant square.
