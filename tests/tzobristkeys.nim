import std/sets
import nimblechess/zobrist
import ./minitest

suite "Zobrist keys":
  test "all keys differ":
    var keys = initHashSet[uint64]()
    for color in Color:
      for pieceType in PieceType:
        for square in Square:
          keys.incl(zobristKeys.pieces[color][pieceType][square])
    keys.incl(zobristKeys.blackToMove)
    for square in Square:
      keys.incl(zobristKeys.castling[square])
    for file in FileIndex:
      keys.incl(zobristKeys.epFile[file])

    check keys.len == 2 * 6 * 64 + 1 + 64 + 8
    check 0'u64 notin keys

  # Stored hashes become useless if a key changes, so these values are fixed.
  test "keys never change":
    check zobristKeys.pieces[Black][Pawn][Square.A1] ==
      0x95EA_5205_DA9A_4106'u64
    check zobristKeys.pieces[White][King][Square.H8] ==
      0x184B_82A0_BDA1_0AB5'u64
    check zobristKeys.blackToMove == 0xCA15_CE6A_3822_AB77'u64
    check zobristKeys.castling[Square.A1] == 0xD577_1EB5_89B8_6477'u64
    check zobristKeys.castling[Square.H8] == 0x626D_6FD4_0B75_2BBA'u64
    check zobristKeys.epFile[FileA] == 0x4CE5_2692_A447_2071'u64
    check zobristKeys.epFile[FileH] == 0x828C_3443_F424_6CC7'u64

  test "start position":
    const backrank = [Rook, Knight, Bishop, Queen, King, Bishop, Knight, Rook]

    var hash = 0'u64
    for file in FileIndex:
      let pieceType = backrank[file.ord]
      hash = hash xor
        zobristKeys.pieces[White][pieceType][square(file, Rank1)] xor
        zobristKeys.pieces[White][Pawn][square(file, Rank2)] xor
        zobristKeys.pieces[Black][Pawn][square(file, Rank7)] xor
        zobristKeys.pieces[Black][pieceType][square(file, Rank8)]
    for square in bbCorners:
      hash = hash xor zobristKeys.castling[square]

    check hash == 0x99F0_FC22_721D_367D'u64
