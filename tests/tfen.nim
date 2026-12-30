import std/[options, strutils, unittest]
import nimblechess

suite "FEN":
  test "position":
    let board = initBoard()
    check board.fen == startingFen
    check board.epd ==
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -"
    check board.shredderFen ==
      "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w HAha - 0 1"

  test "en passant modes":
    var board = initBoard()
    board.push(Move.fromUci("e2e4").get)
    check board.fen ==
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
    check board.fen(enPassant = EnPassantMode.Fen) ==
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1"
    check board.fen(enPassant = EnPassantMode.Xfen) ==
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"

    # The en passant capture is pseudo-legal, but illegal because it would
    # expose the king.
    let pinned = Board.fromFen(
      "rnbqk1nr/bb3p1p/1q2r3/2pPp3/3P4/7P/1PP1NpPP/R1BQKBNR w KQkq c6 0 1").get
    check pinned.hasPseudoLegalEnPassant
    check not pinned.hasLegalEnPassant
    check pinned.fen.split()[3] == "-"
    check pinned.fen(enPassant = EnPassantMode.Fen).split()[3] == "c6"
    check pinned.fen(enPassant = EnPassantMode.Xfen).split()[3] == "c6"
    check pinned.epd.split()[3] == "-"

  test "shredder":
    let xfen = Board.fromFen(
      "rn2k1r1/ppp1pp1p/3p2p1/5bn1/P7/2N2B2/1PPPPP2/2BNK1RR w Gkq - 4 11",
      chess960 = true).get
    check xfen.fen ==
      "rn2k1r1/ppp1pp1p/3p2p1/5bn1/P7/2N2B2/1PPPPP2/2BNK1RR w Gkq - 4 11"
    check xfen.shredderFen ==
      "rn2k1r1/ppp1pp1p/3p2p1/5bn1/P7/2N2B2/1PPPPP2/2BNK1RR w Gga - 4 11"

    # Chess960 position #284.
    var pos = Board.fromFen(
      "rkbqrbnn/pppppppp/8/8/8/8/PPPPPPPP/RKBQRBNN w - - 0 1",
      chess960 = true).get
    pos.castlingRights = pos.rooks
    check pos.fen.split()[2] == "KQkq"
    check pos.shredderFen.split()[2] == "EAea"

  test "promoted pieces":
    var board = Board.fromFen("4k3/8/8/8/8/8/8/4K3 w - - 0 1").get
    board.setPieceAt(Square.E4, Piece.fromSymbol("Q").get, promoted = true)

    check board.fen == "4k3/8/8/8/4Q3/8/8/4K3 w - - 0 1"
    check board.boardFen(promoted = true) == "4k3/8/8/8/4Q~3/8/8/4K3"
    check board.fen(promoted = true) ==
      "4k3/8/8/8/4Q~3/8/8/4K3 w - - 0 1"

    let reparsed = Board.fromFen(board.fen(promoted = true)).get
    check reparsed.pieceAt(Square.E4) == Piece.fromSymbol("Q")
    check (reparsed.promoted and bbSquares[Square.E4]) != bbEmpty

  test "oversized counters":
    check Board.fromFen("4k3/8/8/8/8/8/8/4K3 w - - 99999999999999999999 1").isErr
    check Board.fromFen("4k3/8/8/8/8/8/8/4K3 w - - 0 99999999999999999999").isErr

suite "UCI":
  test "format moves":
    let board = initBoard()
    check board.uci(Move.fromUci("e2e4").get) == "e2e4"
    check board.uci(Move.null) == "0000"
    check board.uci(Move.fromUci("e7e8q").get) == "e7e8q"

  test "castling notation":
    let standard = Board.fromFen(
      "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").get

    check standard.parseUci("e1g1").get.uci == "e1g1"
    check standard.parseUci("e1h1").get.uci == "e1g1"
    check standard.parseUci("e1c1").get.uci == "e1c1"
    check standard.parseUci("e1a1").get.uci == "e1c1"

    let kingside = standard.parseUci("e1h1").get
    check standard.uci(kingside) == "e1g1"
    check standard.uci(kingside, chess960 = true) == "e1h1"

    let queenside = standard.parseUci("e1a1").get
    check standard.uci(queenside) == "e1c1"
    check standard.uci(queenside, chess960 = true) == "e1a1"

    let chess960 = Board.fromFen(
      "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", chess960 = true).get

    check chess960.parseUci("e1g1").get.uci == "e1h1"
    check chess960.parseUci("e1h1").get.uci == "e1h1"
    check chess960.uci(chess960.parseUci("e1h1").get) == "e1h1"
    check chess960.uci(chess960.parseUci("e1h1").get, chess960 = false) == "e1g1"

  test "parse and push":
    var board = initBoard()

    check board.parseUci("e2e5").isErr
    check board.parseUci("e2e4x").isErr
    check board.parseUci("P@e4").isErr
    check board.parseUci("0000").get.isNull

    let move = board.pushUci("e2e4")
    check move.isOk
    check move.get == Move.fromUci("e2e4").get
    check board.moveStack.len == 1
    check board.fen ==
      "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"

    # Failed pushes leave the board unchanged.
    let before = board
    check board.pushUci("e7e5x").isErr
    check board.fen == before.fen
    check board.moveStack.len == 1

    check board.pushUci("e7e5").isOk
    check board.moveStack.len == 2

  test "promotion":
    let board = Board.fromFen("7k/4P3/8/8/8/8/8/4K3 w - - 0 1").get
    check board.parseUci("e7e8q").get.uci == "e7e8q"
    check board.parseUci("e7e8").isErr
