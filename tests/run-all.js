// Runs every test file (t*.js) against ../index.html and stops with an error if any check fails.
// Usage:  cd tests && npm install && npx playwright install chromium && npm test
const {spawnSync}=require('child_process'),fs=require('fs'),path=require('path');
const out=path.join(__dirname,'out');fs.mkdirSync(out,{recursive:true});   // screenshots and test files go here
const files=fs.readdirSync(__dirname).filter(f=>/^t\w*\.js$/.test(f)).sort();
let failed=0,passed=0;const bad=[];
for(const f of files){
  let res,txt='';
  for(let attempt=1;attempt<=2;attempt++){   // the first-run administrator setup is occasionally slow: try a file twice
    res=spawnSync(process.execPath,[path.join(__dirname,f)],{cwd:out,encoding:'utf8',timeout:600000});txt=(res.stdout||'')+(res.stderr||'');
    if(/(\d+) passed, 0 failed/.test(txt))break;
  }
  const m=/(\d+) passed, (\d+) failed/.exec(txt);const p=m?+m[1]:0,fl=m?+m[2]:1;passed+=p;failed+=fl;
  console.log(`${fl?'✘':'✔'} ${f}: ${m?`${p} passed, ${fl} failed`:'did not finish'}`);
  if(fl){bad.push(f);console.log(txt.split('\n').filter(l=>/^FAIL|Error/.test(l)).join('\n'))}
}
console.log(`\nTotal: ${passed} passed, ${failed} failed${bad.length?' ('+bad.join(', ')+')':''}`);
process.exit(failed?1:0);
