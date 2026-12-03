import std/[options, strutils, unittest]
import nimblechess/engine

suite "Limit":
  test "initialization and formatting":
    let empty = initLimit()
    check empty.time.isNone
    check $empty == "Limit()"

    let limit = initLimit(time = some(0.1), depth = some(5),
      whiteClock = some(60.0), remainingMoves = some(40))
    check limit.time.get == 0.1
    check limit.depth.get == 5
    check limit.whiteClock.get == 60.0
    check limit.remainingMoves.get == 40
    check "time=0.1" in $limit
    check "depth=5" in $limit
    check "whiteClock=60.0" in $limit
    check "remainingMoves=40" in $limit
