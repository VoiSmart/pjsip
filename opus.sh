#!/bin/bash
#  Builds libopus for iPhoneOS-arm64, iPhoneSimulator-arm64 and
#  iPhoneSimulator-x86_64.
#
#  Copyright 2012 Mike Tigas <mike@tig.as>
#
#  Based on work by Felix Schulze on 16.12.10.
#  Copyright 2010 Felix Schulze. All rights reserved.
#
#  Licensed under the Apache License, Version 2.0 (the "License");
#  you may not use this file except in compliance with the License.
#  You may obtain a copy of the License at
#
#  http://www.apache.org/licenses/LICENSE-2.0
#
#  Unless required by applicable law or agreed to in writing, software
#  distributed under the License is distributed on an "AS IS" BASIS,
#  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
#  See the License for the specific language governing permissions and
#  limitations under the License.
#
###########################################################################
#  Choose your libopus version and your currently-installed iOS SDK version:
#
VERSION=${OPUS_VERSION:-"1.6.1"}
MINIOSVERSION=${IOS_MIN_SDK_VERSION:-"15.0"}

###########################################################################
#
# Don't change anything under this line!
#
###########################################################################

# by default, we won't build for debugging purposes
if [ "${DEBUG}" == "true" ]; then
    echo "Compiling for debugging ..."
    OPT_CFLAGS="-O0 -fno-inline -g"
    OPT_LDFLAGS=""
    OPT_CONFIG_ARGS="--enable-assertions --disable-asm"
else
    OPT_CFLAGS="-O3 -ffast-math -g"
    OPT_LDFLAGS=""
    OPT_CONFIG_ARGS=""
fi


# Slices to build, as PLATFORM:ARCH
SLICES="iPhoneOS:arm64 iPhoneSimulator:arm64 iPhoneSimulator:x86_64"

DEVELOPER=`xcode-select -print-path`

REPOROOT=$(python3 -c "import os,sys; print(os.path.realpath(sys.argv[1]))" "$1")

OUTPUTDIR="${REPOROOT}/dependencies"
mkdir -p "${OUTPUTDIR}/include"
# remove the old universal library (device + simulator), it would shadow lib/<type>
rm -f "${OUTPUTDIR}/lib/libopus.a"
mkdir -p "${OUTPUTDIR}/lib/ios"
mkdir -p "${OUTPUTDIR}/lib/iossim"

BUILDDIR="${REPOROOT}/build"
SRCDIR="${BUILDDIR}/src"
mkdir -p $SRCDIR
INTERDIR="${BUILDDIR}/built"
mkdir -p $INTERDIR

########################################

cd $SRCDIR

set -e

if [ ! -e "${SRCDIR}/opus-${VERSION}.tar.gz" ]; then
	echo "Downloading opus-${VERSION}.tar.gz"
	curl -fL --retry 3 --show-error "https://downloads.xiph.org/releases/opus/opus-${VERSION}.tar.gz" -o "opus-${VERSION}.tar.gz"
fi
echo "Using opus-${VERSION}.tar.gz"

tar zxf opus-${VERSION}.tar.gz
cd "${SRCDIR}/opus-${VERSION}"

for SLICE in ${SLICES}
do
	PLATFORM="${SLICE%%:*}"
	ARCH="${SLICE##*:}"
	echo "** Compiling ${PLATFORM} ${ARCH}"
	if [ "${ARCH}" == "x86_64" ]; then
		HOST="x86_64-apple-darwin"
	else
		HOST="aarch64-apple-darwin"
	fi
	if [ "${PLATFORM}" == "iPhoneSimulator" ]; then
		MIN_VERSION_FLAG="-mios-simulator-version-min=${MINIOSVERSION}"
	else
		MIN_VERSION_FLAG="-miphoneos-version-min=${MINIOSVERSION}"
	fi

	PLATFORM_SDK=$(echo ${PLATFORM} | tr '[:upper:]' '[:lower:]')
	SDK_PATH=$(xcrun -sdk ${PLATFORM_SDK} --show-sdk-path)
	CC=$(xcrun -sdk ${PLATFORM_SDK} -find clang)

	mkdir -p "${INTERDIR}/${PLATFORM}-${ARCH}"

	./configure \
		--enable-float-approx --disable-shared --enable-static \
		--with-pic --disable-extra-programs --disable-doc \
		--host="${HOST}" \
		--prefix="${INTERDIR}/${PLATFORM}-${ARCH}" \
		CC="${CC}" \
		LDFLAGS="-arch ${ARCH} ${OPT_LDFLAGS} -fPIE ${MIN_VERSION_FLAG} -isysroot ${SDK_PATH}" \
		CFLAGS="-arch ${ARCH} ${OPT_CFLAGS} -fPIE ${MIN_VERSION_FLAG} -isysroot ${SDK_PATH}"

	make -j8
	make install
	make clean
done

########################################

echo "Build library..."

# device: arm64 only
cp "${INTERDIR}/iPhoneOS-arm64/lib/libopus.a" "${OUTPUTDIR}/lib/ios/libopus.a"

# simulator: arm64 + x86_64
lipo -create \
	"${INTERDIR}/iPhoneSimulator-arm64/lib/libopus.a" \
	"${INTERDIR}/iPhoneSimulator-x86_64/lib/libopus.a" \
	-output "${OUTPUTDIR}/lib/iossim/libopus.a"

cp -R "${INTERDIR}/iPhoneOS-arm64/include/"* "${OUTPUTDIR}/include/"

####################

echo "Building done."
echo "Cleaning up..."
rm -fr ${INTERDIR}
rm -fr "${SRCDIR}/opus-${VERSION}"
echo "Done."
