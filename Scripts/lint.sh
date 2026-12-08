#!/bin/bash
# Checks the Swift code style with SwiftFormat and SwiftLint, at the versions pinned
# below, so this Mac and CI always agree on the result.
#
#   ./Scripts/lint.sh         report problems, exit non-zero if there are any (CI runs this)
#   ./Scripts/lint.sh --fix   reformat the code and apply SwiftLint's automatic fixes first
#
# The tools are downloaded once from their official GitHub releases into .build/tools
# and checked against the SHA-256 checksums GitHub publishes for those files.
set -euo pipefail

cd "$(dirname "$0")/.."

SWIFTFORMAT_VERSION="0.64.8"
SWIFTFORMAT_SHA256="0e72c4bbd35c795723fcb1d9baf672eecac1a9569fed1bd8afc2f79f0c0ce67b"
SWIFTLINT_VERSION="0.65.1"
SWIFTLINT_SHA256="c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0"

TOOLS=".build/tools"

# install NAME VERSION URL SHA256: unpacks the release zip, which holds the binary at
# its top level, into .build/tools/NAME-VERSION, unless it's already there.
install() {
    local name="$1" version="$2" url="$3" sha256="$4"
    local dir="${TOOLS}/${name}-${version}"
    if [ -x "${dir}/${name}" ]; then
        return
    fi
    echo "==> Downloading ${name} ${version}..."
    rm -rf "${dir}"
    mkdir -p "${dir}"
    curl -fsSL -o "${dir}/download.zip" "${url}"
    if ! echo "${sha256}  ${dir}/download.zip" | shasum -a 256 -c - >/dev/null; then
        rm -rf "${dir}"
        echo "error: ${name} ${version} doesn't match its published checksum" >&2
        exit 1
    fi
    unzip -q "${dir}/download.zip" "${name}" -d "${dir}"
    rm "${dir}/download.zip"
}

install swiftformat "${SWIFTFORMAT_VERSION}" \
    "https://github.com/nicklockwood/SwiftFormat/releases/download/${SWIFTFORMAT_VERSION}/swiftformat.zip" \
    "${SWIFTFORMAT_SHA256}"
install swiftlint "${SWIFTLINT_VERSION}" \
    "https://github.com/realm/SwiftLint/releases/download/${SWIFTLINT_VERSION}/portable_swiftlint.zip" \
    "${SWIFTLINT_SHA256}"

SWIFTFORMAT="${TOOLS}/swiftformat-${SWIFTFORMAT_VERSION}/swiftformat"
SWIFTLINT="${TOOLS}/swiftlint-${SWIFTLINT_VERSION}/swiftlint"

if [ "${1:-}" = "--fix" ]; then
    echo "==> Formatting..."
    "${SWIFTFORMAT}" --quiet .
    "${SWIFTLINT}" lint --fix --quiet
fi

echo "==> Checking the formatting (SwiftFormat ${SWIFTFORMAT_VERSION})..."
"${SWIFTFORMAT}" --lint .
echo "==> Linting (SwiftLint ${SWIFTLINT_VERSION})..."
"${SWIFTLINT}" lint --strict --quiet
echo "==> No style problems found."
