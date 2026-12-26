set -x
XCODE="$(ls -d /Applications/Xcode_27*.app 2>/dev/null | grep -vi beta | sort -V | tail -1)"; [ -z "$XCODE" ] && XCODE="$(ls -d /Applications/Xcode_26*.app | grep -vi beta | sort -V | tail -1)"
sudo xcode-select -s "$XCODE/Contents/Developer"
K=LiveContainerSwiftUI/Kestrel; A=/tmp/P.app; mkdir -p $A shots
python3 - <<'P'
import re
s=open('LiveContainerSwiftUI/Kestrel/OS/AppWindow.swift').read()
i=s.index("@available(iOS 26.0, *)\nextension AppID {\n    /// Each app's view"); j=s.index('/// Each app sits on its own soft backdrop')
K='LiveContainerSwiftUI/Kestrel/OS/'
a=open(K+'KIslandActivity.swift').read(); b=open(K+'KestrelIsland.swift').read(); c=open(K+'OSRootView.swift').read()
t=c[c.index('enum KTextSize {'):]; t=t[:t.index('\n}\n')+3]
d=open('LiveContainerSwiftUI/Kestrel/Apps/KestrelStudio.swift').read()
import subprocess
w=open('LiveContainerSwiftUI/Kestrel/Apps/KestrelStudio.swift').read()
open('/tmp/Studio.swift','w').write(d[:d.index('struct KStudioPage')].rsplit('/// ',1)[0].rsplit('@available',1)[0] if False else re.split(r'\n(?=(?:///[^\n]*\n)*@available[^\n]*\nstruct KStudioPage)',d)[0]+'\n')
open('/tmp/Bits.swift','w').write('import SwiftUI\n'+a[a.index('struct KIslandPlace'):]+'\n@available(iOS 26.0, *)\n'+b[b.index('struct KIslandBars'):]+'\nenum KestrelIslandView { static let enabledKey = "os.islandHome" }\n@available(iOS 26.0, *)\n'+t)
open('/tmp/AppWindow.swift','w').write(s[:i]+s[j:])
P
sed -i "" "s/private(set) var/var/" $K/Apps/MusicApp.swift
FILES="$(cat Preview/files.txt | sed "s#^#$K/#")"
swiftc -swift-version 5 -parse-as-library -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios26.0-simulator $FILES /tmp/AppWindow.swift /tmp/Bits.swift /tmp/Studio.swift Preview/Stubs.swift -o $A/P > shots/log.txt 2>&1
if [ $? -eq 0 ]; then
cp $K/Icons/*.png $A/
cat > $A/Info.plist <<'I'
<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>k.preview</string><key>CFBundleExecutable</key><string>P</string><key>CFBundleName</key><string>P</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1</string><key>MinimumOSVersion</key><string>26.0</string><key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array><key>UILaunchScreen</key><dict/><key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array></dict></plist>
I
codesign -s - $A
xcrun simctl list devices available | grep -E "iPad|iPhone" | head -30
shoot() { SIMCTL_CHILD_KSCREEN=$2 xcrun simctl launch --terminate-running-process $1 k.preview; sleep ${4:-4}; xcrun simctl io $1 screenshot --type=jpeg shots/$3.jpg; sips -Z 1100 shots/$3.jpg >/dev/null; }
IPAD=$(xcrun simctl list devices available | grep -E "iPad Pro 11|iPad Air 11" | head -1 | grep -oE "[0-9A-F-]{36}")
PHONE=$(xcrun simctl list devices available | grep -E "iPhone 1[67]" | head -1 | grep -oE "[0-9A-F-]{36}")
xcrun simctl boot $IPAD; xcrun simctl boot $PHONE; xcrun simctl bootstatus $IPAD; xcrun simctl bootstatus $PHONE
xcrun simctl install $IPAD $A; xcrun simctl install $PHONE $A; 
source Preview/shots.sh
fi
git config user.name preview; git config user.email preview@localhost; git checkout -q --orphan ui-shots; git rm -rfq --cached .; git add -f shots; git commit -qm shots; git push -qf origin ui-shots
