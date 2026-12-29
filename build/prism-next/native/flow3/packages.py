"""Build installed-system updates from the verified Flow 3 staging root and locked RC6 payload."""
from pathlib import Path
import re, shutil, subprocess as sp, tempfile
from hashlib import md5, sha256

root = Path('/renew/root')
old = Path('old/usr/share/prismos-native/debs')
out = Path('native/debs')
out.mkdir(parents=True, exist_ok=True)
assert Path('ok').exists()
for name in 'branding settings installs proton shell welcome recovery remote startup setup edgewidgets voice report desktop ui files'.split():
    pkg = 'prismos-' + name
    with tempfile.TemporaryDirectory() as tmp:
        d = Path(tmp)
        meta = d/'DEBIAN'
        source = list(old.glob(pkg+'_*.deb'))
        if source:
            sp.run(['dpkg-deb','-R',source[0],tmp],check=True)
        else:
            # Reconstitute only package-owned paths from the clean image root.
            meta.mkdir()
            info = root/'var/lib/dpkg/info'
            fields = sp.check_output(['chroot',root,'dpkg-query','-s',pkg],text=True)
            assert 'Status: install ok installed' in fields
            fields = re.sub(r'^(?:Status|Conffiles|Config-Version|Triggers-Pending|Triggers-Awaited):[^\n]*(?:\n [^\n]*)*\n','',fields,flags=re.M)
            (meta/'control').write_text(fields)
            for f in info.glob(pkg+'.*'):
                if f.suffix != '.list':
                    shutil.copy2(f,meta/f.suffix[1:])
            for line in (info/(pkg+'.list')).read_text().splitlines():
                path = line.lstrip('/')
                src = root/path
                if path.startswith('usr/share/doc/') and not src.exists():
                    continue
                if src.is_dir() and not src.is_symlink():
                    continue
                (d/path).parent.mkdir(parents=True,exist_ok=True)
                shutil.copy2(src,d/path,follow_symlinks=False)
        extra = {'branding':['etc/dracut.conf.d/42-prismos-storage.conf','usr/share/plymouth/themes/prismos/prismos.script','usr/lib/dracut/modules.d/99prismos-boot-optional/module-setup.sh'],
                 'welcome':['usr/bin/prismos-welcome']}
        for path in extra.get(name,[])+[line.split()[1] for line in Path('/renew/region.sha256').read_text().splitlines() if (d/line.split()[1]).is_file()]:
            (d/path).parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(root/path,d/path)
        if name=='branding':
            file=meta/'conffiles'
            line='/etc/dracut.conf.d/42-prismos-storage.conf'
            if line not in file.read_text():
                with file.open('a') as stream: print(line,file=stream)
        overlay = Path('overlay') / name
        if overlay.exists():
            shutil.copytree(overlay, d, dirs_exist_ok=True, symlinks=True)
            for f in (overlay/'etc').rglob('*'):
                if f.is_file():
                    line = '/' + str(f.relative_to(overlay))
                    conf = meta/'conffiles'
                    if line not in conf.read_text().splitlines():
                        with conf.open('a') as stream:
                            print(line, file=stream)
        if name == 'settings':
            # The installed amd64 library and Steam's i386 copy must match.
            lib = Path('/out/beta-1695/libgpg-error0_1.62-2_i386.deb')
            if sha256(lib.read_bytes()).hexdigest() != 'f4245ea96a490f63e32719378280e5eb9457f9b2381528a4f59b2c729e2aeb0a':
                raise ValueError('Unexpected Steam compatibility library')
            dest = d/'usr/share/prismos/steam'
            dest.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(lib, dest/lib.name)
            (dest/lib.name).chmod(0o644)
        ctl=meta/'control'
        if name == 'shell' and 'qml6-module-qtmultimedia' not in ctl.read_text():
            ctl.write_text(ctl.read_text().replace('Depends: ', 'Depends: qml6-module-qtmultimedia, ', 1))
        ctl.write_text(re.sub(r'^Version: (.+)$',r'Version: \1+flow3+r1700',ctl.read_text(),flags=re.M))
        with (meta/'md5sums').open('w') as sums:
            for f in sorted(d.rglob('*')):
                path=str(f.relative_to(d))
                if not path.startswith(('DEBIAN/','etc/')) and f.is_file() and not f.is_symlink():
                    print(md5(f.read_bytes()).hexdigest(),path,sep='  ',file=sums)
        arch=re.search(r'^Architecture: (.+)$',ctl.read_text(),re.M)[1]
        sp.run(['dpkg-deb','--root-owner-group','-Zzstd','-z6','-b',tmp,out/(pkg+'_'+arch+'.deb')],check=True)
for name in ['cooler','rdp']:
    shutil.copy2(next(Path('/renew/media/pool/optional',name).glob('prismos-'+name+'_*.deb')),out/('prismos-'+name+'_amd64.deb'))
for pkg in ['libplymouth5','plymouth','plymouth-label','dracut','dracut-core','dracut-install']:
    f=next(Path('/renew/dl').glob(pkg+'_*.deb'))
    shutil.copy2(f,out/(pkg+'_'+f.name.split('_')[-1]))
full=Path('full/debs')
full.mkdir(parents=True,exist_ok=True)
for src in (old,out):
    for f in src.glob('*.deb'):
        if f.name!='prismos-base_all.deb':
            shutil.copy2(f,full/f.name)
