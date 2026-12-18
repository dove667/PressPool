'use strict';
const $ = id => document.getElementById(id);
const esc = value => String(value??'').replace(/[&<>"']/g, c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const reportNames=['Reception bylines','Event coverage','Television rights','Clearance queue','Version lineage','Contributor activity','Exact grant check','Technical shortlist'];
const stamp = s => new Date(s.replace(' ','T')+'Z').toLocaleString('en-GB',{day:'2-digit',month:'short',year:'numeric',hour:'2-digit',minute:'2-digit',timeZone:'UTC',hourCycle:'h23'}).replace(',',' ·');
let catalog, results, lastFilters, lastInsert;
let view='grid', activeQuery='q1', currentPage='', rightsRequest=0, reportRequest=0;
const practice=new URLSearchParams(location.search).get('practice')==='1';
let guided=practice, exactGrant=null;
if(practice)activeQuery='q7';

function openCheck(){
  activeQuery='q7';
  if(currentPage==='sql')runReport(activeQuery);
  else location.hash='sql';
  window.scrollTo(0,0);
}
function demoRights(){
  $('outlet').value='1';
  $('use').value='2';
  $('status').value='active';
  $('clock').value='2026-11-18T10:00';
  $('notice').hidden=true;
  view='grid';
  if(currentPage==='rights')search();
  else location.hash='rights';
  window.scrollTo(0,0);
}
function defaultFilters(params){
  return params && params.get('outlet_id')==='1' && params.get('use_category_id')==='2' &&
    params.get('status')==='active' && params.get('at')==='2026-11-18T10:00';
}
function paintGuide(){
  $('coach').hidden=!guided;
  document.body.classList.toggle('guided',guided);
  $('coachToggle').textContent=guided?'收起指引':'Guide';
  $('coachToggle').setAttribute('aria-expanded',guided);
  if(!guided)return;
  function hint(title,body,action,go){
    $('coachTitle').textContent=title;
    $('coachBody').textContent=body;
    $('coachNext').textContent=action;
    $('coachNext').hidden=!go;
    $('coachNext').onclick=go||null;
  }
  if(currentPage==='sql' && activeQuery==='q7'){
    if(exactGrant===null)return hint('正在运行 Q7','在查询结果中找到最后一列 exact_grant。','');
    if(exactGrant)return hint('第 4 步　核验通过 · 原图已获电视授权',
      '最后一列为 1，三项条件在同一条记录中成立。现在切回 PPT 第 10 页。重练请在启动窗口按 Ctrl+C，再打开 Practice.bat。',
      '查看授权记录',demoRights);
    return hint('第 1 步　Pacific News 能在电视上播这张原图吗？',
      '看 Q7 最后一列。前面三组两两匹配，但 exact_grant 为 0，原图 V1 还不能播。下一步去 Rights desk 看已有授权。',
      '下一步 · Rights desk',demoRights);
  }
  if(currentPage==='rights' && defaultFilters(lastFilters?.params) && defaultFilters(new URLSearchParams(new FormData($('filters'))))){
    const hasV1=results.rows.some(g=>Number(g.asset_id)===1 && Number(g.version_no)===1);
    const count=results.rows.length;
    if(hasV1)return hint('第 4 步　查到 '+count+' 条授权 · 现在有 A1 / V1 了',
      '对照原图 V1 和裁剪版 V2。返回 SQL explorer 再查 Q7，看最后一列是否变为 1。无需重复保存。',
      '重新核验 · Q7',openCheck);
    return hint('第 2 步　查到 '+count+' 条授权 · 找找合影的版本号',
      '筛选已填好。点 Search 展示组合查询，合影只有 V2。再点 New grant 给原图 V1 新增授权。',
      '＋ New grant',()=>newGrant('1','1'));
  }
  if(currentPage==='rights' && exactGrant!==null)
    return hint('回到演示条件','恢复 Pacific News、Television、Active 和 2026 年 11 月 18 日 10:00。只调整筛选，不会删除记录。','恢复筛选',demoRights);
  hint(currentPage==='assets'?'素材库 · 查看版本和来源':'SQL 查询 · 选择演示问题',
    '现场演示只用 Q7 和 Rights desk。点右边的按钮，从原图的电视授权开始核对。','开始演示 · Q7',openCheck);
}

async function request(url,options){
  const response=await fetch('/api/'+url,options);
  const result=await response.json();
  if(!response.ok) throw new Error(result.error||'Service unavailable.');
  return result;
}
function problem(error){
  $('fatal').textContent=error.message+' Please retry or refresh the page.';
  $('fatal').hidden=false;
}
function choose(select, rows, id, title, empty){
  select.replaceChildren(...(empty?[new Option(empty,'')]:[]),
    ...rows.map(row=>new Option(row[title],row[id])));
}
function versions(id){return catalog.versions.filter(v=>v.asset_id===id);}
function asset(id){return catalog.assets.find(row=>row.asset_id===id);}
function image(a,badge=true){
  const n=Number(a.asset_id)-1;
  const position='--x:'+(n%4)*100/3+'%;--y:'+Math.floor(n/4)*50+'%';
  return '<span class="picture" style="'+position+'" role="img" aria-label="'+esc(a.title)+'">'+
    (badge?'<span class="media">'+(a.asset_type==='PHOTO'?'Photo':'Video')+'</span>':'')+'</span>';
}
function makeCard(a,grant){
  const el=document.createElement('button');
  el.className='card';
  const v=versions(a.asset_id);
  const meta=grant?'A'+a.asset_id+'  /  V'+grant.version_no:'A'+a.asset_id+'  /  '+v.length+' version'+(v.length===1?'':'s');
  const identity=grant?'<span class="state '+grant.state+'">'+grant.state+'</span>':'';
  const dates=grant?(grant.state==='Scheduled'?'Starts '+stamp(grant.valid_from):grant.state==='Expired'?'Expired '+stamp(grant.valid_until):'Expires '+stamp(grant.valid_until)):a.event_title;
  const subject=grant?grant.outlet_name+' · '+grant.category_name:stamp(a.captured_at);
  el.innerHTML=image(a)+'<span class="cardbody"><span class="meta">'+esc(meta)+identity+
    '</span><span class="cardtitle">'+esc(a.title)+'</span><span class="expires">'+esc(dates)+
    '</span><span class="cardend">'+esc(subject)+'<b>View details</b></span></span>';
  if(practice && grant){
    el.querySelector('.media').textContent+='   ·   '+meta;
    if(a.asset_type==='PHOTO' && Number(grant.version_no)>1)el.querySelector('.picture').classList.add('crop');
  }
  el.onclick=()=>detail(a.asset_id,grant?.version_no||v.at(-1)?.version_no,grant);
  return el;
}
function empty(box,message){
  box.innerHTML='<p class="empty">'+esc(message)+'</p>';
}
function showLibrary(){
  const search=$('keyword').value.toLowerCase().trim();
  const list=catalog.assets.filter(a=>(!$('kind').value||a.asset_type===$('kind').value)&&
    (a.title+' '+a.event_title).toLowerCase().includes(search));
  $('library').replaceChildren(...list.map(a=>makeCard(a)));
  if(!list.length) empty($('library'),'No assets match this title, event or media type.');
}
function creditRow(credit){
  // A review belongs to the byline on this work, across all file versions.
  const entries=catalog.reviews.filter(r=>r.asset_id===credit.asset_id && r.contributor_id===credit.contributor_id);
  const tags=entries.map(r=>{
    const state=r.decision==='Approved'?'approved':r.decision==='Rejected'?'rejected':'revision';
    return '<span class="review-tag '+state+'">#'+esc(r.review_id)+' · '+esc(r.decision)+'</span>';
  }).join('');
  return '<li class="credit-row"><div><strong>'+esc(credit.credit_order)+'. '+esc(credit.display_name)+'</strong>'+
    '<span class="credit-role">'+esc(credit.principal_role)+'</span></div><div class="review-tags">'+
    (tags||'<span class="unreviewed">No reviews</span>')+'</div></li>';
}
function detail(id,number,grant){
  const a=asset(id);
  const row=versions(id).find(v=>v.version_no===number);
  const credits=catalog.credits.filter(c=>c.asset_id===id);
  const source=catalog.sources.filter(s=>s.asset_id===id&&s.version_no===number);
  const derived=catalog.sources.filter(s=>s.source_asset_id===id&&s.source_version_no===number);
  const tech=a.asset_type==='PHOTO'?[a.focal_length_mm&&Number(a.focal_length_mm)+' mm',a.exposure_seconds&&Number(a.exposure_seconds)+' s']:
    [a.capture_frame_rate&&Number(a.capture_frame_rate)+' fps',a.original_duration_seconds&&Number(a.original_duration_seconds)+' s'];
  const jump=(a,v,name,selected=false)=>'<button class="chip '+(selected?'selected':'')+'" data-asset="'+a+'" data-version="'+v+'">'+esc(name)+'</button>';
  const sources=source.map(s=>jump(s.source_asset_id,s.source_version_no,asset(s.source_asset_id).title+' · V'+s.source_version_no));
  const next=derived.map(d=>jump(d.asset_id,d.version_no,asset(d.asset_id).title+' · V'+d.version_no));
  const box=$('detailContent');
  box.innerHTML=image(a)+'<h2>'+esc(a.title)+'</h2><p class="muted">'+esc(a.event_title)+' · '+esc(tech.filter(Boolean).join(' · '))+'</p>'+
      (grant?'<h3>'+esc(grant.outlet_name)+' / '+esc(grant.category_name)+'</h3><p>'+stamp(grant.valid_from)+' to '+stamp(grant.valid_until)+' (UTC+8)</p>':'')+
      '<h3>Credits and reviews</h3><ol class="credit-list">'+(credits.map(creditRow).join('')||
       '<li class="credit-row">No credits recorded.</li>')+'</ol>'+
      '<h3>Versions</h3><div class="line">'+versions(id).map(v=>jump(id,v.version_no,'A'+id+' / V'+v.version_no,number===v.version_no)).join('')+'</div>'+
      (row?'<p class="file">'+esc(row.file_uri)+' · '+stamp(row.created_at)+'</p><h3>Source files</h3><div class="line">'+(sources.join('')||'<p>Original file · No earlier sources</p>')+'</div>':'<p>No file versions yet.</p>')+
      (next.length?'<h3>Used in</h3><div class="line">'+next.join('')+'</div>':'')+
      (row?'<div class="actions"><button id="fromDetails" class="primary">New grant for V'+number+'</button></div>':'');
  if(a.asset_type==='PHOTO'&&Number(number)>1)box.querySelector('.picture').classList.add('crop');
  box.querySelectorAll('[data-asset]').forEach(b=>b.onclick=()=>detail(b.dataset.asset,b.dataset.version));
  if(row) $('fromDetails').onclick=()=>{$('details').close();newGrant(id,number);};
  if(!$('details').open) $('details').showModal();
  $('details').scrollTop=0;
}
function renderResults(){
  if(!results)return;
  const box=$('matches'),rows=results.rows;
  $('count').textContent=rows.length+(rows.length===1?' grant':' grants');
  $('summary').textContent=lastFilters.label;
  $('grid').setAttribute('aria-pressed',view==='grid');
  $('list').setAttribute('aria-pressed',view==='list');
  box.className=view==='grid'?'cards':'resultbox';
  box.replaceChildren();
  if(!rows.length)return empty(box,'No grants match these filters. Try another use category or choose All statuses.');
  if(view==='grid'){
    box.append(...rows.map(r=>makeCard(asset(r.asset_id),r)));
  }else{
    const columns=['Title','Version','Outlet','Use','Valid from','Valid until','Status'];
    resultGrid(box,'Publication rights',columns,rows.map(r=>[r.title,'A'+r.asset_id+' / V'+r.version_no,r.outlet_name,r.category_name,r.valid_from,r.valid_until,r.state]));
  }
}
async function search(){
  const seq=++rightsRequest;
  const params=new URLSearchParams(new FormData($('filters')));
  const label=['outlet','use'].map(id=>$(id).selectedOptions[0].text).join('  /  ');
  $('search').disabled=true;
  $('fatal').hidden=true;
  try{
    const data=await request('rights?'+params);
    if(seq!==rightsRequest)return;
    lastFilters={label,params};
    results=data;
    renderResults();
    paintGuide();
  }catch(e){
    if(seq===rightsRequest)problem(e);
  }finally{
    if(seq===rightsRequest)$('search').disabled=false;
  }
}
function renderVersions(chosen){
  const a=asset($('assetPick').value);
  const all=versions(a.asset_id);
  $('versionPick').replaceChildren(...all.map(v=>new Option('V'+v.version_no,v.version_no)));
  if(chosen)$('versionPick').value=chosen;
  $('save').disabled=!all.length;
  $('preview').innerHTML=image(a,false)+'<div><strong>'+esc(a.title)+'</strong><small>'+esc(a.event_title)+' · '+(a.asset_type==='PHOTO'?'Photograph':'Video clip')+'</small></div>';
}
function newGrant(id,version){
  $('entry').reset();
  $('assetPick').value=id||catalog.assets[0].asset_id;
  renderVersions(version);
  $('outletPick').value=$('outlet').value||'1';
  $('usePick').value=$('use').value||'2';
  $('coachForm').hidden=!(guided && $('assetPick').value==='1' && $('versionPick').value==='1' &&
    $('outletPick').value==='1' && $('usePick').value==='2');
  $('formError').hidden=true;
  $('formModal').showModal();
}
async function save(e){
  e.preventDefault();
  const payload=Object.fromEntries(new FormData($('entry')));
  const showError=msg=>{$('formError').hidden=false;$('formError').textContent=msg;};
  if(payload.valid_until<=payload.valid_from)return showError('End time must be later than the start time.');
  $('save').disabled=true;
  $('formError').hidden=true;
  try{
    const reply=await request('grants',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)});
    lastInsert=reply.sql;
    $('formModal').close();
    $('outlet').value=payload.outlet_id;
    $('use').value=payload.use_category_id;
    if(!$('clock').value)$('clock').value='2026-11-18T10:00';
    $('status').value=payload.valid_from>$('clock').value?'scheduled':payload.valid_until<=$('clock').value?'expired':'active';
    $('notice').hidden=false;
    $('notice').innerHTML='<span>Grant saved for '+esc(asset(payload.asset_id).title)+' · V'+esc(payload.version_no)+'.</span><button id="insertSQL">View INSERT</button>';
    $('insertSQL').onclick=()=>showSQL(lastInsert);
    view='grid';
    if(currentPage!=='rights')location.hash='rights';
    else await search();
    window.scrollTo(0,0);
  }catch(error){
    showError(error.message);
  }finally{$('save').disabled=false;}
}
function showSQL(sql){
  $('liveSQL').textContent=sql;
  $('code').showModal();
}
function makeMenu(){
  const menu=$('reports');
  menu.replaceChildren();
  for(const [title,keys] of [['Queries',Object.keys(catalog.reports)],['Tables',catalog.tables.map(t=>'table_'+t)]]){
    const h=document.createElement('h3');h.textContent=title;menu.append(h);
    for(const k of keys){
      const b=document.createElement('button');
      b.dataset.key=k;
      b.textContent=k.startsWith('q')?k.toUpperCase()+'   '+reportNames[Number(k.slice(1))-1]:k.slice(6);
      b.onclick=()=>runReport(k);
      menu.append(b);
    }
  }
}
async function runReport(key){
  activeQuery=key;
  if(key==='q7')exactGrant=null;
  $('dataset').replaceChildren();
  $('dataset').removeAttribute('data-exact');
  $('question').textContent='Running query…';
  $('statement').textContent='';
  paintGuide();
  const seq=++reportRequest;
  $('fatal').hidden=true;
  $('reports').querySelectorAll('button').forEach(b=>b.classList.toggle('active',b.dataset.key===key));
  $('rerun').disabled=true;
  try{
    const data=await request('view?key='+encodeURIComponent(key));
    if(seq!==reportRequest)return;
    $('question').textContent=data.name;
    $('statement').textContent=data.sql;
    const title=key.startsWith('q')?key.toUpperCase()+'   /   '+reportNames[Number(key.slice(1))-1]:data.name;
    if(data.rows.length)resultGrid($('dataset'),title,Object.keys(data.rows[0]),data.rows.map(Object.values));
    else empty($('dataset'),'0 rows returned.');
    if(key==='q7'){
      exactGrant=Number(data.rows[0]?.exact_grant)===1;
      $('dataset').dataset.exact=exactGrant?'1':'0';
    }
    paintGuide();
  }catch(e){problem(e);}
  finally{if(seq===reportRequest)$('rerun').disabled=false;}
}
function route(){
  const pages=['rights','assets','sql'];
  const hash=location.hash.slice(1);
  currentPage=pages.includes(hash)?hash:'rights';
  pages.forEach(id=>$(id).hidden=id!==currentPage);
  document.querySelectorAll('nav a').forEach(a=>a.classList.toggle('active',a.hash==='#'+currentPage));
  if(currentPage==='rights')search();
  if(currentPage==='assets'){showLibrary();paintGuide();}
  if(currentPage==='sql')runReport(activeQuery);
  window.scrollTo(0,0);
}
async function init(){
  catalog=await request('catalog');
  const connection=$('connection');
  connection.textContent='MySQL connected';
  connection.classList.add('online');
  choose($('outlet'),catalog.outlets,'outlet_id','outlet_name','All outlets');
  choose($('use'),catalog.uses,'use_category_id','category_name','All uses');
  choose($('assetPick'),catalog.assets,'asset_id','title');
  choose($('outletPick'),catalog.outlets,'outlet_id','outlet_name');
  choose($('usePick'),catalog.uses,'use_category_id','category_name');
  $('outlet').value='1';$('use').value='2';
  $('filters').onsubmit=e=>{e.preventDefault();$('notice').hidden=true;search();};
  $('filters').oninput=()=>{$('notice').hidden=true;paintGuide();};
  $('coachToggle').disabled=false;
  $('coachToggle').onclick=()=>{guided=!guided;paintGuide();};
  $('reset').onclick=()=>{
    $('filters').reset();$('outlet').value='';$('use').value='';$('status').value='all';
    $('notice').hidden=true;search();
  };
  $('viewSQL').onclick=()=>{if(results)showSQL(results.sql);};
  for(const display of ['grid','list'])$(display).onclick=()=>{view=display;renderResults();};
  $('add').disabled=false;
  $('add').onclick=()=>newGrant();
  $('entry').onsubmit=save;
  $('assetPick').onchange=()=>renderVersions();
  $('entry').oninput=()=>{$('formError').hidden=true;$('coachForm').hidden=true;};
  $('keyword').oninput=showLibrary;
  $('kind').onchange=showLibrary;
  $('rerun').onclick=()=>runReport(activeQuery);
  document.querySelectorAll('dialog .close, dialog .cancel').forEach(b=>b.onclick=()=>b.closest('dialog').close());
  makeMenu();
  window.addEventListener('hashchange',route);
  route();
}
init().catch(e=>{$('connection').textContent='Connection failed';problem(e);});

