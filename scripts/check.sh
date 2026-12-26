#!/bin/bash
# Everything that must pass before merging.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build
