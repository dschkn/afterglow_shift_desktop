"""Inspect Universal 2 bundle and verify each ad-hoc CodeDirectory's code-page hashes.
This is structural/integrity validation, NOT execution on macOS or Apple notarization.
"""
import sys,zipfile,struct,plistlib,hashlib
from pathlib import Path
with zipfile.ZipFile(sys.argv[1]) as z:
 assert z.testzip() is None
 prefix='AFTERGLOW SHIFT.app/Contents/'
 info=plistlib.loads(z.read(prefix+'Info.plist'))
 name=prefix+'MacOS/'+info['CFBundleExecutable'];data=z.read(name)
 assert (z.getinfo(name).external_attr>>16)&0o111,'Executable permission absent'
 magic,count=struct.unpack_from('>II',data)
 assert magic==0xcafebabe and count==2
 architectures=[]
 for i in range(count):
  cpu,sub,offset,size,align=struct.unpack_from('>IIIII',data,8+i*20)
  architectures.append(cpu);m=data[offset:offset+size]
  assert struct.unpack_from('<I',m)[0]==0xfeedfacf
  ncmds=struct.unpack_from('<I',m,16)[0];pos=32;sig=None
  for _ in range(ncmds):
   cmd,length=struct.unpack_from('<II',m,pos)
   if cmd==0x1d:
    sigoff,siglen=struct.unpack_from('<II',m,pos+8);sig=m[sigoff:sigoff+siglen]
   pos+=length
  assert sig is not None
  magic,length,entries=struct.unpack_from('>III',sig)
  assert magic==0xfade0cc0
  verified=0
  for j in range(entries):
   kind,off=struct.unpack_from('>II',sig,12+j*8)
   if kind not in (0,0x1000):continue
   cd=sig[off:];magic,length,version,flags,hashoff,ident,nspecial,nslots,limit=struct.unpack_from('>9I',cd)
   assert magic==0xfade0c02 and flags&2
   hashsize,hashtype,platform,pageshift=struct.unpack_from('4B',cd,36)
   digest={1:hashlib.sha1,2:hashlib.sha256,3:hashlib.sha256,4:hashlib.sha384}[hashtype]
   page=1<<pageshift
   for k in range(nslots):
    expected=cd[hashoff+k*hashsize:hashoff+(k+1)*hashsize]
    actual=digest(m[k*page:min((k+1)*page,limit)]).digest()[:hashsize]
    assert expected==actual,(hex(cpu),k)
   verified+=nslots
  assert verified>0
  print(hex(cpu),': ad-hoc signature present;',verified,'code-page hashes verified')
 assert set(architectures)=={0x1000007,0x100000c}
 assert info['NSHighResolutionCapable'] is True
 assert info['CFBundleIdentifier']=='online.boatbehind.afterglowshift'
 assert len(z.read(prefix+'Resources/AFTERGLOW SHIFT.pck'))>30_000_000
 assert prefix+'_CodeSignature/CodeResources' in z.namelist()
 print('Universal 2 bundle: PASS; targets:',info['LSMinimumSystemVersionByArchitecture'])
 print('Archive integrity: PASS. Execution/Gatekeeper/notarization: NOT tested.')
