import std/[options, unittest]
import nimblechess/engine

suite "Engine info":
  test "selectors and keys":
    check infoAll == {ifBasic, ifScore, ifPv, ifRefutation, ifCurrline}
    check infoNone == Info({})
    check $ikScore == "score"
    check $ikCurrmovenumber == "currmovenumber"
    check $ikMovesleft == "movesleft"

  test "information dictionary":
    var info = initInfoDict()
    check info.len == 0

    info[ikDepth] = infoValue(7)
    info[ikSeldepth] = infoValue(8)
    info[ikTime] = infoValue(0.25)
    info[ikString] = infoValue("searching")
    info[ikPv] = infoValue(@[Move.fromUci("e2e4").get])
    info[ikScore] = infoValue(PovScore(relative: Mate(3),
      turn: Color.White))
    info[ikWdl] = infoValue(PovWdl(relative: initWdl(5, 4, 1),
      turn: Color.White))
    info[ikLowerbound] = infoValue(true)

    check info[ikDepth].integer == 7
    check info[ikSeldepth].integer == 8
    check info[ikTime].decimal == 0.25
    check info[ikString].text == "searching"
    check info[ikPv].pv == @[Move.fromUci("e2e4").get]
    check info[ikScore].score == PovScore(relative: Mate(3),
      turn: Color.White)
    check info[ikWdl].wdl.relative == initWdl(5, 4, 1)
    check info[ikLowerbound].flag
    check ikScore in info
    check getInfo(info, ikScore).isSome
    check getInfo(info, ikNodes).isNone

  test "merging information":
    var aggregated = initInfoDict()
    var first = initInfoDict()
    first[ikScore] = infoValue(PovScore(relative: Cp(30),
      turn: Color.White))
    first[ikLowerbound] = infoValue(true)
    mergeInfo(aggregated, first)
    check aggregated[ikLowerbound].flag

    var extra = initInfoDict()
    extra[ikDepth] = infoValue(5)
    mergeInfo(aggregated, extra)
    check aggregated[ikLowerbound].flag
    check aggregated[ikDepth].integer == 5

    var replacement = initInfoDict()
    replacement[ikScore] = infoValue(PovScore(relative: Cp(25),
      turn: Color.White))
    mergeInfo(aggregated, replacement)
    check ikLowerbound notin aggregated
    check ikUpperbound notin aggregated
    check aggregated[ikScore].score.relative == Cp(25)

  test "play results":
    let empty = initPlayResult()
    check empty.move.isNone
    check empty.ponder.isNone
    check empty.info.len == 0
    check not empty.drawOffered
    check not empty.resigned

    let move = Move.fromUci("e2e4").get
    let ponder = Move.fromUci("e7e5").get
    let result = initPlayResult(move = some(move), ponder = some(ponder),
      drawOffered = true)
    check result.move == some(move)
    check result.ponder == some(ponder)
    check result.drawOffered
    check not result.resigned

  test "best moves and opponents":
    let move = Move.fromUci("d2d4").get
    let best = initBestMove(move = some(move))
    check best.move == some(move)
    check best.ponder.isNone

    let opponent = initOpponent(name = some("Eliza"),
      title = some("GM"), rating = some(3500), isEngine = some(true))
    check opponent.name == some("Eliza")
    check opponent.title == some("GM")
    check opponent.rating == some(3500)
    check opponent.isEngine == some(true)
