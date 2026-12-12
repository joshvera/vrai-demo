#!/usr/bin/env bash
# Build the spock CLI this demo was made with (vrai main at 5a7939a) into .spock/bin/spock.
set -euo pipefail
cd "$(dirname "$0")/.."
rev=${VRAI_REV:-5a7939af}
src=.spock/src
if [[ ! -d $src/.git ]]; then
    git clone https://github.com/joshvera/vrai.git "$src"
fi
git -C "$src" fetch -q origin
git -C "$src" checkout -q "$rev"
cargo build --release -p spock-cli --bin spock --manifest-path "$src/spock/Cargo.toml"
mkdir -p .spock/bin
cp "$src/spock/target/release/spock" .spock/bin/spock
.spock/bin/spock --version
