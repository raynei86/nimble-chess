## Reasons why a position is invalid.

type
  Status* {.pure.} = enum
    ## A reason why a position is invalid.
    ##
    ## A position is valid when the set of reasons is empty.
    EmptyBoard
    MissingKing
    TooManyKings
    PawnsOnBackrank
    InvalidCastlingRights
    InvalidEpSquare
    OppositeCheck
    ImpossibleCheck
    TooMuchMaterial
    Variant
