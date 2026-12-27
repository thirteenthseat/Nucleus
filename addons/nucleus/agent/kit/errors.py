"""The only exception that a command turns into an ERROR line."""


class KitError(Exception):
    """Something prevented the check. The message says how to fix it."""
