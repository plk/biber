#!/bin/bash

# MacOS 64-bit ARM build and universal binary construction

# build-universal.sh <release> <branch> <binaryname> <justbuild> <deletescancache>
#
# ./build-universal.sh current master biber 0 0
# ./build-universal.sh multiscript multiscript
#
# <release> is a SF subdir of /home/frs/project/biblatex-biber/
# <branch> is a git branch to checkout on the build farm servers
# <binaryname> is the name of the biber binary to use for the release.
# <justbuild> is a boolean which says to just build and stop without uploading
# <deletescancache> is a boolean which says to delete the scancache

DIR="/tmp/b"
RELEASE=${1:-"development"}
BRANCH=${2:-"dev"}
PACKAGEEXT=$(perl -ne "print \$1 if m/^our \\\$PACKAGEEXT\\s*=\\s*'([^']+)';/;" "$(dirname "$0")/../lib/Biber/Config.pm")
BINARYNAME=${3:-"biber$PACKAGEEXT"}
JUSTBUILD=${4:-"0"}
DSCANCACHE=${5:-"0"}
export TART_HOME=/Volumes/tart

# Set scancache deletion if requested
if [ "$DSCANCACHE" = "1" ]; then
  echo "Deleting scan caches before builds";
  SCANCACHE="rm -f scancache;"
fi

mkdir $DIR
tart run --net-bridged=en1 --no-graphics tahoe-build &
until ping -c1 -W1 bbf-osx26 &>/dev/null; do sleep 1; done; echo "bbf-osx26 up"
ssh philkime@bbf-osx26 "export PATH=/opt/homebrew/bin:/opt/homebrew/sbin:\$PATH;cd biblatex-biber;git checkout $BRANCH;git pull;perl ./Build.PL;./Build installdeps;./Build install;cd dist/darwin_arm64;$SCANCACHE./build.sh;~/pp_osx_codesign_fix biber-darwin_arm64;cd ~/biblatex-biber;./Build realclean;cd dist/darwin_arm64;security unlock-keychain -p \$(</Users/philkime/.pw) login.keychain;codesign --verbose --sign 45MA3H23TG --force --timestamp --options runtime biber-darwin_arm64"
scp philkime@bbf-osx26:biblatex-biber/dist/darwin_arm64/biber-darwin_arm64 $DIR/
ssh philkime@bbf-osx26 "\\rm -f biblatex-biber/dist/darwin_arm64/biber-darwin_arm64"
tart stop tahoe-build

cd $DIR
echo "Downloading x86_64 binary ... make sure it's the one you want"
\rm -rf biber-darwin_universal.tar.gz
\rm -rf biber-darwin_x86_64.tar.gz
\rm -rf $BINARYNAME
/opt/homebrew/bin/wget --content-disposition --level=0 -c https://sourceforge.net/projects/biblatex-biber/files/biblatex-biber/$RELEASE/binaries/MacOS/biber-darwin_x86_64.tar.gz -O biber-darwin_x86_64.tar.gz
gtar zxf biber-darwin_x86_64.tar.gz
mv $BINARYNAME biber-darwin_x86_64
chmod +x biber-darwin_x86_64 biber-darwin_arm64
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

cd
\rm -rf /tmp/b
