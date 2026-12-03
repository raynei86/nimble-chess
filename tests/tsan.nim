import std/[options, sequtils, strutils, unittest]
import nimblechess

proc uciMove(uci: string): Move =
  Move.fromUci(uci).get

suite "SAN":
  test "formatting":
    # Castling with check.
    const castlingFen =
      "rnbk1b1r/ppp2pp1/5n1p/4p1B1/2P5/2N5/PP2PPPP/R3KBNR w KQ - 0 7"
    let castling = Board.fromFen(castlingFen).get
    check castling.san(uciMove("e1a1")) == "O-O-O+"
    check castling.fen == castlingFen

    # En passant mate.
    let enPassant = Board.fromFen("6bk/7b/8/3pP3/8/8/8/Q3K3 w - d6 0 2").get
    check enPassant.san(uciMove("e5d6")) == "exd6#"

    # Disambiguation.
    const disambiguationFen = "N3k2N/8/8/3N4/N4N1N/2R5/1R6/4K3 w - - 0 1"
    let disambiguation = Board.fromFen(disambiguationFen).get
    check disambiguation.san(uciMove("e1f1")) == "Kf1"
    check disambiguation.san(uciMove("c3c2")) == "Rcc2"
    check disambiguation.san(uciMove("b2c2")) == "Rbc2"
    check disambiguation.san(uciMove("a4b6")) == "N4b6"
    check disambiguation.san(uciMove("h8g6")) == "N8g6"
    check disambiguation.san(uciMove("h4g6")) == "Nh4g6"
    check disambiguation.fen == disambiguationFen

    # Do not use overly specific disambiguation.
    let bug = Board.fromFen("8/2KN1p2/5p2/3N1B1k/5PNp/7P/7P/8 w - -").get
    check bug.san(uciMove("d5f6")) == "N5xf6#"

    # Do not disambiguate illegal alternatives.
    let illegalAlternative = Board.fromFen(
      "8/8/8/R2nkn2/8/8/2K5/8 b - - 0 1").get
    check illegalAlternative.san(uciMove("f5e3")) == "Ne3+"

    # Promotion.
    let promotion = Board.fromFen(
      "7k/1p2Npbp/8/2P5/1P1r4/3b2QP/3q1pPK/2RB4 b - - 1 29").get
    check promotion.san(uciMove("f2f1q")) == "f1=Q"
    check promotion.san(uciMove("f2f1n")) == "f1=N+"

    check initBoard().san(Move.null) == "--"

  test "long algebraic":
    const fen = "N3k2N/8/8/3N4/N4N1N/2R5/1R6/4K3 w - - 0 1"
    let board = Board.fromFen(fen).get
    check board.lan(uciMove("e1f1")) == "Ke1-f1"
    check board.lan(uciMove("c3c2")) == "Rc3-c2"
    check board.lan(uciMove("a4c5")) == "Na4-c5"
    check board.fen == fen

    let capture = Board.fromFen(
      "rnbq1rk1/ppp1bpp1/4pn1p/3p2B1/2PP4/2N1PN2/PP3PPP/R2QKB1R w KQ - 0 7").get
    check capture.lan(uciMove("g5f6")) == "Bg5xf6"

    let pawns = Board.fromFen("6bk/7b/8/3pP3/8/8/8/Q3K3 w - d6 0 2").get
    check pawns.lan(uciMove("e5d6")) == "e5xd6#"
    check pawns.lan(uciMove("e5e6")) == "e5-e6+"

  test "castling":
    let board = Board.fromFen("4k3/8/8/8/8/8/8/4K2R w K - 0 1").get
    let move = board.parseSan("O-O")
    check move.isOk
    check move.get == uciMove("e1g1")
    check board.parseSan("Kg1").isErr
    check board.parseSan("Kh1").isErr

    # Chess960: the king starts on f1 and the rook on g1.
    var chess960 = Board.fromFen(
      "3r1k1r/4pp2/8/8/8/8/8/4RKR1 w Gd - 1 1", chess960 = true).get
    var castle = chess960.parseSan("O-O")
    check castle.isOk
    check castle.get.fromSquare == Square.F1
    check castle.get.toSquare == Square.G1
    check chess960.san(castle.get) == "O-O"
    chess960.push(castle.get)
    check chess960.shredderFen == "3r1k1r/4pp2/8/8/8/8/8/4RRK1 b d - 2 1"

    castle = chess960.parseSan("O-O-O")
    check castle.isOk
    check castle.get.fromSquare == Square.F8
    check castle.get.toSquare == Square.D8
    check chess960.san(castle.get) == "O-O-O"
    chess960.push(castle.get)
    check chess960.shredderFen == "2kr3r/4pp2/8/8/8/8/8/4RRK1 w - - 3 2"

    # Chess960: the king starts on g1 and the rook on h1.
    let hopper = Board.fromFen(
      "Qr4k1/4pppp/8/8/8/8/8/R5KR w Hb - 0 1", chess960 = true).get
    let hop = hopper.parseSan("O-O")
    check hop.isOk
    check hop.get.fromSquare == Square.G1
    check hop.get.toSquare == Square.H1
    check hopper.san(hop.get) == "O-O"

    # Chess960 queenside castling with check.
    let checker = Board.fromFen(
      "4r3/3k4/8/8/8/8/q5PP/1R1KR3 w Q - 2 2", chess960 = true).get
    let queenside = checker.parseSan("O-O-O+")
    check queenside.isOk
    check queenside.get == uciMove("d1b1")
    check checker.san(queenside.get) == "O-O-O+"

  test "parse":
    # Ambiguous moves are rejected.
    let ambiguous = Board.fromFen(
      "8/8/1n6/3R1P2/1n6/2k2K2/3p4/r6r b - - 0 82").get
    check ambiguous.parseSan("Rf1").isErr
    check ambiguous.parseSan("Nd5").isErr

    # Whitespace is not stripped.
    let whitespace = Board.fromFen(
      "rnbqk2r/ppppppbp/5np1/8/8/5NP1/PPPPPPBP/RNBQK2R w KQkq - 2 4").get
    check whitespace.parseSan("O-O\n").isErr
    check whitespace.parseSan("Nc3\n").isErr

    # Pawn captures require the from-file.
    let pawnCapture = Board.fromFen(
      "2rq1rk1/pb2bppp/1p2p3/n1ppPn2/2PP4/PP3N2/1B1NQPPP/RB3RK1 b - - 4 13").get
    check pawnCapture.parseSan("c4").isErr
    let enPassant = Board.fromFen("4k3/8/8/4Pp2/8/8/8/4K3 w - f6 0 2").get
    check enPassant.parseSan("f6").isErr

    # Null moves.
    for notation in ["--", "Z0", "0000", "@@@@"]:
      let move = initBoard().parseSan(notation)
      check move.isOk
      check move.get.isNull

  test "push":
    var board = initBoard()
    let move = board.pushSan("e2e4")
    check move.isOk
    check move.get == uciMove("e2e4")
    check board.moveStack.len == 1
    check board.fen ==
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"

    # Invalid notation leaves the board unchanged.
    let before = board
    check board.pushSan("Nc6\n").isErr
    check board.fen == before.fen
    check board.moveStack.len == 1

    check board.pushSan("Nc6").isOk
    check board.pushSan("--").isOk
    check board.moveStack.len == 3

    # Promotion with check.
    var promotion = Board.fromFen("8/8/8/3R1P2/8/2k2K2/3p4/r7 b - - 0 82").get
    check promotion.pushSan("d1=Q+").isOk
    check promotion.fen == "8/8/8/3R1P2/8/2k2K2/8/r2q4 w - - 0 83"

  test "variation":
    let start = initBoard()
    let moves = ["e2e4", "e7e5", "g1f3"].mapIt(uciMove(it))
    let opening = start.variationSan(moves)
    check opening.isOk
    check opening.get == "1. e4 e5 2. Nf3"
    check start.fen == startingFen

    const fen = "rn1qr1k1/1p2bppp/p3p3/3pP3/P2P1B2/2RB1Q1P/1P3PP1/R5K1 w - - 0 19"
    var board = Board.fromFen(fen).get
    const variation = [
      "d3h7", "g8h7", "f3h5", "h7g8", "c3g3", "e7f8", "f4g5", "e8e7",
      "g5f6", "b8d7", "h5h6", "d7f6", "e5f6", "g7g6", "f6e7", "f8e7",
    ]
    let white = board.variationSan(variation.mapIt(uciMove(it)))
    check white.isOk
    check white.get ==
      "19. Bxh7+ Kxh7 20. Qh5+ Kg8 21. Rg3 Bf8 22. Bg5 Re7 23. Bf6 Nd7 " &
      "24. Qh6 Nxf6 25. exf6 g6 26. fxe7 Bxe7"
    check board.fen == fen

    board.push(uciMove(variation[0]))
    let black = board.variationSan(variation[1..^1].mapIt(uciMove(it)))
    check black.isOk
    check black.get ==
      "19... Kxh7 20. Qh5+ Kg8 21. Rg3 Bf8 22. Bg5 Re7 23. Bf6 Nd7 " &
      "24. Qh6 Nxf6 25. exf6 g6 26. fxe7 Bxe7"

    let illegal = board.variationSan(
      ["g8h7", "f3h6", "h7g8"].mapIt(uciMove(it)))
    check illegal.isErr
    check "illegal move" in illegal.error.toLowerAscii
    check "f3h6" in illegal.error
