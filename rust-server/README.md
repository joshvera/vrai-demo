# Rust tally server

Build and run from this directory with the Rust toolchain. The server uses
only the standard library.

```sh
cargo build --release --offline
./target/release/rust-server --port 8080
```

The server listens on IPv4 loopback. The port comes from `--port N`, then
`TALLY_PORT`, then 8080. Probe with `GET /state`. Counts live in memory.
Use `POST /reset` between runs. See [API.md](../API.md) for the restricted
HTTP/1.1 and JSON formats.

To reproduce the stale update bug, start with
`TALLY_BUG=assign ./target/release/rust-server`. Submitting A's count 2
then 1 now returns totals 2 then 1. Restart without the variable to use
the default maximum merge and get 2 then 2.
