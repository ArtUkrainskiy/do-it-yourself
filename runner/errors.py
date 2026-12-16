"""The errors that the user is meant to see. Any other exception is a bug of the runner (see cli.main)."""


class PolyError(Exception):
    """Something the user can act on. The message says what is wrong and what to do; it is printed without a traceback."""


class UsageError(PolyError):
    """The command line does not make sense."""


class Terminated(KeyboardInterrupt):
    """SIGTERM, or SIGHUP (the terminal was closed). Like Ctrl+C it unwinds the stack, so that every `finally` runs;
    unlike Ctrl+C the children may not have got it."""
