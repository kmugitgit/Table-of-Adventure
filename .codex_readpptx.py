import zipfile,xml.etree.ElementTree as E,sys
ns={'a':'http://schemas.openxmlformats.org/drawingml/2006/main','p':'http://schemas.openxmlformats.org/presentationml/2006/main'}
for f in sys.argv[1:]:
 print('\nFILE:',f)
 z=zipfile.ZipFile(f); root=E.fromstring(z.read('ppt/presentation.xml')); s=root.find('.//p:sldSz',ns); print('size',s.attrib,'slides',len(root.findall('.//p:sldId',ns)))
 for n in sorted([x for x in z.namelist() if x.startswith('ppt/slides/slide') and x.endswith('.xml')]):
  r=E.fromstring(z.read(n)); texts=[t.text or '' for t in r.findall('.//a:t',ns)]; print(n,' | '.join(texts))
