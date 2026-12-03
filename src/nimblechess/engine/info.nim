## Information sent by a chess engine and command results.

import std/[options, strutils, tables]
import ./score
import ../move
export options, tables, score, move

type
  InfoFlag* {.pure.} = enum
    ## Selects which information to parse from engine output.
    ifBasic
    ifScore
    ifPv
    ifRefutation
    ifCurrline

  Info* = set[InfoFlag]
    ## A selection of information to parse from engine output.

  InfoKey* {.pure.} = enum
    ## A key in an information dictionary.
    ikScore
    ikPv
    ikDepth
    ikSeldepth
    ikTime
    ikNodes
    ikNps
    ikTbhits
    ikMultipv
    ikCurrmove
    ikCurrmovenumber
    ikHashfull
    ikCpuload
    ikRefutation
    ikCurrline
    ikEbf
    ikWdl
    ikString
    ikLowerbound
    ikUpperbound
    ikMovesleft

  InfoValueKind* {.pure.} = enum
    ## The kind of an information value.
    ivScore
    ivPv
    ivInt
    ivFloat
    ivString
    ivMove
    ivWdl
    ivRefutation
    ivCurrline
    ivBool

  InfoValue* = object
    ## A single value in an information dictionary.
    case kind*: InfoValueKind
    of ivScore:
      score*: PovScore
    of ivPv:
      pv*: seq[Move]
    of ivInt:
      integer*: int
    of ivFloat:
      decimal*: float
    of ivString:
      text*: string
    of ivMove:
      move*: Move
    of ivWdl:
      wdl*: PovWdl
    of ivRefutation:
      refutation*: OrderedTable[Move, seq[Move]]
    of ivCurrline:
      currline*: OrderedTable[int, seq[Move]]
    of ivBool:
      flag*: bool

  InfoDict* = OrderedTable[InfoKey, InfoValue]
    ## Aggregated information sent by an engine.

  PlayResult* = object
    ## The result of a play command.
    move*: Option[Move]
      ## The best move according to the engine, if any.
    ponder*: Option[Move]
      ## The response the engine expects after `move`, if any.
    info*: InfoDict
      ## Extra information sent by the engine.
    drawOffered*: bool
      ## Whether the engine offered a draw before moving.
    resigned*: bool
      ## Whether the engine resigned.

  BestMove* = object
    ## The result of an analysis command.
    move*: Option[Move]
      ## The best move according to the engine, if any.
    ponder*: Option[Move]
      ## The response the engine expects after `move`, if any.

  Opponent* = object
    ## Information about an engine's opponent.
    name*: Option[string]
    title*: Option[string]
    rating*: Option[int]
    isEngine*: Option[bool]

const
  infoNone*: Info = {}
  infoBasic*: Info = {ifBasic}
  infoScore*: Info = {ifScore}
  infoPv*: Info = {ifPv}
  infoRefutation*: Info = {ifRefutation}
  infoCurrline*: Info = {ifCurrline}
  infoAll*: Info = {ifBasic, ifScore, ifPv, ifRefutation, ifCurrline}

func `$`*(key: InfoKey): string =
  case key
  of ikScore: "score"
  of ikPv: "pv"
  of ikDepth: "depth"
  of ikSeldepth: "seldepth"
  of ikTime: "time"
  of ikNodes: "nodes"
  of ikNps: "nps"
  of ikTbhits: "tbhits"
  of ikMultipv: "multipv"
  of ikCurrmove: "currmove"
  of ikCurrmovenumber: "currmovenumber"
  of ikHashfull: "hashfull"
  of ikCpuload: "cpuload"
  of ikRefutation: "refutation"
  of ikCurrline: "currline"
  of ikEbf: "ebf"
  of ikWdl: "wdl"
  of ikString: "string"
  of ikLowerbound: "lowerbound"
  of ikUpperbound: "upperbound"
  of ikMovesleft: "movesleft"

func initInfoDict*(): InfoDict =
  ## Creates an empty information dictionary.
  initOrderedTable[InfoKey, InfoValue]()

func getInfo*(info: InfoDict, key: InfoKey): Option[InfoValue] =
  ## Gets an information value if it is present.
  if info.contains(key): some(info[key]) else: none(InfoValue)

func mergeInfo*(aggregated: var InfoDict, info: InfoDict) =
  ## Merges information, clearing score-bound flags when a new score arrives.
  if info.contains(ikScore):
    aggregated.del(ikLowerbound)
    aggregated.del(ikUpperbound)
  for key, value in info:
    aggregated[key] = value

func infoValue*(score: PovScore): InfoValue =
  InfoValue(kind: ivScore, score: score)

func infoValue*(pv: seq[Move]): InfoValue =
  InfoValue(kind: ivPv, pv: pv)

func infoValue*(number: int): InfoValue =
  InfoValue(kind: ivInt, integer: number)

func infoValue*(number: float): InfoValue =
  InfoValue(kind: ivFloat, decimal: number)

func infoValue*(text: string): InfoValue =
  InfoValue(kind: ivString, text: text)

func infoValue*(move: Move): InfoValue =
  InfoValue(kind: ivMove, move: move)

func infoValue*(wdl: PovWdl): InfoValue =
  InfoValue(kind: ivWdl, wdl: wdl)

func infoValue*(flag: bool): InfoValue =
  InfoValue(kind: ivBool, flag: flag)

func refutationValue*(refutation: OrderedTable[Move, seq[Move]]): InfoValue =
  InfoValue(kind: ivRefutation, refutation: refutation)

func currlineValue*(currline: OrderedTable[int, seq[Move]]): InfoValue =
  InfoValue(kind: ivCurrline, currline: currline)

func `$`*(value: InfoValue): string =
  case value.kind
  of ivScore: $value.score
  of ivPv: $value.pv
  of ivInt: $value.integer
  of ivFloat: $value.decimal
  of ivString: value.text
  of ivMove: $value.move
  of ivWdl: $value.wdl
  of ivRefutation: "refutation"
  of ivCurrline: "currline"
  of ivBool: $value.flag

func `$`*(info: InfoDict): string =
  var parts: seq[string]
  for key, value in info:
    parts.add($key & ": " & $value)
  "InfoDict({" & parts.join(", ") & "})"

func initPlayResult*(move = none(Move), ponder = none(Move),
                     info = initInfoDict(), drawOffered = false,
                     resigned = false): PlayResult =
  ## Creates a play result.
  PlayResult(move: move, ponder: ponder, info: info,
             drawOffered: drawOffered, resigned: resigned)

func initBestMove*(move = none(Move), ponder = none(Move)): BestMove =
  ## Creates an analysis result.
  BestMove(move: move, ponder: ponder)

func initOpponent*(name = none(string), title = none(string),
                   rating = none(int), isEngine = none(bool)): Opponent =
  ## Creates information about an engine's opponent.
  Opponent(name: name, title: title, rating: rating, isEngine: isEngine)

func `$`*(play: PlayResult): string =
  "PlayResult(move=" & $play.move & ", ponder=" & $play.ponder &
    ", info=" & $play.info & ", drawOffered=" & $play.drawOffered &
    ", resigned=" & $play.resigned & ")"

func `$`*(best: BestMove): string =
  "BestMove(move=" & $best.move & ", ponder=" & $best.ponder & ")"

func `$`*(opponent: Opponent): string =
  "Opponent(name=" & $opponent.name & ", title=" & $opponent.title &
    ", rating=" & $opponent.rating & ", isEngine=" &
    $opponent.isEngine & ")"
