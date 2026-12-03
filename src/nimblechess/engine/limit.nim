## Search-termination conditions for engine commands.

import std/[options, strutils]
export options

type
  Limit* = object
    ## A search-termination condition.
    time*: Option[float]
      ## Search exactly this many seconds.
    depth*: Option[int]
      ## Search this many plies only.
    nodes*: Option[int]
      ## Search only this many nodes.
    mate*: Option[int]
      ## Search for a mate in this many moves.
    whiteClock*: Option[float]
      ## Time remaining for White, in seconds.
    blackClock*: Option[float]
      ## Time remaining for Black, in seconds.
    whiteInc*: Option[float]
      ## Fischer increment for White, in seconds.
    blackInc*: Option[float]
      ## Fischer increment for Black, in seconds.
    remainingMoves*: Option[int]
      ## Moves to the next time control.

func initLimit*(time = none(float), depth = none(int), nodes = none(int),
                mate = none(int), whiteClock = none(float),
                blackClock = none(float), whiteInc = none(float),
                blackInc = none(float),
                remainingMoves = none(int)): Limit =
  ## Creates a search-termination condition.
  Limit(time: time, depth: depth, nodes: nodes, mate: mate,
        whiteClock: whiteClock, blackClock: blackClock, whiteInc: whiteInc,
        blackInc: blackInc, remainingMoves: remainingMoves)

func `$`*(limit: Limit): string =
  var parts: seq[string]
  if limit.time.isSome: parts.add("time=" & $limit.time.get)
  if limit.depth.isSome: parts.add("depth=" & $limit.depth.get)
  if limit.nodes.isSome: parts.add("nodes=" & $limit.nodes.get)
  if limit.mate.isSome: parts.add("mate=" & $limit.mate.get)
  if limit.whiteClock.isSome:
    parts.add("whiteClock=" & $limit.whiteClock.get)
  if limit.blackClock.isSome:
    parts.add("blackClock=" & $limit.blackClock.get)
  if limit.whiteInc.isSome: parts.add("whiteInc=" & $limit.whiteInc.get)
  if limit.blackInc.isSome: parts.add("blackInc=" & $limit.blackInc.get)
  if limit.remainingMoves.isSome:
    parts.add("remainingMoves=" & $limit.remainingMoves.get)
  "Limit(" & parts.join(", ") & ")"
