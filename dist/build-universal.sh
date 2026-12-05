#!/bin/bash

# Local MacOS 64-bit ARM build and universal binary construction

# build-universal.sh <release> <branch> <binaryname> <justbuild> <deletescancache> <codesign>
#
# ./build-universal.sh current master biber 0 0 1
#
# <release> is a SF subdir of /home/frs/project/biblatex-biber/
# <branch> is a git branch to checkout on the build farm servers
# <binaryname> is the name of the biber binary to use for the release.
# <justbuild> is a boolean which says to just build and stop without uploading
# <deletescancache> is a boolean which says to delete the scancache
# <codesign> is a boolean which says to codesign OSX binary

DIR="/tmp/b"
RELEASE=${1:-"development"}
BRANCH=${2:-"dev"}
BINARYNAME=${3:-"biber"}
JUSTBUILD=${4:-"0"}
DSCANCACHE=${5:-"0"}
CODESIGN=${6:-"1"}
export TART_HOME=/Volumes/tart

# Set scancache deletion if requested
if [ "$DSCANCACHE" = "1" ]; then
  echo "Deleting scan caches before builds";
  SCANCACHE="rm -f scancache;"
fi

mkdir $DIR
tart run --net-bridged=en1 --no-graphics --suspendable tahoe-build &
until ping -c1 -W1 bbf-osx26 &>/dev/null; do sleep 1; done; echo "bbf-osx26 up"
ssh philkime@bbf-osx26 "export PATH=/opt/homebrew/bin:/opt/homebrew/sbin:\$PATH;cd biblatex-biber;git checkout $BRANCH;git pull;perl ./Build.PL;sudo ./Build installdeps;sudo ./Build install;cd dist/darwin_arm64;$SCANCACHE./build.sh;~/pp_osx_codesign_fix biber-darwin_arm64;cd ~/biblatex-biber;sudo ./Build realclean;cd dist/darwin_arm64;security unlock-keychain -p \$(</Users/philkime/.pw) login.keychain;codesign --verbose --sign 45MA3H23TG --Force --timestamp --options runtime biber-darwin_arm64"
scp philkime@bbf-osx26:biblatex-biber/dist/darwin_arm64/biber-darwin_arm64 $DIR/
ssh philkime@bbf-osx26 "\\rm -f biblatex-biber/dist/darwin_arm64/biber-darwin_arm64"
cd $DIR
mv biber-darwin_x86_64 $BINARYNAME
chmod +x $BINARYNAME
tar cf biber-darwin_arm64.tar $BINARYNAME
gzip biber-darwin_arm64.tar
tart suspend tahoe-build

cd $DIR
echo "Downloading x86_64 binary ... make sure it's the one you want"
\rm -rf biber-darwin_universal.tar.gz
\rm -rf biber-darwin_x86_64.tar.gz
\rm -rf $BINARYNAME
/opt/homebrew/bin/wget --content-disposition --level=0 -c https://sourceforge.net/projects/biblatex-biber/files/biblatex-biber/$RELEASE/binaries/MacOS/biber-darwin_x86_64.tar.gz -O biber-darwin_x86_64.tar.gz
gtar zxf biber-darwin_x86_64.tar.gz
mv $BINARYNAME biber-darwin_x86_64
/usr/bin/lipo -create -output $BINARYNAME biber-darwin_x86_64 biber-darwin_arm64
chmod +x $BINARYNAME
gtar cf biber-darwin_universal.tar $BINARYNAME
gzip biber-darwin_universal.tar
\rm biber-darwin_arm*
\rm biber-darwin_x86_64*
\rm $BINARYNAME

# Stop here if JUSTBUILD is set
if [ "$JUSTBUILD" = "1" ]; then
  echo "JUSTBUILD is set, will not upload anything";
  exit 0;
fi

scp biber-darwin_universal.tar.gz philkime,biblatex-biber@frs.sourceforge.net:/home/frs/project/biblatex-biber/biblatex-biber/$RELEASE/binaries/MacOS/biber-darwin_universal.tar.gz


