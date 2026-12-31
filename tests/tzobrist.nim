import std/sets
import nimblechess/[board, zobrist]
import ./[minitest, positions]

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

proc walk(board: var Board, depth: int): int =
  ## Counts the positions in which the hash is wrong after a push or a pop.
  result = 0
  if depth > 0:
    for move in board.legalMoves:
      let before = board.zobrist
      board.push(move)
      if board.zobrist != board.computeZobrist:
        inc result
      result += board.walk(depth - 1)
      board.pop()
      if board.zobrist != before:
        inc result

suite "Zobrist hash of moves":
  test "every move updates the hash":
    for (fen, depth) in [
      ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 3),
      ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
       2),
      ("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 3),
      ("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 2),
      ("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 2),
    ]:
      var board = position(fen)
      check board.walk(depth) == 0

  test "transposition":
    var board = initBoard()
    for uci in ["g1f3", "g8f6", "f3g1", "f6g8"]:
      check board.zobrist == board.computeZobrist
      board.push(move(uci))
    check board.zobrist == initBoard().zobrist

  test "null move":
    var board = initBoard()
    board.push(Move.null)
    check board.zobrist ==
      (initBoard().zobrist xor zobristKeys.blackToMove)

  test "a double push only counts if it can be captured":
    var board = initBoard()
    board.push(move("e2e4"))
    check board.epSquare == some(Square.E3)
    let hash = board.zobrist
    board.epSquare = none[Square]()
    check board.zobrist == hash
