## Engine scores, win/draw/loss statistics and Stockfish WDL models.

import std/[hashes, math, options]
import ../piece
export piece, options

type
  WdlModel* {.pure.} = enum
    ## The model used to convert centi-pawn scores to win/draw/loss statistics.
    wdlSf
      ## The model used by the latest Stockfish (currently `wdlSf19`).
    wdlSf19
    wdlSf18
    wdlSf171
    wdlSf17
    wdlSf161
    wdlSf16
    wdlSf151
    wdlSf15
    wdlSf14
    wdlSf12
    wdlLichess
      ## The win-rate model used by Lichess.

  ScoreKind* {.pure.} = enum
    ## The kind of an engine score.
    skCp
    skMate
    skMateGiven

  Score* = object
    ## An evaluation of a position.
    ##
    ## Scores can be centi-pawn scores (`Cp`), mate scores (`Mate`) or
    ## `MateGiven`. A positive value indicates an advantage for the side to
    ## move.
    case kind*: ScoreKind
    of skCp:
      cp*: int
        ## The score in centi-pawns.
    of skMate:
      moves*: int
        ## The number of moves to mate. Positive if the side to move is
        ## delivering mate, negative if it is getting mated. Zero means the
        ## side to move is already checkmated.
    of skMateGiven:
      discard

  PovScore* = object
    ## A relative score and the point of view.
    relative*: Score
      ## The score from the point of view of the side to move.
    turn*: Color
      ## The side to move.

  Wdl* = object
    ## Win/draw/loss statistics.
    wins*: int
    draws*: int
    losses*: int

  PovWdl* = object
    ## Relative win/draw/loss statistics and the point of view.
    relative*: Wdl
    turn*: Color

func Cp*(cp: int): Score =
  ## Creates a centi-pawn score.
  Score(kind: skCp, cp: cp)

func Mate*(moves: int): Score =
  ## Creates a mate score.
  ##
  ## A positive value means the side to move delivers mate, a negative value
  ## means it is getting mated, and zero means it is already checkmated.
  Score(kind: skMate, moves: moves)

const MateGiven* = Score(kind: skMateGiven)
  ## A winning mate score, equivalent to `-Mate(0)`.

func score*(score: Score, mateScore = none(int)): Option[int]
func mate*(score: Score): Option[int]

func scoreTuple(score: Score): tuple[
    mateGiven: bool, matePositive: bool, mateNone: bool,
    negMate: int, cp: int] =
  let mate = score.mate
  result.mateGiven = score.kind == skMateGiven
  result.matePositive = mate.isSome and mate.get > 0
  result.mateNone = mate.isNone
  result.negMate = -(mate.get(0))
  result.cp = score.score.get(0)

func `==`*(a, b: Score): bool =
  scoreTuple(a) == scoreTuple(b)

func hash*(score: Score): Hash =
  let parts = scoreTuple(score)
  result = hash(parts.mateGiven)
  result = result !& hash(parts.matePositive)
  result = result !& hash(parts.mateNone)
  result = result !& hash(parts.negMate)
  result = result !& hash(parts.cp)
  result = !$result

func cmp*(a, b: Score): int =
  let
    x = scoreTuple(a)
    y = scoreTuple(b)
  result = cmp(x.mateGiven, y.mateGiven)
  if result != 0: return
  result = cmp(x.matePositive, y.matePositive)
  if result != 0: return
  result = cmp(x.mateNone, y.mateNone)
  if result != 0: return
  result = cmp(x.negMate, y.negMate)
  if result != 0: return
  result = cmp(x.cp, y.cp)

func `<`*(a, b: Score): bool = cmp(a, b) < 0
func `<=`*(a, b: Score): bool = cmp(a, b) <= 0

func score*(score: Score, mateScore: Option[int]): Option[int] =
  ## Gets the centi-pawn score, or `none` for mate scores.
  ##
  ## If `mateScore` is provided, mate scores are converted to a large
  ## centi-pawn value.
  case score.kind
  of skCp:
    some(score.cp)
  of skMate:
    if mateScore.isNone:
      none(int)
    elif score.moves > 0:
      some(mateScore.get - score.moves)
    else:
      some(-mateScore.get - score.moves)
  of skMateGiven:
    mateScore

