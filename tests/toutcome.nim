import nimblechess/[outcome, piece]
import ./minitest

suite "Outcome":
  test "result":
    check Outcome(
      termination: Termination.Checkmate,
      winner: some(Color.White),
    ).result == "1-0"

    check Outcome(
      termination: Termination.Checkmate,
      winner: some(Color.Black),
    ).result == "0-1"

    check Outcome(
      termination: Termination.Stalemate,
      winner: none[Color](),
    ).result == "1/2-1/2"

  test "termination names":
    check $Termination.Checkmate == "Checkmate"
    check $Termination.ThreefoldRepetition == "ThreefoldRepetition"
