#!/usr/bin/env python3
"""Prepare a temporary Xcode Cloud checkout. Does not run against the git checkout unless asked.

  --checkout <path>                      unsigned: CODE_SIGNING_ALLOWED=NO everywhere ('Release tests')
  --checkout <path> --mode adhoc         simulator app signed ad hoc ('-'), like the second pass of the
                                         GitHub 'app' job, so QA can install it over an older build and keep
                                         its keychain ('Batch compile')
  --checkout <path> --mode testflight    signing untouched; the Release archive opens the local city games,
                                         what scripts/release/archive.sh sets for RELEASE_CHANNEL=testflight

Every mode is safe to run twice. No mode reads a secret, sets a version or build number, or runs git.
"""
import pathlib, re, sys

MARKERS = ('"buildSettings" = {', 'buildSettings = {')
APP_PBXPROJ = 'Questify.xcodeproj/project.pbxproj'
GLTF_PBXPROJ = 'Vendor/GLTFKit2/GLTFKit2.xcodeproj/project.pbxproj'
LOCAL_MARKER = '// Written by ci_scripts/ci_post_clone.sh on a temporary Xcode Cloud checkout (ad-hoc simulator signing).'
TESTFLIGHT_MARKER = '// Xcode Cloud "TestFlight internal" (ci_scripts/ci_post_clone.sh): RELEASE_CHANNEL=testflight.'


def _blocks(text):
    """Yield (start_of_body, body) for every buildSettings block."""
    cursor = 0
    while cursor < len(text):
        found = [(text.find(marker, cursor), marker) for marker in MARKERS]
        found = [(at, marker) for at, marker in found if at != -1]
        if not found:
            return
        at, marker = min(found)
        start = at + len(marker)
        lines = text[start:].splitlines(keepends=True)
        block = []
        for line in lines:
            block.append(line)
            if line.strip() == '};':
                break
        else:
            raise SystemExit('Unclosed buildSettings block')
        body = ''.join(block)
        yield start, marker, block, body
        cursor = start + len(body)


def _inject(text, settings, skip_if):
    """Insert settings (name, value) at the top of every buildSettings block that lacks skip_if."""
    pieces, cursor = [], 0
    for start, marker, block, body in _blocks(text):
        pieces.append(text[cursor:start])
        if skip_if not in body:
            indent = '\t\t\t\t'
            for line in block:
                stripped = line.lstrip('\t')
                if stripped.strip() not in ('', '};'):
                    indent = line[:len(line) - len(stripped)]
                    break
            if marker.startswith('"'):
                pieces.append(''.join(f'\n{indent}"{name}" = "{value}";' for name, value in settings))
            else:
                pieces.append(''.join(f'\n{indent}{name} = {_quote(value)};' for name, value in settings))
        pieces.append(body)
        cursor = start + len(body)
    pieces.append(text[cursor:])
    return ''.join(pieces)


def _quote(value):
    return value if re.fullmatch(r'[A-Za-z0-9_./]+', value) else f'"{value}"'


def inject_build_settings(text):
    return _inject(text, (('CODE_SIGNING_ALLOWED', 'NO'), ('CODE_SIGNING_REQUIRED', 'NO')), 'CODE_SIGNING_ALLOWED')


def append_xcconfig(path):
    text = path.read_text()
    if 'CODE_SIGNING_ALLOWED' in text:
        return
    suffix = '' if text.endswith('\n') else '\n'
    path.write_text(text + suffix + 'CODE_SIGNING_ALLOWED = NO\nCODE_SIGNING_REQUIRED = NO\n')


def disable_signing(root):
    root = pathlib.Path(root)
    for relative in (APP_PBXPROJ, GLTF_PBXPROJ):
        path = root / relative
        path.write_text(inject_build_settings(path.read_text()))
    for relative in ('Config/Base.xcconfig', 'Config/AppUnitTests.xcconfig'):
        append_xcconfig(root / relative)


def public_team(root):
    """DEVELOPMENT_TEAM as committed in Config/Release.xcconfig (public). Needed for the keychain group prefix."""
    text = (pathlib.Path(root) / 'Config/Release.xcconfig').read_text()
    match = re.search(r'(?m)^DEVELOPMENT_TEAM = ([A-Z0-9]{10})\s*$', text)
    if not match:
        raise SystemExit('error: Config/Release.xcconfig has no DEVELOPMENT_TEAM line; cannot sign the simulator app ad hoc.')
    return match.group(1)


