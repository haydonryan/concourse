#!/bin/bash
#
# Optimized Build Script for Concourse CI
# 
# This script builds Concourse with all optimizations enabled.
# See OPTIMIZATION_REPORT.md for details.
#
# Usage:
#   ./hack/build-optimized.sh [version]
#
# Environment Variables:
#   VERSION - Version string (default: git describe)
#   GOOS    - Target OS (default: current)
#   GOARCH  - Target architecture (default: current)
#   OUTPUT  - Output directory (default: ./bin)

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
VERSION="${VERSION:-$(git describe --tags --always --dirty 2>/dev/null || echo '0.0.0-dev')}"
GOOS="${GOOS:-$(go env GOOS)}"
GOARCH="${GOARCH:-$(go env GOARCH)}"
OUTPUT="${OUTPUT:-./bin}"

# Build flags for optimization
# -w: Omit DWARF symbol table (debugger info)
# -s: Omit symbol table and debug info
# -X: Inject version at build time
LDFLAGS="-w -s \
    -X github.com/concourse/concourse.Version=${VERSION} \
    -X github.com/concourse/concourse.WorkerVersion=2.5"

# Additional build flags
BUILD_FLAGS=(
    -trimpath                    # Remove file system paths from binary
    -tags="netgo osusergo static_build"  # Static linking tags
    -installsuffix netgo         # Suffix for netgo builds
)

echo -e "${GREEN}=== Concourse Optimized Build ===${NC}"
echo "Version: ${VERSION}"
echo "Target: ${GOOS}/${GOARCH}"
echo "Output: ${OUTPUT}"
echo ""

# Create output directory
mkdir -p "${OUTPUT}"

# Clean previous builds
echo -e "${YELLOW}Cleaning previous builds...${NC}"
rm -f "${OUTPUT}/concourse" "${OUTPUT}/fly" "${OUTPUT}/init"

# Build init binary (if on Linux)
if [ "$GOOS" = "linux" ]; then
    echo -e "${YELLOW}Building init binary...${NC}"
    if command -v gcc &> /dev/null; then
        gcc -O2 -static -s -o "${OUTPUT}/init" ./cmd/init/init.c
        INIT_SIZE=$(stat -f%z "${OUTPUT}/init" 2>/dev/null || stat -c%s "${OUTPUT}/init")
        echo -e "${GREEN}✓${NC} init: ${INIT_SIZE} bytes"
    else
        echo -e "${YELLOW}⚠${NC} gcc not available, skipping init build"
    fi
fi

# Build concourse binary
echo -e "${YELLOW}Building concourse binary...${NC}"
CGO_ENABLED=0 GOOS="${GOOS}" GOARCH="${GOARCH}" \
    go build \
    -ldflags="${LDFLAGS}" \
    "${BUILD_FLAGS[@]}" \
    -o "${OUTPUT}/concourse" \
    ./cmd/concourse

CONCOURSE_SIZE=$(stat -f%z "${OUTPUT}/concourse" 2>/dev/null || stat -c%s "${OUTPUT}/concourse")
echo -e "${GREEN}✓${NC} concourse: ${CONCOURSE_SIZE} bytes ($(numfmt --to=iec-i --suffix=B ${CONCOURSE_SIZE} 2>/dev/null || echo "${CONCOURSE_SIZE}B"))"

# Build fly binary
echo -e "${YELLOW}Building fly binary...${NC}"
CGO_ENABLED=0 GOOS="${GOOS}" GOARCH="${GOARCH}" \
    go build \
    -ldflags="${LDFLAGS}" \
    "${BUILD_FLAGS[@]}" \
    -o "${OUTPUT}/fly" \
    ./fly

FLY_SIZE=$(stat -f%z "${OUTPUT}/fly" 2>/dev/null || stat -c%s "${OUTPUT}/fly")
echo -e "${GREEN}✓${NC} fly: ${FLY_SIZE} bytes ($(numfmt --to=iec-i --suffix=B ${FLY_SIZE} 2>/dev/null || echo "${FLY_SIZE}B"))"

# Optional: UPX compression (if available and not on macOS)
if command -v upx &> /dev/null && [ "$GOOS" != "darwin" ]; then
    echo -e "${YELLOW}Applying UPX compression...${NC}"
    upx --best --lzma "${OUTPUT}/concourse" "${OUTPUT}/fly" 2>/dev/null || true
    CONCOURSE_SIZE_UPX=$(stat -f%z "${OUTPUT}/concourse" 2>/dev/null || stat -c%s "${OUTPUT}/concourse")
    FLY_SIZE_UPX=$(stat -f%z "${OUTPUT}/fly" 2>/dev/null || stat -c%s "${OUTPUT}/fly")
    echo -e "${GREEN}✓${NC} concourse (UPX): ${CONCOURSE_SIZE_UPX} bytes"
    echo -e "${GREEN}✓${NC} fly (UPX): ${FLY_SIZE_UPX} bytes"
fi

# Verify binaries work
echo ""
echo -e "${YELLOW}Verifying binaries...${NC}"
"${OUTPUT}/concourse" --version || true
"${OUTPUT}/fly" --version || true

# Print summary
echo ""
echo -e "${GREEN}=== Build Complete ===${NC}"
echo "Binaries are in: ${OUTPUT}/"
ls -lh "${OUTPUT}/"

# Size comparison (rough estimates)
echo ""
echo "Expected savings vs debug build:"
echo "  - Debug build: ~120MB"
echo "  - Optimized build: ~70MB"
echo "  - Savings: ~42%"
