// An error the YAML lists. Whoever finds the problem throws one, and the
// server turns it into the answer.

export class ApiError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }

  get body() {
    return { code: this.code, message: this.message };
  }
}

export const badRequest = (message) => new ApiError(400, 'badRequest', message);
export const tokenInvalid = (message) => new ApiError(401, 'tokenInvalid', message);
export const notFound = (message) => new ApiError(404, 'notFound', message);
export const unavailable = (message) => new ApiError(503, 'unavailable', message);

/// The error of `code` as the YAML lists it, for one made on purpose.
export const listedError = ({ status, code }) =>
  new ApiError(status, code, 'Made on purpose in the control page');
