"""Build and check a local Afterglow community disk image on macOS."""
import argparse
from contextlib import contextmanager
from hashlib import sha256
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
from tempfile import TemporaryDirectory

from ds_store import DSStore
from mac_alias import Alias, Bookmark, kBookmarkPath

HERE = Path(__file__).resolve().parent
APP = 'Afterglow.app'
ICON = 'Contents/Resources/AppIcon.icns'
ART = '.background/Afterglow.tiff'
LOCATIONS = {APP: (166, 176), 'Applications': (494, 176)}
WINDOW = '{{180, 128}, {660, 462}}'


def check(ok, message):
    if not ok:
        raise SystemExit(message)


def run(*args):
    subprocess.run(args, check=True)


def check_app(app):
    info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
    check(app.name == APP and info['CFBundleIdentifier'] == 'io.github.leslie0319.Afterglow'
          and info['CFBundleExecutable'] == 'Afterglow', 'Expected the community Afterglow.app')
    check(not any(p.is_symlink() for p in app.rglob('*')), 'Unexpected link in application')
    run('codesign', '--verify', '--deep', '--strict', app)


@contextmanager
def mounted(image, readonly=False):
    flags = ['-readonly'] if readonly else []
    result = subprocess.check_output(['hdiutil', 'attach', image, '-nobrowse',
                                      '-noautoopen', '-plist', *flags])
    devices = plistlib.loads(result)['system-entities']
    try:
        root, = [Path(d['mount-point']) for d in devices if 'mount-point' in d]
        check(root.parent == Path('/Volumes') and root.is_mount(), 'Unexpected mount location')
        yield root
    finally:
        run('hdiutil', 'detach', devices[0]['dev-entry'])


def populate(root, app, tmp):
    run('ditto', app, root / APP)
    (root / 'Applications').symlink_to('/Applications')
    shutil.copyfile(app / ICON, root / '.VolumeIcon.icns')
    run('xcrun', 'SetFile', '-a', 'C', root)

    art = root / ART
    art.parent.mkdir()
    run('tiffutil', '-cathidpicheck', tmp / 'Background-1.tiff', tmp / 'Background-2.tiff',
        '-out', art)
    alias = Alias.for_file(str(art))
    bookmark = Bookmark.for_file(str(art))
    with DSStore.open(str(root / '.DS_Store'), 'w+') as ds:
        ds['.']['vSrn'] = (b'long', 1)
        ds['.']['vstl'] = (b'type', b'icnv')
        ds['.']['bwsp'] = dict(WindowBounds=WINDOW, ShowSidebar=False, ShowToolbar=False,
                               ShowStatusBar=False, ShowPathbar=False, ShowTabView=False,
                               ContainerShowSidebar=False, SidebarWidth=0)
        ds['.']['icvp'] = dict(viewOptionsVersion=1, backgroundType=2,
                               backgroundImageAlias=alias.to_bytes(), arrangeBy='none',
                               backgroundColorRed=0.05, backgroundColorGreen=0.05,
                               backgroundColorBlue=0.05, gridOffsetX=0.0, gridOffsetY=0.0,
                               gridSpacing=100.0, iconSize=116.0, labelOnBottom=True,
                               showIconPreview=True, showItemInfo=False, textSize=13.0,
                               scrollPositionX=0.0, scrollPositionY=0.0)
        ds['.']['pBBk'] = bookmark
        for name, position in LOCATIONS.items():
            ds[name]['Iloc'] = position


def validate(image, app, tmp):
    run('hdiutil', 'verify', '-quiet', image)
    with mounted(image, readonly=True) as root:
        check(os.statvfs(root).f_flag & os.ST_RDONLY, 'Writable disk image')
        visible = {item.name for item in root.iterdir() if not item.name.startswith('.')}
        check(visible == LOCATIONS.keys(), f'Unexpected disk contents: {visible}')
        check(os.readlink(root / 'Applications') == '/Applications', 'Missing Applications link')
        check((root / '.VolumeIcon.icns').read_bytes() == (app / ICON).read_bytes(), 'Volume icon')
        with DSStore.open(str(root / '.DS_Store'), 'r') as ds:
            check(ds['.']['bwsp']['WindowBounds'] == WINDOW, 'Incorrect window dimensions')
            check(ds['.']['pBBk'][kBookmarkPath] == ART.split('/'), 'Incorrect bookmark')
            alias = Alias.from_bytes(ds['.']['icvp']['backgroundImageAlias'])
            check(alias.target.cnid == (root / ART).stat().st_ino, 'Background missing')
            for name, position in LOCATIONS.items():
                check(ds[name]['Iloc'] == position, 'Unexpected position for ' + name)
        # Simulate a drag copy without touching the user's Applications folder.
        installed = tmp / 'Applications' / APP
        run('ditto', root / APP, installed)
        check_app(installed)
        run('diff', '-qr', app, installed)
    print('Verified read-only image, Finder layout, copy and nested code signatures.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('app', type=Path)
    parser.add_argument('output', type=Path, help='New directory for the DMG and proof')
    args = parser.parse_args()
    app = args.app.resolve()
    out = args.output.resolve()
    check_app(app)
    check(not out.exists() and app not in out.parents, 'Use a new output directory outside the app')
    out.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out.parent) as folder:
        tmp = Path(folder)
        result = tmp / 'result'
        result.mkdir()
        dmg = result / 'Afterglow-Local.dmg'
        run('xcrun', 'swiftc', '-O', HERE / 'Artwork.swift', '-o', tmp / 'art')
        run(tmp / 'art', tmp, app)
        raw = tmp / 'writable.dmg'
        run('hdiutil', 'create', '-size', '40m', '-fs', 'HFS+', '-volname', 'Afterglow',
            '-layout', 'SPUD', raw)
        with mounted(raw) as root:
            populate(root, app, tmp)
        run('hdiutil', 'convert', raw, '-format', 'UDZO', '-imagekey', 'zlib-level=9', '-o', dmg)
        validate(dmg, app, tmp)
        (result / 'SHA256SUMS').write_text(f'{sha256(dmg.read_bytes()).hexdigest()}  {dmg.name}\n')
        (tmp / 'Layout.png').rename(result / 'Layout.png')
        result.rename(out)
        print(out / dmg.name)


if __name__ == '__main__':
    main()
