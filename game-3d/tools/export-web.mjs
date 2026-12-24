import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const project=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const output=path.resolve(project,'../public/fight-club');
const exe=process.argv[2]||process.env.GODOT_EXE||'godot';
const version=spawnSync(exe,['--version'],{encoding:'utf8'});
if(version.error)throw new Error('Godot executable not found. Install Godot 4.5+ stable and matching Web export templates, then pass the executable path as the first argument.');
if(version.status!==0)throw new Error('Godot version check failed.');
if(!/^4\.(?:[5-9]|\d{2,})\..*stable/m.test(version.stdout))throw new Error('Expected Godot 4.5+ stable. Found: '+version.stdout.trim());
console.log('Godot:',version.stdout.trim());
function run(args){
 const result=spawnSync(exe,['--headless','--path',project,...args],{encoding:'utf8',maxBuffer:32*1024*1024});
 if(result.stdout)process.stdout.write(result.stdout);
 if(result.stderr)process.stderr.write(result.stderr);
 if(result.error||result.status!==0||/SCRIPT ERROR|Parse Error|Failed to load script/.test((result.stdout??'')+(result.stderr??''))){
  throw new Error('Godot command failed: '+args.join(' '));
 }
}
run(['--editor','--import']);
run(['--script','res://tests/smoke.gd']);
run(['--script','res://tests/caricature.gd']);
fs.mkdirSync(output,{recursive:true});
run(['--export-release','Web',path.join(output,'index.html')]);
for(const name of ['index.html','index.js','index.wasm','index.pck']){
 const file=path.join(output,name);
 if(!fs.existsSync(file)||fs.statSync(file).size===0)throw new Error('Missing or empty Web export: '+name);
}
console.log('Web export generated in '+output+'. Run node game-3d/tests/web-smoke.mjs for browser verification and screenshots.');
