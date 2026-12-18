#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."

: "${RUNNER_TEMP:?Run on a disposable macOS runner}"
: "${IOS_CERTIFICATE_BASE64:?Missing distribution certificate}"
: "${IOS_CERTIFICATE_PASSWORD?Missing certificate password (may be empty)}"
: "${IOS_APP_PROFILE_BASE64:?Missing app profile}"
: "${IOS_WIDGET_PROFILE_BASE64:?Missing widget profile}"
: "${IOS_TEAM_ID:?Missing team ID}"
: "${RELEASE_TAG:?Missing release tag}"
python3 Scripts/release_version.py check-tag "$RELEASE_TAG"

SIGNING_DIR=$(mktemp -d "$RUNNER_TEMP/holiday-signing.XXXXXX")
export SIGNING_DIR
KEYCHAIN="$SIGNING_DIR/release.keychain-db"
KEYCHAIN_PASSWORD=$(uuidgen)
export ORIGINAL_KEYCHAINS
ORIGINAL_KEYCHAINS=$(security list-keychains -d user)
cleanup() {
  python3 - <<'PY'
import os, pathlib, shlex, subprocess
root = pathlib.Path(os.environ['SIGNING_DIR'])
manifest = root / 'installed-profiles.txt'
if manifest.exists():
    for path in manifest.read_text().splitlines():
        pathlib.Path(path).unlink(missing_ok=True)
subprocess.run(['security', 'list-keychains', '-d', 'user', '-s',
                *shlex.split(os.environ['ORIGINAL_KEYCHAINS'])], check=False)
PY
  security delete-keychain "$KEYCHAIN" >/dev/null 2>&1 || true
  rm -rf "$SIGNING_DIR"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

python3 - <<'PY'
import base64, datetime, os, pathlib, plistlib, subprocess, sys
sys.path.insert(0, 'Scripts')
from release_version import read_config
root = pathlib.Path(os.environ['SIGNING_DIR'])
(root / 'certificate.p12').write_bytes(base64.b64decode(os.environ['IOS_CERTIFICATE_BASE64'], validate=True))
profile_dir = pathlib.Path.home() / 'Library/Developer/Xcode/UserData/Provisioning Profiles'
profile_dir.mkdir(parents=True, exist_ok=True)
profiles = {}
assignments = []
manifest = root / 'installed-profiles.txt'
for product, key in [('MGHolidayAlarm', 'IOS_APP_PROFILE_BASE64'),
                     ('AlarmWidgetExtension', 'IOS_WIDGET_PROFILE_BASE64')]:
    raw = base64.b64decode(os.environ[key], validate=True)
    source = root / f'{product}.mobileprovision'
    source.write_bytes(raw)
    info = plistlib.loads(subprocess.check_output(['security', 'cms', '-D', '-i', str(source)]))
    if os.environ['IOS_TEAM_ID'] not in info['TeamIdentifier']:
        raise SystemExit('Provisioning profile team does not match IOS_TEAM_ID')
    if info['ExpirationDate'] <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None):
        raise SystemExit('Provisioning profile has expired')
    entitlement = info['Entitlements']
    if info.get('ProvisionedDevices') or info.get('ProvisionsAllDevices') or entitlement.get('get-task-allow'):
        raise SystemExit('Use App Store Connect distribution profiles, not development/ad-hoc profiles')
    if 'group.com.chiefsecurities.mgholidayalarm' not in entitlement.get('com.apple.security.application-groups', []):
        raise SystemExit('Both profiles must include the shared App Group')
    bundle_id = entitlement['application-identifier'].split('.', 1)[1]
    if '*' in bundle_id:
        raise SystemExit('Explicit App IDs are required')
    destination = profile_dir / f"{info['UUID']}.mobileprovision"
    if destination.exists():
        raise SystemExit('Profile already installed; refusing to overwrite runner state')
    with manifest.open('a') as output:
        output.write(str(destination) + '\n')
    destination.write_bytes(raw)
    profiles[bundle_id] = info['UUID']
    assignments.append(f"PROFILE_{product} = {info['UUID']}")