func mate*(score: Score): Option[int] =
  ## Gets the number of moves to mate, or `none` for centi-pawn scores.
  case score.kind
  of skCp:
    none(int)
  of skMate:
    some(score.moves)
  of skMateGiven:
    some(0)

func isMate*(score: Score): bool =
  ## Tests if this is a mate score.
  score.mate.isSome

func `-`*(score: Score): Score =
  ## Negates a score to change the point of view.
  case score.kind
  of skCp:
    Cp(-score.cp)
  of skMate:
    if score.moves == 0: MateGiven else: Mate(-score.moves)
  of skMateGiven:
    Mate(0)

func `+`*(score: Score): Score = score

func abs*(score: Score): Score =
  case score.kind
  of skCp:
    Cp(abs(score.cp))
  of skMate:
    if score.moves == 0: MateGiven else: Mate(abs(score.moves))
  of skMateGiven:
    MateGiven

func `$`*(score: Score): string =
  case score.kind
  of skCp:
    if score.cp > 0: "+" & $score.cp else: $score.cp
  of skMate:
    if score.moves > 0: "#+" & $score.moves else: "#-" & $abs(score.moves)
  of skMateGiven:
    "#+0"

func initWdl*(wins, draws, losses: int): Wdl =
  ## Creates win/draw/loss statistics.
  Wdl(wins: wins, draws: draws, losses: losses)

func total*(wdl: Wdl): int =
  ## Gets the total number of games.
  wdl.wins + wdl.draws + wdl.losses

func winningChance*(wdl: Wdl): float =
  ## Gets the relative frequency of wins.
  wdl.wins / wdl.total

func drawingChance*(wdl: Wdl): float =
  ## Gets the relative frequency of draws.
  wdl.draws / wdl.total

func losingChance*(wdl: Wdl): float =
  ## Gets the relative frequency of losses.
  wdl.losses / wdl.total

func expectation*(wdl: Wdl): float =
  ## Gets the expectation value, where a win is 1, a draw is 0.5 and a loss
  ## is 0.
  (wdl.wins.float + 0.5 * wdl.draws.float) / wdl.total.float

func isZero*(wdl: Wdl): bool =
  ## Tests if all three fields are zero.
  wdl.total == 0

func `+`*(wdl: Wdl): Wdl = wdl

func `-`*(wdl: Wdl): Wdl =
  Wdl(wins: wdl.losses, draws: wdl.draws, losses: wdl.wins)

func `==`*(a, b: Wdl): bool =
  a.wins == b.wins and a.draws == b.draws and a.losses == b.losses

func hash*(wdl: Wdl): Hash =
  result = hash(wdl.wins)
  result = result !& hash(wdl.draws)
  result = result !& hash(wdl.losses)
  result = !$result

func `$`*(wdl: Wdl): string =
  "Wdl(wins=" & $wdl.wins & ", draws=" & $wdl.draws & ", losses=" &
    $wdl.losses & ")"

func pov*(value: PovWdl, color: Color): Wdl =
  if value.turn == color: value.relative else: -value.relative

func white*(value: PovWdl): Wdl =
  value.pov(Color.White)

func black*(value: PovWdl): Wdl =
  value.pov(Color.Black)

func isZero*(value: PovWdl): bool =
  value.relative.isZero

func `==`*(a, b: PovWdl): bool =
  a.relative == b.relative and a.turn == b.turn

func hash*(pov: PovWdl): Hash =
  result = hash(pov.relative)
  result = result !& hash(pov.turn)
  result = !$result

func `$`*(pov: PovWdl): string =
  "PovWdl(" & $pov.relative & ", " &
    (if pov.turn == Color.White: "WHITE" else: "BLACK") & ")"

func pov*(value: PovScore, color: Color): Score =
  if value.turn == color: value.relative else: -value.relative

func white*(value: PovScore): Score =
  value.pov(Color.White)

func black*(value: PovScore): Score =
  value.pov(Color.Black)

func isMate*(value: PovScore): bool =
  value.relative.isMate

func `==`*(a, b: PovScore): bool =
  a.pov(Color.White) == b.pov(Color.White)

