## A chess library with the rules of standard chess, and FEN, SAN and EPD.
##
## Start with `initBoard` or `Board.fromFen`, and make moves with `push`,
## `pushSan` or `pushUci`:
##
## ```nim
## import std/syncio
## import nimblechess
##
## var board = initBoard()
## for san in ["e4", "e5", "Nf3"]:
##   case board.pushSan(san)
##   of Ok(move): echo move.uci
##   of Err(message): echo message
## echo board.fen
## ```

import std/[options, result]
import ./nimblechess/[piece, bitboard, move, status, outcome, zobrist,
  baseboard, board, fen, notation, epd, packed]

# This exports names instead of modules. The name of an exported module cannot
# be used for a variable at the top level of a program, and ours are `board`,
# `move` and so on.
#
# A function needs no entry if it takes a type from its own module, because
# Nimony always finds it. Everything else that is public belongs here.

export Option, some, none
export Result, Ok, Err, ok, err, `?`

export Color, PieceType, Piece
export Square, FileIndex, RankIndex, Bitboard
export Move
export Status, Termination, Outcome
export ZobristKeys, zobristKeys
export BaseBoard, initBaseBoard, startingBoardFen
export Board, CastlingRight, allCastlingRights, initBoard

# Notation
export startingFen, EnPassantMode, epSquare, fromFen, fen.fen, fen.epd
export parseUci, pushUci, san, lan, parseSan, pushSan, variationSan
export EpdValue, EpdEmpty, EpdText, EpdInteger, EpdDecimal, EpdMoves
export EpdOperations, epdValue, value, fromEpd, epd.epd
export pack, fromPacked

# Bitboards
export squaresMirrored
export bbEmpty, bbAll, bbSquares, bbLightSquares, bbDarkSquares
export bbFiles, bbRanks, bbBackranks, bbCorners, bbCenter
export bbKnightAttacks, bbKingAttacks, bbPawnAttacks
export bbFileA, bbFileB, bbFileC, bbFileD, bbFileE, bbFileF, bbFileG, bbFileH
export bbRank1, bbRank2, bbRank3, bbRank4, bbRank5, bbRank6, bbRank7, bbRank8
export bbA1, bbB1, bbC1, bbD1, bbE1, bbF1, bbG1, bbH1
export bbA2, bbB2, bbC2, bbD2, bbE2, bbF2, bbG2, bbH2
export bbA3, bbB3, bbC3, bbD3, bbE3, bbF3, bbG3, bbH3
export bbA4, bbB4, bbC4, bbD4, bbE4, bbF4, bbG4, bbH4
export bbA5, bbB5, bbC5, bbD5, bbE5, bbF5, bbG5, bbH5
export bbA6, bbB6, bbC6, bbD6, bbE6, bbF6, bbG6, bbH6
export bbA7, bbB7, bbC7, bbD7, bbE7, bbF7, bbG7, bbH7
export bbA8, bbB8, bbC8, bbD8, bbE8, bbF8, bbG8, bbH8

# These can be passed to `transform`.
export flipVertical, flipHorizontal, flipDiagonal, flipAntiDiagonal
export rotate90, rotate180, rotate270
export shiftUp, shift2Up, shiftDown, shift2Down
export shiftLeft, shift2Left, shiftRight, shift2Right
export shiftUpLeft, shiftUpRight, shiftDownLeft, shiftDownRight
