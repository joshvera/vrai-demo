# Swift tally server

Build and run from the repository root with Swift 6.4 on macOS 14 or later.
There are no third-party dependencies.

```sh
just serve swift
```

The server listens on IPv4 loopback. The port comes from `--port N`, then
`TALLY_PORT`, then 8080. Probe with `GET /state`. Counts live in memory.
Use `POST /reset` between runs. See [API.md](../API.md) for the restricted
HTTP/1.1 and JSON formats.

