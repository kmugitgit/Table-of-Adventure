import fs from 'node:fs/promises';
import { pathToFileURL } from 'node:url';
const { Presentation } = await import(pathToFileURL('C:/Program Files/WindowsApps/OpenAI.CodexPrimaryRuntime.v26-1123-915-0_26.1123.915.0_x64__3k8sg7r9htsxt/dependencies/node/node_modules/@oai/artifact-tool/dist/artifact_tool.mjs'));
const files=[String.raw`C:\Users\goldm\Downloads\(게임프로그래밍) 2026 MD_EXPO_포스터_예제.pptx`,String.raw`C:\Users\goldm\Downloads\(게임프로그래밍) 2026 MD_EXPO_포스터.pptx`];
for(let f=0;f<files.length;f++){
 const p=await Presentation.load(files[f]);
 console.log('loaded',f,p.slides.items.length);
 for(let i=0;i<p.slides.items.length;i++){
  const b=await p.export({slide:p.slides.items[i],format:'png',scale:0.3});
  await fs.writeFile(`.codex-build/source-${f}-${i+1}.png`,new Uint8Array(await b.arrayBuffer()));
 }
 const ins=await p.inspect({kind:'slide,textbox,shape,image',maxChars:20000});
 await fs.writeFile(`.codex-build/inspect-${f}.json`,JSON.stringify(ins,null,2));
}
