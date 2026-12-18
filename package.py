"""Package only the independent, read-only preference bundle."""
import gzip, hashlib, io, os, plistlib, struct, tarfile, zlib
from pathlib import Path
name = 'STROStatus'
pkg = 'org.allantopwisdom.swaptunestatus'
version = '1.0.0'
out = Path('out')
binary = (out/name).read_bytes()
magic, cpu, sub, kind, cmds = struct.unpack_from('<5I',binary)
assert (magic,cpu,sub&0xffffff,kind)==(0xfeedfacf,0x100000c,2,8)
pos=32
flags=set()
for i in range(cmds):
    cmd, size=struct.unpack_from('<II',binary,pos)
    if cmd==0x32:
        assert struct.unpack_from('<II',binary,pos+8)==(2,16<<16)
        flags.add('ios16')
    if cmd==29:
        off,length=struct.unpack_from('<II',binary,pos+8)
        assert length>0 and off+length<=len(binary)
        flags.add('signed')
    pos+=size
assert flags=={'ios16','signed'} and b'STROStatusController' in binary
assert b'Preferences.framework/Preferences' in binary
stamp=int(os.getenv('SOURCE_DATE_EPOCH','1700000000'))
def icon(scale):
    # Small status meter for the Settings list
    w=29*scale
    def chunk(k,d):return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
    raw=bytearray()
    for y in range(w):
        raw.append(0)
        for x in range(w):
            a,b=(x+.5)/scale,(y+.5)/scale
            visible=max(abs(a-14.5)-8,0)**2+max(abs(b-14.5)-8,0)**2<=6.5**2
            col=(13,83+int(2*b),146+int(b),255) if visible else (0,0,0,0)
            for j,h in enumerate((8,15,11)):
                if 6+6*j<=a<10+6*j and 22-h<=b<22:col=(123,248,218,255) if j==1 else (255,255,255,255)
            raw.extend(col)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,w,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(bytes(raw)))+chunk(b'IEND',b'')
base='Library/PreferenceBundles/'+name+'.bundle/'
info=dict(CFBundleIdentifier=pkg,CFBundleExecutable=name,CFBundleName=name,MinimumOSVersion='16.0',
    CFBundlePackageType='BNDL',CFBundleSupportedPlatforms=['iPhoneOS'],CFBundleVersion=version,
    CFBundleShortVersionString=version,NSPrincipalClass='STROStatusController',CFBundleInfoDictionaryVersion='6.0')
entry=dict(cell='PSLinkCell',label='SwapTune 状态',detail=info['NSPrincipalClass'],bundle=name,icon='icon.png',isController=True)
data={base+name:binary,base+'Info.plist':plistlib.dumps(info),
      'Library/PreferenceLoader/Preferences/'+name+'.plist':plistlib.dumps(dict(entry=entry))}
for i in (1,2,3):
    data[base+'icon'+('' if i==1 else '@%dx'%i)+'.png']=icon(i)
control=f"""Package: {pkg}
Name: SwapTune Status (Read Only)
Version: {version}
Architecture: iphoneos-arm64e
Section: Utilities
Maintainer: allantopwisdom-cell
Depends: preferenceloader, firmware (>= 16.0)
Installed-Size: {sum((len(d)+1023)//1024 for d in data.values())+6}
Description: Independent read-only status pane for SwapTune. No daemon or changes to existing files.
"""
def tar(files):
    buf=io.BytesIO()
    dirs={str(d) for p in files for d in Path(p).parents}
    with tarfile.open(fileobj=buf,mode='w',format=tarfile.USTAR_FORMAT) as t:
        for p in sorted(dirs)+sorted(files):
            e=tarfile.TarInfo('.' if p=='.' else './'+p)
            e.mtime=stamp
            e.uname=e.gname='root'
            e.mode=0o755 if p in dirs or p==base+name else 0o644
            if p in dirs:e.type=tarfile.DIRTYPE
            d=files.get(p,b'')
            e.size=len(d)
            t.addfile(e,io.BytesIO(d))
    return gzip.compress(buf.getvalue(),mtime=0)
deb=bytearray(b'!<arch>\n')
for k,d in [('debian-binary',b'2.0\n'),('control.tar.gz',tar({'control':control.encode()})),('data.tar.gz',tar(data))]:
    head=f'{k:<16}{stamp:<12}{0:<6}{0:<6}{"100644":<8}{len(d):<10}`\n'.encode()
    assert len(head)==60
    deb+=head+d+b'\n'*(len(d)%2)
file=out/f'{pkg}_{version}_iphoneos-arm64e.deb'
file.write_bytes(deb)
line=hashlib.sha256(deb).hexdigest()+'  '+file.name+'\n'
(out/'SHA256SUMS').write_text(line)
print(line)