def adhoc_signing(root):
    """The same overrides the GitHub 'app' job passes on its second pass, written into files."""
    root = pathlib.Path(root)
    for relative in (APP_PBXPROJ, GLTF_PBXPROJ, 'Config/Base.xcconfig'):
        if re.search(r'CODE_SIGNING_ALLOWED"? = "?NO', (root / relative).read_text()):
            raise SystemExit(f'error: {relative} already has signing switched off; use a fresh checkout.')
    team = public_team(root)
    local = root / 'Config/Local.xcconfig'
    content = (
        f'{LOCAL_MARKER}\n'
        '// Base.xcconfig includes this file after CODE_SIGN_STYLE = Automatic, so these lines win for the app and the\n'
        '// Live Activity extension. No certificate, profile or secret: "-" is the ad-hoc identity.\n'
        'CODE_SIGNING_ALLOWED = YES\n'
        'CODE_SIGN_IDENTITY = -\n'
        'CODE_SIGN_STYLE = Manual\n'
        f'DEVELOPMENT_TEAM = {team}\n'
        'PROVISIONING_PROFILE_SPECIFIER =\n'
    )
    if local.exists() and not local.read_text().startswith(LOCAL_MARKER):
        raise SystemExit('error: Config/Local.xcconfig exists and was not written by ci_post_clone.sh; not overwriting it.')
    local.write_text(content)
    # GLTFKit2 does not include Base.xcconfig and sets CODE_SIGN_STYLE / DEVELOPMENT_TEAM per target.
    gltf = root / GLTF_PBXPROJ
    text = gltf.read_text()
    text = text.replace('CODE_SIGN_STYLE = Automatic;', 'CODE_SIGN_STYLE = Manual;')
    text = text.replace('DEVELOPMENT_TEAM = "";', f'DEVELOPMENT_TEAM = {team};')
    text = _inject(text, (('CODE_SIGNING_ALLOWED', 'YES'), ('CODE_SIGN_IDENTITY', '-')), 'CODE_SIGN_IDENTITY')
    gltf.write_text(text)
    return team


def testflight_channel(root):
    """RELEASE_CHANNEL=testflight: archive.sh passes QUESTIFY_CITY_GAMES_PREVIEW=YES on its command line.
    Xcode Cloud has no command line, so the temporary checkout's Release layer gets the line instead."""
    path = pathlib.Path(root) / 'Config/Release.xcconfig'
    text = path.read_text()
    if TESTFLIGHT_MARKER in text:
        return
    suffix = '' if text.endswith('\n') else '\n'
    path.write_text(text + suffix + TESTFLIGHT_MARKER + '\nQUESTIFY_CITY_GAMES_PREVIEW = YES\n')


def main(argv):
    usage = 'usage: python3 tools/xcode_cloud_prepare.py --checkout <temporary-ci-checkout> [--mode unsigned|adhoc|testflight]'
    if not argv or argv[0] != '--checkout':
        raise SystemExit(usage)
    if len(argv) == 1:
        raise SystemExit('Refusing to edit the working tree without an explicit checkout path')
    mode = 'unsigned'
    if len(argv) == 4 and argv[2] == '--mode':
        mode = argv[3]
    elif len(argv) != 2:
        raise SystemExit(usage)
    root = argv[1]
    if mode == 'unsigned':
        disable_signing(root)
        print('CODE_SIGNING_ALLOWED=NO on the temporary checkout. No secrets.')
    elif mode == 'adhoc':
        team = adhoc_signing(root)
        print(f'Ad-hoc signing (CODE_SIGN_IDENTITY=-, team {team} from Config/Release.xcconfig) on the temporary checkout. No certificate, no secret.')
    elif mode == 'testflight':
        testflight_channel(root)
        print('QUESTIFY_CITY_GAMES_PREVIEW=YES for the Release archive on the temporary checkout (RELEASE_CHANNEL=testflight). Signing left on.')
    else:
        raise SystemExit(usage)


if __name__ == '__main__':
    main(sys.argv[1:])
