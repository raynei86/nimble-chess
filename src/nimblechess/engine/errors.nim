## Errors raised while communicating with a chess engine.

type
  EngineError* = object of CatchableError
    ## A misbehaving engine or invalid engine usage.

  EngineTerminatedError* = object of EngineError
    ## The engine process exited unexpectedly.

  AnalysisComplete* = object of CatchableError
    ## Analysis has finished and all information has been consumed.

  EngineCancelled* = object of CatchableError
    ## A pending engine command was cancelled.
