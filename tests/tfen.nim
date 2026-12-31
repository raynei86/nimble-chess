import nimblechess/[board, fen]
import nimblechess/private/parsing
import ./minitest

func errorOf(fen: string): string =
  case Board.fromFen(fen)
  of Ok(board): "no error for " & board.fen
  of Err(message): message

suite "FEN":
  test "starting position":
    check initBoard().fen == startingFen

    let board = valueOf(Board.fromFen(startingFen))
    check board == initBoard()
    check board.zobrist == initBoard().zobrist
    check board.moveCount == 0

  test "every part":
    let board = valueOf(Board.fromFen(
      "r3k3/8/8/8/3Pp3/8/8/4K2R b Kq d3 12 34"))
    check board.boardFen == "r3k3/8/8/8/3Pp3/8/8/4K2R"
    check board.turn == Black
    check board.castlingRights == {WhiteKingside, BlackQueenside}
    check board.epSquare == some(Square.D3)
    check board.halfmoveClock == 12
    check board.fullmoveNumber == 34
    check board.zobrist == board.computeZobrist

  test "reading and writing":
    for fen in [
      startingFen,
      "8/8/8/8/8/8/8/8 w - - 0 1",
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
      "r3k2r/8/8/8/8/8/8/R3K2R b Qk - 3 9",
      "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 99 250",
      "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2",
    ]:
      check valueOf(Board.fromFen(fen)).fen == fen

  test "missing parts":
    let board = valueOf(Board.fromFen("4k3/8/8/8/8/8/8/R3K3"))
    check board.fen == "4k3/8/8/8/8/8/8/R3K3 w - - 0 1"
    check valueOf(Board.fromFen("4k3/8/8/8/8/8/8/R3K3 b Q")).fen ==
      "4k3/8/8/8/8/8/8/R3K3 b Q - 0 1"
    check valueOf(Board.fromFen("4k3/8/8/8/8/8/8/R3K3 b Q - 7")).fen ==
      "4k3/8/8/8/8/8/8/R3K3 b Q - 7 1"

  test "spaces":
    check valueOf(Board.fromFen("  4k3/8/8/8/8/8/8/R3K3  b\tQ -  7 8\n")).fen ==
      "4k3/8/8/8/8/8/8/R3K3 b Q - 7 8"

  test "castling rights":
    let pieces = "r3k2r/8/8/8/8/8/8/R3K2R w "
    for rights in ["K", "Q", "k", "q", "KQ", "Kk", "Qq", "kq", "KQk", "Qkq"]:
      let fen = pieces & rights & " - 0 1"
      check valueOf(Board.fromFen(fen)).fen == fen
    check valueOf(Board.fromFen(pieces & "qkQK - 0 1")).castlingRights ==
      allCastlingRights

    # Impossible rights can be read, so that `status` can report them.
    let board = valueOf(Board.fromFen("4k2r/8/8/8/8/8/8/4K3 w KQkq - 0 1"))
    check board.castlingRights == allCastlingRights
    check board.status == {Status.InvalidCastlingRights}
    check board.fen == "4k2r/8/8/8/8/8/8/4K3 w k - 0 1"

  test "en passant square":
    var board = initBoard()
    board.push(Move.fromUci("e2e4").get)
    let pieces = "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq "
    check board.fen == pieces & "- 0 1"
    check board.fen(EnPassantMode.PseudoLegal) == pieces & "- 0 1"
    check board.fen(EnPassantMode.Always) == pieces & "e3 0 1"
    check board.epSquare(EnPassantMode.Legal).isNone
    check board.epSquare(EnPassantMode.Always) == some(Square.E3)

    # The pawn could capture, but that would expose the king.
    let pinned = "rnbqk1nr/bb3p1p/1q2r3/2pPp3/3P4/7P/1PP1NpPP/R1BQKBNR w KQkq "
    board = valueOf(Board.fromFen(pinned & "c6 0 1"))
    check board.hasPseudoLegalEnPassant
    check board.fen == pinned & "- 0 1"
    check board.fen(EnPassantMode.PseudoLegal) == pinned & "c6 0 1"
    check board.fen(EnPassantMode.Always) == pinned & "c6 0 1"

  test "move counters":
    let position = "4k3/8/8/8/8/8/8/4K3 w - - "
    # Some programs start counting at 0.
    check valueOf(Board.fromFen(position & "0 0")).fullmoveNumber == 1
    check valueOf(Board.fromFen(position & "007 010")).fen == position & "7 10"
    check valueOf(Board.fromFen(position & "9223372036854775807 1"))
      .halfmoveClock == high(int)

  test "errors":
    check errorOf("") == "empty fen"
    check errorOf(" \n") == "empty fen"
    check errorOf("4k3/8/8/8/8/8/8/4K3 w - - 0 1 x") ==
      "expected at most 6 parts in fen: 4k3/8/8/8/8/8/8/4K3 w - - 0 1 x"
    check errorOf("4k3/8/8/8/8/8/8 w - - 0 1") ==
      "expected 8 rows in position part of fen: 4k3/8/8/8/8/8/8"

    let pieces = "4k3/8/8/8/8/8/8/4K3 "
    for turn in ["W", "x", "white", "-"]:
      let fen = pieces & turn & " - - 0 1"
      check errorOf(fen) == "expected 'w' or 'b' for turn part of fen: " & fen
    for rights in ["x", "KK", "KQkqK", "K-", "--", "HAha", "0"]:
      let fen = pieces & "w " & rights & " - 0 1"
      check errorOf(fen) == "invalid castling part in fen: " & fen
    for square in ["e", "e9", "i3", "E3", "e33", "0", "--"]:
      let fen = pieces & "w - " & square & " 0 1"
      check errorOf(fen) == "invalid en passant part in fen: " & fen
    for number in ["x", "-1", "+1", "1.5", "1_0", "9223372036854775808",
                   "99999999999999999999"]:
      let clock = pieces & "w - - " & number & " 1"
      check errorOf(clock) == "invalid half-move clock in fen: " & clock
      let count = pieces & "w - - 0 " & number
      check errorOf(count) == "invalid fullmove number in fen: " & count
    check parseCount("").isNone
