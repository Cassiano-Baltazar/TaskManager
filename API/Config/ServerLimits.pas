unit ServerLimits;

// How much one server takes on, whichever executable hosts it.

interface

const
  // Also the size of the database pool: a request never waits for a connection.
  MAX_CONNECTIONS = 100;
  // A client that stops sending does not hold its thread for ever.
  READ_TIMEOUT_MS = 15000;
  // Far above the largest body of the contract.
  MAX_BODY_BYTES = 1024 * 1024;

implementation

end.
