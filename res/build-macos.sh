#!/bin/bash
# Build Synergy core binaries for macOS Apple Silicon and Intel x64.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${ROOT}/dist"
DEPS="${ROOT}/build/macos-deps"
JOBS="$(sysctl -n hw.ncpu)"
OPENSSL_VERSION="3.5.10"
OPENSSL_SHA256="809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03"
OPENSSL_URL="https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz"

if [[ "$(uname -s)" != "Darwin" ]]; then
	echo "This script builds macOS binaries and must run on macOS." >&2
	exit 1
fi

fetch_openssl() {
	mkdir -p "${DEPS}"
	local tarball="${DEPS}/openssl-${OPENSSL_VERSION}.tar.gz"
	if [[ ! -f "${tarball}" ]]; then
		curl -fsSL "${OPENSSL_URL}" -o "${tarball}"
	fi
	echo "${OPENSSL_SHA256}  ${tarball}" | shasum -a 256 -c -
	if [[ ! -d "${DEPS}/openssl-${OPENSSL_VERSION}" ]]; then
		tar -C "${DEPS}" -xzf "${tarball}"
	fi
}

build_openssl() {
	local arch="$1"
	local deploy="$2"
	local prefix="${DEPS}/openssl-${arch}"
	local target

	if [[ -f "${prefix}/lib/libssl.a" && -f "${prefix}/lib/libcrypto.a" ]]; then
		return
	fi

	case "${arch}" in
		arm64) target="darwin64-arm64-cc" ;;
		x86_64) target="darwin64-x86_64-cc" ;;
		*) echo "Unsupported architecture: ${arch}" >&2; exit 1 ;;
	esac

	local src="${DEPS}/openssl-src-${arch}"
	rm -rf "${src}" "${prefix}"
	mkdir -p "${src}"
	tar -C "${src}" --strip-components=1 -xzf "${DEPS}/openssl-${OPENSSL_VERSION}.tar.gz"

	(
		cd "${src}"
		./Configure "${target}" no-shared no-tests no-apps \
			--prefix="${prefix}" \
			--openssldir="${prefix}/ssl" \
			-mmacosx-version-min="${deploy}"
		make -j"${JOBS}"
		make install_sw
	)
}

build_arch() {
	local arch="$1"
	local deploy="$2"
	local build_dir="${ROOT}/build/macos-${arch}"
	local out_dir="${DIST}/macos-${arch}"
	local openssl_prefix="${DEPS}/openssl-${arch}"

	build_openssl "${arch}" "${deploy}"

	rm -rf "${build_dir}"
	mkdir -p "${build_dir}" "${out_dir}"

	cmake -S "${ROOT}" -B "${build_dir}" \
		-DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_OSX_ARCHITECTURES="${arch}" \
		-DCMAKE_OSX_DEPLOYMENT_TARGET="${deploy}" \
		-DOPENSSL_ROOT_DIR="${openssl_prefix}" \
		-DOPENSSL_USE_STATIC_LIBS=TRUE \
		-DSYNERGY_BUILD_TESTS=OFF

	cmake --build "${build_dir}" --config Release -j"${JOBS}" --target synergyc synergys synergyd syntool usynergy

	local bin
	for bin in synergyc synergys synergyd syntool usynergy; do
		cp "${ROOT}/bin/${bin}" "${out_dir}/${bin}"
		codesign --force --sign - "${out_dir}/${bin}"
		echo "== ${arch} ${bin} =="
		file "${out_dir}/${bin}"
		lipo -info "${out_dir}/${bin}"
		otool -L "${out_dir}/${bin}"
	done
}

fetch_openssl
rm -rf "${DIST}"
mkdir -p "${DIST}"

build_arch arm64 11.0
build_arch x86_64 10.15

mkdir -p "${DIST}/macos-universal"
for bin in synergyc synergys synergyd syntool usynergy; do
	lipo -create \
		"${DIST}/macos-arm64/${bin}" \
		"${DIST}/macos-x86_64/${bin}" \
		-output "${DIST}/macos-universal/${bin}"
	codesign --force --sign - "${DIST}/macos-universal/${bin}"
	echo "== universal ${bin} =="
	lipo -info "${DIST}/macos-universal/${bin}"
done

tar -C "${DIST}" -czf "${DIST}/synergy-1.8.8-macos-arm64.tar.gz" macos-arm64
tar -C "${DIST}" -czf "${DIST}/synergy-1.8.8-macos-x86_64.tar.gz" macos-x86_64
tar -C "${DIST}" -czf "${DIST}/synergy-1.8.8-macos-universal.tar.gz" macos-universal

echo "Built:"
ls -l "${DIST}"/*.tar.gz
