import std/[options, unittest]
import nimblechess/engine

suite "Score":
  test "ordering":
    let order = [
      Mate(0), Mate(-1), Mate(-99), Cp(-123), Cp(-50), Cp(0), Cp(30),
      Cp(800), Mate(77), Mate(1), MateGiven,
    ]

    for i, a in order:
      for j, b in order:
        check (i < j) == (a < b)
        check (i == j) == (a == b)
        check (i <= j) == (a <= b)
        check (i != j) == (a != b)
        check (i > j) == (a > b)
        check (i >= j) == (a >= b)
        check (i < j) ==
          (a.score(mateScore = some(100000)).get <
            b.score(mateScore = some(100000)).get)

        for model in [
          wdlSf12, wdlSf14, wdlSf15, wdlSf151, wdlSf16, wdlSf161,
          wdlSf17, wdlSf171, wdlSf18, wdlSf19,
        ]:
          check not (i < j) or
            a.wdl(model).expectation <= b.wdl(model).expectation
          check not (i < j) or
            a.wdl(model).winningChance <= b.wdl(model).winningChance
          check not (i < j) or
            a.wdl(model).losingChance >= b.wdl(model).losingChance

  test "negation":
    check -Cp(20) == Cp(-20)
    check -Mate(4) == Mate(-4)
    check -Mate(0) == MateGiven
    check -MateGiven == Mate(0)
    check +Cp(20) == Cp(20)
    check abs(Cp(-20)) == Cp(20)
    check abs(Mate(-4)) == Mate(4)
    check abs(Mate(0)) == MateGiven
    check abs(MateGiven) == MateGiven

  test "score, mate and formatting":
    check Cp(-300).score.get == -300
    check Mate(5).score.isNone
    check Mate(5).score(mateScore = some(100000)).get == 99995
    check Mate(-7).score(mateScore = some(100000)).get == -99993
    check Cp(-300).mate.isNone
    check Mate(5).mate.get == 5
    check MateGiven.mate.get == 0
    check MateGiven.score(mateScore = some(100000)).get == 100000

    check $Cp(20) == "+20"
    check $Cp(-20) == "-20"
    check $Cp(0) == "0"
    check $Mate(3) == "#+3"
    check $Mate(-3) == "#-3"
    check $Mate(0) == "#-0"
    check $MateGiven == "#+0"

  test "win/draw/loss basics":
    check MateGiven.wdl.expectation == 1.0
    check Mate(0).wdl.expectation == 0.0
    check Cp(0).wdl.expectation == 0.5

    for cp in countup(-1050, 1100, 50):
      let wdl = Cp(cp).wdl
      check not wdl.isZero
      check abs(wdl.winningChance + wdl.drawingChance +
        wdl.losingChance - 1.0) < 1e-9

    check Wdl(wins: 0, draws: 0, losses: 0).isZero
    check not Wdl(wins: 1, draws: 0, losses: 0).isZero

  test "WDL models":
    check Cp(131).wdl(wdlSf12, ply = 25) == initWdl(524, 467, 9)
    check Cp(146).wdl(wdlSf14, ply = 25) == initWdl(601, 398, 1)
    check Cp(40).wdl(wdlSf15, ply = 25) == initWdl(58, 937, 5)
    check Cp(100).wdl(wdlSf151, ply = 64) == initWdl(497, 503, 0)
    check Cp(-52).wdl(wdlSf16, ply = 63) == initWdl(0, 932, 68)
    check Cp(51).wdl(wdlSf161, ply = 158) == initWdl(36, 964, 0)

    # Odd ply uses integer division, like Stockfish.
    check Cp(80).wdl(wdlSf161, ply = 41) == initWdl(300, 700, 0)

    # Since Stockfish 17, the model depends on material instead of ply.
    check Cp(19).wdl(wdlSf19, material = 78) == initWdl(38, 953, 9)
    check Cp(-56).wdl(wdlSf19, material = 77) == initWdl(2, 854, 144)
    check Cp(103).wdl(wdlSf19, material = 66) == initWdl(535, 465, 0)
    check Cp(103).wdl(wdlSf18, material = 66) == initWdl(539, 461, 0)
    check Cp(103).wdl(wdlSf171, material = 66) == initWdl(535, 465, 0)
    check Cp(103).wdl(wdlSf17, material = 66) == initWdl(532, 468, 0)
    check Cp(100).wdl == Cp(100).wdl(wdlSf19, material = 58)

    # Extreme scores must not overflow.
    for model in [wdlSf17, wdlSf171, wdlSf18, wdlSf19]:
      check Cp(-20000).wdl(model, material = 3) == initWdl(0, 0, 1000)
      check Cp(20000).wdl(model, material = 100) == initWdl(1000, 0, 0)

  test "point of view":
    let pov = PovScore(relative: Cp(20), turn: Color.White)
    check pov.white == Cp(20)
    check pov.black == Cp(-20)
    check pov.pov(Color.White) == Cp(20)
    check not pov.isMate

    let mate = PovScore(relative: Mate(2), turn: Color.Black)
    check mate.isMate
    check mate.white == Mate(-2)
    check mate.black == Mate(2)

    let wdl = PovWdl(relative: Cp(20).wdl, turn: Color.White)
    check wdl.white == Cp(20).wdl
    check wdl.black == -Cp(20).wdl
    check not wdl.isZero