func hash*(pov: PovScore): Hash =
  hash(pov.pov(Color.White))

func `$`*(pov: PovScore): string =
  "PovScore(" & $pov.relative & ", " &
    (if pov.turn == Color.White: "WHITE" else: "BLACK") & ")"

func floorDiv(a, b: int): int =
  result = a div b
  if (a mod b != 0) and ((a < 0) != (b < 0)):
    dec result

func pythonRound(value: float): int =
  let floorValue = floor(value)
  let fraction = value - floorValue
  if fraction < 0.5:
    int(floorValue)
  elif fraction > 0.5:
    int(floorValue) + 1
  else:
    let lower = int(floorValue)
    if (lower and 1) == 0: lower else: lower + 1

func sfMaterialWins(cp, material: int, coefficientsA,
                    coefficientsB: array[4, float]): int =
  let m = min(78, max(17, material)).float / 58.0
  let a = (((coefficientsA[0] * m + coefficientsA[1]) * m +
    coefficientsA[2]) * m) + coefficientsA[3]
  let b = (((coefficientsB[0] * m + coefficientsB[1]) * m +
    coefficientsB[2]) * m) + coefficientsB[3]
  let x = cp.float * a / 100.0
  let exponent = (a - x) / b
  if exponent > 700.0:
    return 0
  int(0.5 + 1000.0 / (1.0 + exp(exponent)))

func sf19Wins(cp, material: int): int =
  sfMaterialWins(cp, material,
    [-142.72052667, 372.35176398, -340.71073572, 415.23490212],
    [5.93832785, 15.61267078, -30.57816876, 69.63866711])

func sf18Wins(cp, material: int): int =
  sfMaterialWins(cp, material,
    [-72.32565836, 185.93832038, -144.58862193, 416.44950446],
    [83.86794042, -136.06112997, 69.98820887, 47.62901433])

func sf171Wins(cp, material: int): int =
  sfMaterialWins(cp, material,
    [-13.50030198, 40.92780883, -36.82753545, 386.83004070],
    [96.53354896, -165.79058388, 90.89679019, 49.29561889])

func sf17Wins(cp, material: int): int =
  sfMaterialWins(cp, material,
    [-37.45051876, 121.19101539, -132.78783573, 420.70576692],
    [90.26261072, -137.26549898, 71.10130540, 51.35259597])

func sf161Wins(cp, ply: int): int =
  const normalizeToPawnValue = 356.0
  let m = min(120.0, max(8.0, (floorDiv(ply, 2) + 1).float)) / 32.0
  let a = (((-1.06249702 * m + 7.42016937) * m + 0.89425629) * m) +
    348.60356174
  let b = (((-5.33122190 * m + 39.57831533) * m + -90.84473771) * m) +
    123.40620748
  let x = min(4000.0,
    max(cp.float * normalizeToPawnValue / 100.0, -4000.0))
  int(0.5 + 1000.0 / (1.0 + exp((a - x) / b)))

func sf16Wins(cp, ply: int): int =
  const normalizeToPawnValue = 328.0
  let m = min(240.0, max(ply.float, 0.0)) / 64.0
  let a = (((0.38036525 * m + -2.82015070) * m + 23.17882135) * m) +
    307.36768407
  let b = (((-2.29434733 * m + 13.27689788) * m + -14.26828904) * m) +
    63.45318330
  let x = min(4000.0,
    max(cp.float * normalizeToPawnValue / 100.0, -4000.0))
  int(0.5 + 1000.0 / (1.0 + exp((a - x) / b)))

func sf151Wins(cp, ply: int): int =
  const normalizeToPawnValue = 361.0
  let m = min(240.0, max(ply.float, 0.0)) / 64.0
  let a = (((-0.58270499 * m + 2.68512549) * m + 15.24638015) * m) +
    344.49745382
  let b = (((-2.65734562 * m + 15.96509799) * m + -20.69040836) * m) +
    73.61029937
  let x = min(4000.0,
    max(cp.float * normalizeToPawnValue / 100.0, -4000.0))
  int(0.5 + 1000.0 / (1.0 + exp((a - x) / b)))