if len(profiles) != 2:
    raise SystemExit('App and widget need different provisioning profiles')
team = os.environ['IOS_TEAM_ID']
if not team.isalnum():
    raise SystemExit('Invalid team ID')
config = pathlib.Path('Config/Version.xcconfig').resolve()
(root / 'Signing.xcconfig').write_text(
    f'#include "{config}"\nCODE_SIGN_STYLE = Manual\nCODE_SIGN_IDENTITY = Apple Distribution\n'
    f'DEVELOPMENT_TEAM = {team}\nPROVISIONING_PROFILE_SPECIFIER = $(PROFILE_$(PRODUCT_NAME))\n'
    + '\n'.join(assignments) + '\n')
(root / 'ExportOptions.plist').write_bytes(plistlib.dumps({
    'method': 'app-store-connect', 'destination': 'export', 'teamID': team,
    'signingStyle': 'manual', 'signingCertificate': 'Apple Distribution',
    'provisioningProfiles': profiles, 'manageAppVersionAndBuildNumber': False,
    'stripSwiftSymbols': True,
}))
PY

security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security import "$SIGNING_DIR/certificate.p12" -k "$KEYCHAIN" \
  -P "$IOS_CERTIFICATE_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security >/dev/null
security set-key-partition-list -S apple-tool:,apple:,codesign: -s \
  -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN" >/dev/null
python3 - "$KEYCHAIN" <<'PY'
import os, shlex, subprocess, sys
subprocess.run(['security', 'list-keychains', '-d', 'user', '-s', sys.argv[1],
                *shlex.split(os.environ['ORIGINAL_KEYCHAINS'])], check=True)
PY

mkdir -p build/release
xcodebuild -project MGHolidayAlarm.xcodeproj -scheme MGHolidayAlarm \
  -configuration Release -destination 'generic/platform=iOS' \
  -xcconfig "$SIGNING_DIR/Signing.xcconfig" \
  -archivePath "$PWD/build/release/MGHolidayAlarm.xcarchive" \
  -derivedDataPath "$RUNNER_TEMP/ReleaseDerivedData" archive
xcodebuild -exportArchive -archivePath "$PWD/build/release/MGHolidayAlarm.xcarchive" \
  -exportPath "$PWD/build/release/ipa" -exportOptionsPlist "$SIGNING_DIR/ExportOptions.plist"

python3 - <<'PY'
import pathlib, plistlib, sys, zipfile
sys.path.insert(0, 'Scripts')
from release_version import read_config
expected = read_config('Config/Version.xcconfig')
archive = pathlib.Path('build/release/MGHolidayAlarm.xcarchive/Products/Applications')
paths = list(archive.glob('*.app/Info.plist')) + list(archive.glob('*.app/PlugIns/*.appex/Info.plist'))
def verify(data):
    info = plistlib.loads(data)
    actual = (info.get('CFBundleShortVersionString'), info.get('CFBundleVersion'))
    if actual != expected:
        raise SystemExit(f'Artifact version mismatch: {actual} != {expected}')
if len(paths) != 2:
    raise SystemExit('Expected one application and one embedded widget')
for path in paths:
    verify(path.read_bytes())
ipas = list(pathlib.Path('build/release/ipa').glob('*.ipa'))
if len(ipas) != 1:
    raise SystemExit('Expected exactly one exported IPA')
with zipfile.ZipFile(ipas[0]) as package:
    import re
    entries = [name for name in package.namelist() if re.fullmatch(
        r'Payload/[^/]+\.app/(?:PlugIns/[^/]+\.appex/)?Info\.plist', name)]
    if len(entries) != 2:
        raise SystemExit('Exported IPA is missing the app or widget')
    for entry in entries:
        verify(package.read(entry))
print(f'Verified application and widget: {expected[0]} ({expected[1]})')
PY