#!/usr/bin/env bash
# Builds two RandomX miners from the same source so they can be compared fairly:
#   OUT/xmrig-stock  xmrig-zecnero as the phone app ships it today
#   OUT/xmrig-fast   the same source with patches/*.patch applied
# Usage: ./build.sh android NDK_FOLDER OUT   (64-bit ARM Android, minSdk 26, static libuv and OpenSSL)
#        ./build.sh linux OUT                (this machine, for hash tests; needs libuv1-dev libssl-dev)
# Source: gitlab.com/zecnero/xmrig-zecnero (GPLv3), XMRig 6.26 plus rx/zecnero2. No developer fee.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
target=$1; shift
if [ "$target" = android ]; then ndk=$1; shift; fi
out=$(realpath -m "$1"); work=$(mktemp -d); cd "$work"

git clone -q https://gitlab.com/zecnero/xmrig-zecnero stock
git -C stock -c advice.detachedHead=false checkout -q 4b7e89dffcbd8a28c22aeee35fd18308784f2c84
cp -r stock fast
for p in "$here"/patches/*.patch; do git -C fast apply "$p"; done

opts=(-DCMAKE_BUILD_TYPE=Release -DWITH_HWLOC=OFF -DWITH_OPENCL=OFF -DWITH_CUDA=OFF -DWITH_HTTP=OFF -DWITH_DMI=OFF -DWITH_MSR=OFF)
if [ "$target" = android ]; then
	export PATH="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH" ANDROID_NDK_ROOT="$ndk"
	git clone -q --depth 1 -b v1.51.0 https://github.com/libuv/libuv
	git clone -q --depth 1 -b openssl-3.5.10 https://github.com/openssl/openssl
	android=(-DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=26
		-DCMAKE_BUILD_TYPE=Release -DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON)
	cmake -S libuv -B libuv/out "${android[@]}" -DLIBUV_BUILD_SHARED=OFF -DLIBUV_BUILD_TESTS=OFF -DLIBUV_BUILD_BENCH=OFF \
		-DCMAKE_INSTALL_PREFIX="$work/deps"
	cmake --build libuv/out -j"$(nproc)" --target install
	( cd openssl && ./Configure android-arm64 -D__ANDROID_API__=26 no-shared no-tests no-apps no-docs no-dgram no-comp \
		--prefix="$work/deps" --libdir=lib && make -s -j"$(nproc)" build_libs && make -s install_dev )
	# XMRig asks for these two by name; on Android they are part of libc.
	llvm-ar rc deps/lib/libpthread.a; llvm-ar rc deps/lib/librt.a
	opts+=("${android[@]}" -DARM_V8=ON -DCMAKE_EXE_LINKER_FLAGS="-L$work/deps/lib"
		-DUV_INCLUDE_DIR="$work/deps/include" -DUV_LIBRARY="$work/deps/lib/libuv.a"
		-DOPENSSL_INCLUDE_DIR="$work/deps/include" -DOPENSSL_CRYPTO_LIBRARY="$work/deps/lib/libcrypto.a"
		-DOPENSSL_SSL_LIBRARY="$work/deps/lib/libssl.a")
	strip=llvm-strip
else
	strip=strip
fi

mkdir -p "$out"
for v in stock fast; do
	cmake -S $v -B $v/out "${opts[@]}"
	cmake --build $v/out -j"$(nproc)"
	$strip $v/out/xmrig-zecnero
	cp $v/out/xmrig-zecnero "$out/xmrig-$v"
done
file "$out"/xmrig-*; ls -l "$out"
