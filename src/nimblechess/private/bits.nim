## Internal bit scans based on compiler intrinsics.
##
## `std/bitops` uses loops instead, which are only fast if the C compiler
## recognizes them.

func ctz64(bits: uint64): int32 {.intrinsic: "Ctz".}
func clz64(bits: uint64): int32 {.intrinsic: "Clz".}
func popcount64(bits: uint64): int32 {.intrinsic: "Popcount".}

func lowestBit*(bits: uint64): int =
  ## Gets the index of the lowest set bit. At least one bit must be set.
  int(ctz64(bits))

func highestBit*(bits: uint64): int =
  ## Gets the index of the highest set bit. At least one bit must be set.
  63 - int(clz64(bits))

func countBits*(bits: uint64): int =
  ## Counts the set bits.
  int(popcount64(bits))
