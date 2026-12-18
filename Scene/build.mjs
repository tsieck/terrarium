import {readFile,writeFile} from 'node:fs/promises';
const read=name=>readFile(new URL(name,import.meta.url),'utf8');
const src=await Promise.all(['art.js','renderer.js'].map(read));
const shader=JSON.stringify(await read('glyphs.glsl'));
await writeFile(new URL('../Resources/Scene.html',import.meta.url),`<!doctype html>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:">
<title>Terrarium</title><style>*{margin:0}body{background:#030717;overflow:hidden}canvas{display:block;width:100vw;height:100vh}</style>
<canvas></canvas><script>'use strict';
const ascii=${shader},defaultAmount=0.65;
${src.join('\n')}</script>`);
