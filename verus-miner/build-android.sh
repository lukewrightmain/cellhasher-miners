#!/usr/bin/env bash
# Builds the miner for 64-bit ARM Android: ./build-android.sh NDK_FOLDER OUTPUT
# libcurl, jansson and libcrypto are linked in, so the phone needs no packages.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); ndk=$1; out=$(realpath -m "$2")
work=${WORK:-$here/../build-android}; mkdir -p "$work"; work=$(realpath "$work"); cd "$work"
export PATH="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH" ANDROID_NDK_ROOT="$ndk"

get() { [ -d "$3" ] || git -c advice.detachedHead=false clone -q --depth 1 -b "$2" "https://github.com/$1" "$3"; }
get curl/curl curl-8_24_0 curl
get akheron/jansson v2.15.1 jansson
get openssl/openssl openssl-3.5.10 openssl

android=(-DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=24
	-DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DCMAKE_INSTALL_PREFIX="$work/deps")
cmake -S curl -B curl/out "${android[@]}" -DBUILD_CURL_EXE=OFF -DBUILD_LIBCURL_DOCS=OFF -DBUILD_MISC_DOCS=OFF \
	-DENABLE_CURL_MANUAL=OFF -DBUILD_TESTING=OFF -DCURL_ENABLE_SSL=OFF -DHTTP_ONLY=ON -DCURL_USE_LIBPSL=OFF \
	-DCURL_USE_LIBSSH2=OFF -DUSE_NGHTTP2=OFF -DUSE_LIBIDN2=OFF -DCURL_ZLIB=OFF -DCURL_BROTLI=OFF -DCURL_ZSTD=OFF
cmake --build curl/out -j --target install
cmake -S jansson -B jansson/out "${android[@]}" -DJANSSON_BUILD_DOCS=OFF -DJANSSON_WITHOUT_TESTS=ON -DJANSSON_EXAMPLES=OFF
cmake --build jansson/out -j --target install
( cd openssl && ./Configure android-arm64 -D__ANDROID_API__=24 no-shared no-tests no-apps no-docs --prefix="$work/deps" --libdir=lib
  make -s -j"$(nproc)" build_generated && make -s -j"$(nproc)" libcrypto.a && cp libcrypto.a "$work/deps/lib/" && cp -r include/openssl "$work/deps/include/" )

mkdir -p "$(dirname "$out")"
CC=aarch64-linux-android24-clang CXX=aarch64-linux-android24-clang++ LIBS="-L$work/deps/lib -static-libstdc++ -s -Wl,--gc-sections" \
	"$here/build.sh" "$out" -DCURL_STATICLIB -I"$work/deps/include"
ls -l "$out"
