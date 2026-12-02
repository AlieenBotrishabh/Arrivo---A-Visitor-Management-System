class ServiceError(Exception):
    """A business-rule error with a message for the user, e.g. "Invalid QR - register as a walk-in."

    Services raise it; main.py turns it into a JSON response {"detail": message}.
    """

    def __init__(self, message: str, status: int = 400):
        super().__init__(message)
        self.message = message
        self.status = status