func sf15Wins(cp, ply: int): int =
  let m = min(240.0, max(ply.float, 0.0)) / 64.0
  let a = (((-1.17202460e-1 * m + 5.94729104e-1) * m + 1.12065546e1) * m) +
    1.22606222e2
  let b = (((-1.79066759 * m + 11.30759193) * m + -17.43677612) * m) +
    36.47147479
  let x = min(2000.0, max(cp.float, -2000.0))
  int(0.5 + 1000.0 / (1.0 + exp((a - x) / b)))

func sf14Wins(cp, ply: int): int =
  let m = min(240.0, max(ply.float, 0.0)) / 64.0
  let a = (((-3.68389304 * m + 30.07065921) * m + -60.52878723) * m) +
    149.53378557
  let b = (((-2.01818570 * m + 15.85685038) * m + -29.83452023) * m) +
    47.59078827
  let x = min(2000.0, max(cp.float, -2000.0))
  int(0.5 + 1000.0 / (1.0 + exp((a - x) / b)))

func sf12Wins(cp, ply: int): int =
  let m = min(240.0, max(ply.float, 0.0)) / 64.0
  let a = (((-8.24404295 * m + 64.23892342) * m + -95.73056462) * m) +
    153.86478679
  let b = (((-3.37154371 * m + 28.44489198) * m + -56.67657741) * m) +
    72.05858751
  let x = min(1000.0, max(cp.float, -1000.0))
  int(0.5 + 1000.0 / (1.0 + exp((a - x) / b)))

func lichessRawWins(cp: int): int =
  pythonRound(1000.0 / (1.0 + exp(-0.00368208 * cp.float)))

func wdl*(score: Score, model = wdlSf, ply = 30, material = 58): Wdl =
  ## Gets win/draw/loss statistics for this score.
  case score.kind
  of skCp:
    var wins, losses: int
    case model
    of wdlLichess:
      wins = lichessRawWins(max(-1000, min(score.cp, 1000)))
      losses = 1000 - wins
    of wdlSf12:
      wins = sf12Wins(score.cp, ply)
      losses = sf12Wins(-score.cp, ply)
    of wdlSf14:
      wins = sf14Wins(score.cp, ply)
      losses = sf14Wins(-score.cp, ply)
    of wdlSf15:
      wins = sf15Wins(score.cp, ply)
      losses = sf15Wins(-score.cp, ply)
    of wdlSf151:
      wins = sf151Wins(score.cp, ply)
      losses = sf151Wins(-score.cp, ply)
    of wdlSf16:
      wins = sf16Wins(score.cp, ply)
      losses = sf16Wins(-score.cp, ply)
    of wdlSf161:
      wins = sf161Wins(score.cp, ply)
      losses = sf161Wins(-score.cp, ply)
    of wdlSf17:
      wins = sf17Wins(score.cp, material)
      losses = sf17Wins(-score.cp, material)
    of wdlSf171:
      wins = sf171Wins(score.cp, material)
      losses = sf171Wins(-score.cp, material)
    of wdlSf18:
      wins = sf18Wins(score.cp, material)
      losses = sf18Wins(-score.cp, material)
    of wdlSf, wdlSf19:
      wins = sf19Wins(score.cp, material)
      losses = sf19Wins(-score.cp, material)
    Wdl(wins: wins, draws: 1000 - wins - losses, losses: losses)
  of skMate:
    if model == wdlLichess:
      let cp = (21 - min(10, abs(score.moves))) * 100
      let wins = lichessRawWins(cp)
      if score.moves > 0:
        Wdl(wins: wins, draws: 0, losses: 1000 - wins)
      else:
        Wdl(wins: 1000 - wins, draws: 0, losses: wins)
    elif score.moves > 0:
      Wdl(wins: 1000, draws: 0, losses: 0)
    else:
      Wdl(wins: 0, draws: 0, losses: 1000)
  of skMateGiven:
    Wdl(wins: 1000, draws: 0, losses: 0)

func wdl*(pov: PovScore, model = wdlSf, ply = 30,
          material = 58): PovWdl =
  ## Gets win/draw/loss statistics for this score.
  PovWdl(relative: pov.relative.wdl(model, ply, material), turn: pov.turn)
