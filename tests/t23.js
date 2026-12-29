const {chromium}=require('playwright');const fs=require('fs');
const PAGE=fs.readFileSync(require('path').join(__dirname,'..','index.html'),'utf8');
const PICK=`try{localStorage.setItem('glm_mode','folder')}catch(e){};window.print=()=>{};window.showDirectoryPicker=async()=>{let h=await navigator.storage.getDirectory();return h.getDirectoryHandle('T23',{create:true})};`;
(async()=>{const b=await chromium.launch();const ctx=await b.newContext({viewport:{width:1280,height:900}});
 await ctx.route('https://app.test/**',r=>r.fulfill({status:200,contentType:'text/html',body:PAGE}));await ctx.route(/^https:\/\/(?!app\.test)/,r=>r.fulfill({status:404,body:''}));await ctx.addInitScript(PICK);
 const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push(e.message));
 let pass=0,fail=0;const T=async(n,f)=>{try{const r=await f();pass++;console.log('PASS',n,r===undefined?'':r)}catch(e){fail++;console.log('FAIL',n,'::',e.message.split('\n')[0])}};
 const ev=(f,a)=>p.evaluate(f,a);
 await p.goto('https://app.test/');await p.waitForTimeout(500);await p.click('button:has-text("Choose data folder")');await p.waitForSelector('#cOk');await p.click('#cOk');await p.waitForFunction(()=>boot==='ready',null,{timeout:20000});
 await p.fill('#suName','Owner');await p.fill('#suUser','admin');await p.fill('#suPass','admin123');await p.fill('#suPass2','admin123');await p.click('button:has-text("Create administrator")');await p.waitForSelector('text=I have written it down');await p.click('button:has-text("I have written it down")');await p.waitForTimeout(800);
 await ev(()=>{for(let i=0;i<40;i++)addDoc('customers',{id:'c'+i,name:['Lakshmi Nair','Ravi Kumar','Anil Kumar Raghavan Pillai','Meera'][i%4]+' '+i,phone:'94470'+String(10000+i),idType:'Aadhaar',idNo:'4521 7788 '+String(9000+i),addr:'C/O: Mony, KAILASAM, NADUVILAKKARA, THEVALAKKARA P O, THEVALAKKARA, PO: Thevalakkara, Dist: Kollam, Kerala - 690524',created:today()});save()});await p.waitForTimeout(600);
 const fit=async()=>ev(()=>{const box=document.querySelector('#view .card.tw'),r=box.getBoundingClientRect(),e=box.querySelector('button');const eb=e.getBoundingClientRect();
   return{w:box.clientWidth,sw:box.scrollWidth,h:Math.round(r.height),vh:innerHeight,vw:innerWidth,editRight:Math.round(eb.right),ov:getComputedStyle(box).overflowY,sticky:getComputedStyle(box.querySelector('thead th')).position}});
 for(const [w,h] of [[1280,900],[400,800]]){
  await T(`customers ${w}px wide: no sideways scrolling, list inside the screen, Edit visible`,async()=>{await p.setViewportSize({width:w,height:h});await ev(()=>{closeModal();location.hash='customers';route()});await p.waitForTimeout(300);const v=await fit();await p.screenshot({path:`cust-${w}.png`});
    if(v.sw>v.w+2||v.h>v.vh||v.ov!=='auto'||v.sticky!=='sticky'||v.editRight>v.vw)throw new Error(JSON.stringify(v));return JSON.stringify(v)});
 }
 await p.setViewportSize({width:1280,height:900});
 await T('customer search: by name, by phone digits, by ID, by address word',async()=>{const n=async q=>{await ev(q=>{state.custQ=q;refresh()},q);return ev(()=>document.querySelectorAll('#view tbody tr').length)};const r=[await n('ravi'),await n('94470 10003'),await n('9007'),await n('kailasam'),await n('zzz')];await ev(()=>{state.custQ='';refresh()});
   if(r[0]!==10||r[1]!==1||r[2]!==1||r[3]!==40||r[4]!==1)throw new Error(r.join());return r.join(',')});
 await T('Edit from the list opens the customer',async()=>{await ev(()=>{location.hash='customers';route()});await p.click('#view tbody tr >> nth=0 >> button:has-text("Edit")');await p.waitForSelector('#cName');const v=await p.inputValue('#cName');await ev(()=>closeModal());if(!v)throw new Error('empty')});
 await T('every page opens without errors; lists that still run off the side',async()=>{const pages=await ev(()=>NAV.map(x=>x[0]));const wide=[];
   for(const k of pages){await ev(k=>{closeModal();location.hash=k;route()},k);await p.waitForTimeout(250);const ws=await ev(()=>[...document.querySelectorAll('#view .card.tw')].filter(b=>b.scrollWidth>b.clientWidth+2).length);if(ws)wide.push(k+':'+ws)}
   if(errs.length)throw new Error(errs.join(' | '));return pages.length+' pages; still wide at 1280px: '+(wide.join(' ')||'none')});
 console.log(`\n${pass} passed, ${fail} failed`,errs);await b.close()})();
