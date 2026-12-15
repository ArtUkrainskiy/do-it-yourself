class ApiError(Exception):
    def __init__(self, status, code, message):
        super().__init__(message)
        self.status, self.code, self.message = status, code, message


def not_found(what):
    return ApiError(404, "not_found", f"{what} not found")


def invalid(message):
    return ApiError(422, "validation", message)
