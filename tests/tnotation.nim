import std/strutils
import nimblechess/[board, fen, notation]
import ./[minitest, positions]

func errorOf(parsed: Result[Move, string]): string =
  case parsed
  of Ok(move): "no error for " & move.uci
  of Err(message): message

const pinnedKnight = "4k3/8/8/8/4r3/8/4N3/4K3 w - - 0 1"

proc moves(ucis: openArray[string]): seq[Move] =
  result = @[]
  for uci in ucis:
    result.add(move(uci))

suite "UCI":
  test "reading":
    check valueOf(initBoard().parseUci("e2e4")) == move("e2e4")
    check valueOf(initBoard().parseUci("0000")).isNull

    let promotion = position("7k/4P3/8/8/8/8/8/4K3 w - - 0 1")
    check valueOf(promotion.parseUci("e7e8q")) == move("e7e8q")
    check promotion.parseUci("e7e8").isErr
    check promotion.parseUci("e7e8k").isErr

    let castling = position("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
    check valueOf(castling.parseUci("e1g1")) == move("e1g1")
    check valueOf(castling.parseUci("e1c1")) == move("e1c1")

  test "errors":
    for uci in ["", "e2", "e2e4x", "e2e9", "P@e4", "e4", " e2e4"]:
      check errorOf(initBoard().parseUci(uci)) == "invalid uci: " & uci
    for uci in ["e2e5", "e7e5", "e2e4q", "e4e5", "e1h1"]:
      check errorOf(initBoard().parseUci(uci)) ==
        "illegal uci: " & uci & " in " & startingFen
    check position(pinnedKnight).parseUci("e2c3").isErr

  test "pushing":
    var board = initBoard()
    check valueOf(board.pushUci("e2e4")) == move("e2e4")
    check board.moveCount == 1

    check board.pushUci("e7e5x").isErr
    check board.pushUci("e2e4").isErr
    check board.moveCount == 1
    check board.fen ==
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"

suite "Writing SAN":
  test "pieces and pawns":
    check initBoard().san(move("g1f3")) == "Nf3"
    check initBoard().san(move("e2e4")) == "e4"
    check initBoard().san(Move.null) == "--"

    let board = position(
      "rnbq1rk1/ppp1bpp1/4pn1p/3p2B1/2PP4/2N1PN2/PP3PPP/R2QKB1R w KQ - 0 7")
    check board.san(move("g5f6")) == "Bxf6"
    check board.san(move("c4d5")) == "cxd5"
    check board.san(move("a1c1")) == "Rc1"
    check board.san(move("d1b3")) == "Qb3"
    check board.san(move("e1d2")) == "Kd2"

  test "castling":
    check position(
      "rnbk1b1r/ppp2pp1/5n1p/4p1B1/2P5/2N5/PP2PPPP/R3KBNR w KQ - 0 7")
      .san(move("e1c1")) == "O-O-O+"

    let both = position("r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1")
    check both.san(move("e8g8")) == "O-O"
    check both.san(move("e8c8")) == "O-O-O"
    check both.lan(move("e8c8")) == "O-O-O"
    check both.san(move("e8f8")) == "Kf8"

  test "check and checkmate":
    check position("6bk/7b/8/3pP3/8/8/8/Q3K3 w - d6 0 2")
      .san(move("e5d6")) == "exd6#"

    let promotion = position(
      "7k/1p2Npbp/8/2P5/1P1r4/3b2QP/3q1pPK/2RB4 b - - 1 29")
    check promotion.san(move("f2f1q")) == "f1=Q"
    check promotion.san(move("f2f1n")) == "f1=N+"

  test "other pieces that can move to the square":
    let board = position("N3k2N/8/8/3N4/N4N1N/2R5/1R6/4K3 w - - 0 1")
    check board.san(move("e1f1")) == "Kf1"
    check board.san(move("c3c2")) == "Rcc2"
    check board.san(move("b2c2")) == "Rbc2"
    check board.san(move("a4b6")) == "N4b6"
    check board.san(move("h8g6")) == "N8g6"
    check board.san(move("h4g6")) == "Nh4g6"

    # The file is enough if no other piece is on it.
    check position("8/2KN1p2/5p2/3N1B1k/5PNp/7P/7P/8 w - - 0 1")
      .san(move("d5f6")) == "N5xf6#"
    # The other knight is pinned.
    check position("8/8/8/R2nkn2/8/8/2K5/8 b - - 0 1")
      .san(move("f5e3")) == "Ne3+"

  test "long notation":
    let board = position("N3k2N/8/8/3N4/N4N1N/2R5/1R6/4K3 w - - 0 1")
    check board.lan(move("e1f1")) == "Ke1-f1"
    check board.lan(move("c3c2")) == "Rc3-c2"
    check board.lan(move("a4c5")) == "Na4-c5"
    check board.lan(Move.null) == "--"

    let pawns = position("6bk/7b/8/3pP3/8/8/8/Q3K3 w - d6 0 2")
    check pawns.lan(move("e5d6")) == "e5xd6#"
    check pawns.lan(move("e5e6")) == "e5-e6+"
    check position("7k/4P3/8/8/8/8/8/4K3 w - - 0 1").lan(move("e7e8r")) ==
      "e7-e8=R+"

suite "Reading SAN":
  test "every legal move":
    for fen in [
      startingFen,
      "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
      "r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1",
      "N3k2N/8/8/3N4/N4N1N/2R5/1R6/4K3 w - - 0 1",
      "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
      "4k3/8/8/3pPp2/8/8/8/4K3 w - d6 0 2",
      "1n2k3/P1P5/8/8/8/8/8/4K3 w - - 0 1",
    ]:
      let board = position(fen)
      for move in board.legalMoves:
        check valueOf(board.parseSan(board.san(move))) == move
        check valueOf(board.parseSan(board.lan(move))) == move
        check valueOf(board.parseSan(move.uci)) == move

  test "optional parts":
    let board = position(
      "rnbqk2r/ppppppbp/5np1/8/8/5NP1/PPPPPPBP/RNBQK2R w KQkq - 2 4")
    for san in ["Nc3", "Nbc3", "N1c3", "Nb1c3", "Nb1-c3", "N-c3", "Nc3+",
                "Nc3#", "b1c3", "b1-c3", "Nxc3"]:
      check valueOf(board.parseSan(san)) == move("b1c3")
    for san in ["O-O", "0-0", "O-O+", "0-0#", "e1g1"]:
      check valueOf(board.parseSan(san)) == move("e1g1")

    let queenside = position("4k3/8/8/8/8/8/8/R3K3 w Q - 0 1")
    for san in ["O-O-O", "0-0-0", "O-O-O#", "0-0-0+", "e1c1"]:
      check valueOf(queenside.parseSan(san)) == move("e1c1")

    let pawns = position("1n2k3/P7/8/3pP3/8/8/8/4K3 w - d6 0 2")
    for san in ["a8=N", "a8N", "a8=n", "a8n", "a7a8n", "a7-a8=N+", "aa8=N"]:
      check valueOf(pawns.parseSan(san)) == move("a7a8n")
    for san in ["axb8=B", "ab8b", "a7b8B", "a7xb8=B"]:
      check valueOf(pawns.parseSan(san)) == move("a7b8b")
    for san in ["exd6", "ed6", "e5d6", "e5xd6"]:
      check valueOf(pawns.parseSan(san)) == move("e5d6")

  test "null moves":
    for san in ["--", "Z0", "0000", "@@@@"]:
      check valueOf(initBoard().parseSan(san)).isNull

  test "invalid text":
    for san in ["", "+", "=Q", "e", "4", "x", "e9", "i4", "E4", "nf3", "Pe4",
                "Nf3\n", " Nf3", "Nf3 ", "Nf3++", "Nf3!", "Ngxxf3", "N1gf3",
                "NNf3", "e4=", "e4==Q", "e8=K", "e8=P", "O-O-", "O-O-O-O",
                "O-0", "o-o", "--+", "N@f3", "e2e4e5"]:
      check errorOf(initBoard().parseSan(san)) == "invalid san: " & san

  test "illegal moves":
    for san in ["Nd4", "e5", "exd3", "O-O", "O-O-O", "Ke2", "Qd1", "e4=Q",
                "e2e5", "e7e5", "Na1c3"]:
      check errorOf(initBoard().parseSan(san)) ==
        "illegal san: " & san & " in " & startingFen

    check position(pinnedKnight).parseSan("Nc3").isErr

    # A piece needs its letter, unless both squares are given.
    check initBoard().parseSan("bc3").isErr
    check position("4k3/8/8/8/8/8/8/R3K3 w - - 0 1").parseSan("a4").isErr

    # Castling has its own notation.
    let castling = position("4k3/8/8/8/8/8/8/4K2R w K - 0 1")
    check castling.parseSan("Kg1").isErr
    check castling.parseSan("Kh1").isErr
    check castling.parseSan("O-O-O").isErr
    check valueOf(castling.parseSan("Kf1")) == move("e1f1")

    # A pawn capture needs the file of the pawn.
    check position("4k3/8/8/4Pp2/8/8/8/4K3 w - f6 0 2").parseSan("f6").isErr
    check position(
      "2rq1rk1/pb2bppp/1p2p3/n1ppPn2/2PP4/PP3N2/1B1NQPPP/RB3RK1 b - - 4 13")
      .parseSan("c4").isErr

  test "ambiguous moves":
    let board = position("8/8/1n6/3R1P2/1n6/2k2K2/3p4/r6r b - - 0 82")
    for san in ["Rf1", "Nd5", "Nbd5"]:
      check errorOf(board.parseSan(san)) ==
        "ambiguous san: " & san & " in " & board.fen
    check valueOf(board.parseSan("Raf1")) == move("a1f1")
    check valueOf(board.parseSan("N4d5")) == move("b4d5")

  test "missing promotion":
    let board = position("7k/4P3/8/8/8/8/8/4K3 w - - 0 1")
    for san in ["e8", "e7e8", "e8+"]:
      check errorOf(board.parseSan(san)) ==
        "missing promotion in san: " & san & " in " & board.fen

  test "pushing":
    var board = initBoard()
    check valueOf(board.pushSan("e4")) == move("e2e4")
    check board.pushSan("Nc6\n").isErr
    check board.pushSan("e4").isErr
    check board.moveCount == 1

    check valueOf(board.pushSan("Nc6")) == move("b8c6")
    check valueOf(board.pushSan("--")).isNull
    check board.moveCount == 3
    check board.fen ==
      "r1bqkbnr/pppppppp/2n5/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 2 2"

suite "Variations":
  test "starting with white":
    let start = initBoard()
    check valueOf(start.variationSan(moves(["e2e4", "e7e5", "g1f3"]))) ==
      "1. e4 e5 2. Nf3"
    check valueOf(start.variationSan(moves([]))) == ""
    check start.moveCount == 0

  test "starting with black":
    var board = position(
      "rn1qr1k1/1p2bppp/p3p3/3pP3/P2P1B2/2RB1Q1P/1P3PP1/R5K1 w - - 0 19")
    check valueOf(board.variationSan(moves(["d3h7", "g8h7", "f3h5"]))) ==
      "19. Bxh7+ Kxh7 20. Qh5+"
    board.push(move("d3h7"))
    check valueOf(board.variationSan(moves(
      ["g8h7", "f3h5", "h7g8", "c3g3"]))) == "19... Kxh7 20. Qh5+ Kg8 21. Rg3"

  test "illegal moves":
    case initBoard().variationSan(moves(["e2e4", "e2e4"]))
    of Ok(text): check text == "an error"
    of Err(message): check message ==
      "illegal move e2e4 in " &
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
    check initBoard().variationSan([Move.null]).isErr
    check position(pinnedKnight).variationSan([move("e2c3")]).isErr
