#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

: "${RELEASE_TAG:?Missing release tag}"
python3 Scripts/release_version.py check-tag "$RELEASE_TAG"

release="$PWD/build/release"
archive="$release/MGHolidayAlarm.xcarchive"
mkdir -p "$release/ipa"
staging=$(mktemp -d "${TMPDIR:-/tmp}/holiday-unsigned.XXXXXX")
trap 'rm -rf "$staging"' EXIT
ipa="MGHolidayAlarm-${RELEASE_TAG}-unsigned.ipa"
rm -f "$release/ipa/$ipa"
rm -rf "$archive"

xcodebuild -project MGHolidayAlarm.xcodeproj -scheme MGHolidayAlarm \
  -configuration Release -destination 'generic/platform=iOS' \
  -xcconfig Config/Version.xcconfig -archivePath "$archive" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO archive

mkdir -p "$staging/Payload"
/usr/bin/ditto "$archive/Products/Applications/MGHolidayAlarm.app" \
  "$staging/Payload/MGHolidayAlarm.app"
/usr/bin/ditto -c -k --keepParent "$staging/Payload" "$staging/$ipa"

python3 - "$staging/$ipa" <<'PY'
import plistlib, subprocess, sys, zipfile
sys.path.insert(0, 'Scripts')
from release_version import read_config

expected = read_config('Config/Version.xcconfig')
app = 'Payload/MGHolidayAlarm.app'
widget = f'{app}/PlugIns/AlarmWidgetExtension.appex'
with zipfile.ZipFile(sys.argv[1]) as package:
    for bundle in (app, widget):
        info = plistlib.loads(package.read(f'{bundle}/Info.plist'))
        actual = (info.get('CFBundleShortVersionString'), info.get('CFBundleVersion'))
        if actual != expected:
            raise SystemExit(f'{bundle}: version {actual} does not match {expected}')
        binary = f'{bundle}/{info["CFBundleExecutable"]}'
        package.getinfo(binary)
        signature = subprocess.run(['/usr/bin/codesign', '-d', f'{sys.argv[1].rsplit("/", 1)[0]}/{bundle}'],
                                   capture_output=True, text=True)
        if signature.returncode == 0 or 'code object is not signed at all' not in signature.stderr:
            raise SystemExit(f'Expected an unsigned bundle: {bundle}\n{signature.stderr}')
    if any('/_CodeSignature/' in name or name.endswith('/embedded.mobileprovision')
           for name in package.namelist()):
        raise SystemExit('Unexpected signing material in IPA')
print(f'Verified unsigned application and widget: {expected[0]} ({expected[1]})')
PY

mv "$staging/$ipa" "$release/ipa/$ipa"
