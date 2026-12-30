## Internal bit scans based on compiler intrinsics.
##
## `std/bitops` uses loops instead, which are only fast if the C compiler
## recognizes them.

func ctz64(bits: uint64): int32 {.intrinsic: "Ctz".}
func clz64(bits: uint64): int32 {.intrinsic: "Clz".}
func popcount64(bits: uint64): int32 {.intrinsic: "Popcount".}

func lowestBit*(bits: uint64): int {.
    requires: bits != 0, ensures: result >= 0 and result < 64.} =
  ## Gets the index of the lowest set bit.
  result = int(ctz64(bits))
  {.assume: result >= 0 and result < 64.}

func highestBit*(bits: uint64): int {.
    requires: bits != 0, ensures: result >= 0 and result < 64.} =
  ## Gets the index of the highest set bit.
  result = 63 - int(clz64(bits))
  {.assume: result >= 0 and result < 64.}

func countBits*(bits: uint64): int =
  ## Counts the set bits.
  int(popcount64(bits))
