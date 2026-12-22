'use strict';
let recordSpecs, recordData=[], recordLoad=0, editingRecord=null, deletingRecord=null;

async function loadRecords(){
  const sequence=++recordLoad;
  $('recordRefresh').disabled=true;
  $('recordNew').disabled=true;
  $('recordStatus').textContent='Loading records…';
  recordData=[];$('recordRows').replaceChildren();
  try{
    if(!recordSpecs){
      recordSpecs=await request('record-types');
      choose($('recordType'),Object.entries(recordSpecs).map(([id,s])=>({id,label:s.label})),'id','label');
      $('recordType').value='media_asset';
    }
    const name=$('recordType').value;
    const data=await request('records?table='+encodeURIComponent(name));
    if(sequence!==recordLoad)return;
    recordData=data.rows;
    const spec=recordSpecs[name];
    $('recordNote').textContent=spec.note||'Identifiers stay fixed when editing. Referenced records are protected from deletion.';
    $('recordNew').disabled=!spec.create;
    renderRecords();
  }finally{if(sequence===recordLoad)$('recordRefresh').disabled=false;}
}

function canEdit(spec){return spec.fields.some(f=>!spec.key.includes(f.name)&&!spec.immutable.includes(f.name));}
function recordKey(spec,row){return Object.fromEntries(spec.key.map(k=>[k,row[k]]));}
function recordIdentity(spec,row){return spec.key.map(k=>k+' = '+row[k]).join(', ');}

function renderRecords(){
  const name=$('recordType').value,spec=recordSpecs[name];
  const query=$('recordSearch').value.trim().toLowerCase();
  const visible=recordData.filter(row=>Object.values(row).some(v=>String(v??'').toLowerCase().includes(query)));
  $('recordStatus').textContent=visible.length+' of '+recordData.length+' records';
  const box=$('recordRows');box.replaceChildren();
  if(!visible.length)return empty(box,recordData.length?'No matching records.':'No records yet. Use New record to add one.');
  const table=document.createElement('table'),head=table.createTHead().insertRow();
  for(const label of [...spec.fields.map(f=>f.label),'Actions']){
    const cell=document.createElement('th');cell.scope='col';cell.textContent=label;head.append(cell);
  }
  const body=table.createTBody();
  for(const row of visible){
    const tr=body.insertRow();
    for(const field of spec.fields){const td=tr.insertCell();td.textContent=row[field.name]??'—';}
    const actions=tr.insertCell();actions.className='record-actions';
    if(canEdit(spec)){
      const edit=document.createElement('button');edit.className='secondary';edit.textContent='Edit';
      edit.setAttribute('aria-label','Edit '+recordIdentity(spec,row));
      edit.onclick=()=>openRecord(row).catch(problem);actions.append(edit);
    }
    if(spec.delete){
      const remove=document.createElement('button');remove.className='delete-link';remove.textContent='Delete';
      remove.setAttribute('aria-label','Delete '+recordIdentity(spec,row));
      remove.onclick=()=>confirmDelete(name,row);actions.append(remove);
    }
    if(!actions.children.length)actions.textContent='Edit the parent asset';
  }
  box.append(table);
}

function referenceLabel(row,columns){
  const identity=columns.map(k=>k.replace('_id','').replace('_no','')+' '+row[k]).join(' / ');
  const title=row.title||row.event_title||row.display_name||row.outlet_name||row.category_name||row.principal_role;
  return identity+(title?' · '+title:'');
}

async function openRecord(row=null){
  const name=$('recordType').value,spec=recordSpecs[name];
  const targets=[...new Set(spec.references.map(r=>r.table))];
  const lists=Object.fromEntries(await Promise.all(targets.map(async target=>[target,(await request('records?table='+target)).rows])));
  if($('recordType').value!==name)return;
  editingRecord={name,row,spec};
  $('recordTitle').textContent=(row?'Edit record':'New record')+' · '+spec.label;
  $('recordHint').textContent=(spec.note?spec.note+' ':'')+'All times use UTC+8.';
  $('recordError').hidden=true;
  const fields=$('recordFields');fields.replaceChildren();
  const covered=new Set();
  for(const reference of spec.references){
    reference.columns.forEach(k=>covered.add(k));
    const label=document.createElement('label');label.textContent=reference.label;
    const select=document.createElement('select');select.required=true;
    select.dataset.columns=JSON.stringify(reference.columns);
    select.append(new Option('Choose '+reference.label.toLowerCase(),''));
    for(const entry of lists[reference.table]){
      const value=JSON.stringify(reference.target_columns.map(k=>entry[k]));
      select.append(new Option(referenceLabel(entry,reference.target_columns),value));
    }
    if(row)select.value=JSON.stringify(reference.columns.map(k=>row[k]));
    select.disabled=!!row&&reference.columns.some(k=>spec.key.includes(k)||spec.immutable.includes(k));
    label.append(select);fields.append(label);
  }
  for(const field of spec.fields){
    if(covered.has(field.name))continue;
    const locked=!!row&&(spec.key.includes(field.name)||spec.immutable.includes(field.name));
    const label=document.createElement('label');label.textContent=field.label+(field.nullable?' (optional)':'')+(locked?' · fixed':'');
    const input=document.createElement(field.kind==='enum'?'select':'input');input.name=field.name;
    input.required=!field.nullable;input.disabled=locked;
    if(field.kind==='enum')field.choices.forEach(choice=>input.append(new Option(choice,choice)));
    else if(field.kind==='datetime'){input.type='datetime-local';input.step='1';}
    else if(['integer','decimal'].includes(field.kind)){
      input.type='number';input.min=field.kind==='integer'?'1':String(10**-field.scale);
      input.step=field.kind==='integer'?'1':String(10**-field.scale);
      input.max=field.kind==='integer'?field.maximum:String(10**(field.precision-field.scale)-10**-field.scale);
    }else{input.type='text';input.maxLength=field.length;}
    if(row)input.value=field.kind==='datetime'?row[field.name]?.replace(' ','T'):row[field.name]??'';
    else if(field.kind==='datetime')input.value='2026-11-18T10:00:00';
    else if(spec.key.length===1&&spec.key.includes(field.name))input.value=1+Math.max(0,...recordData.map(r=>Number(r[field.name])));
    label.append(input);fields.append(label);
  }
  if(!row&&name==='asset_version'){
    const parent=fields.querySelector('select');
    parent.addEventListener('change',()=>{
      const id=parent.value?JSON.parse(parent.value)[0]:null;
      fields.querySelector('[name="version_no"]').value=1+Math.max(0,...recordData.filter(v=>v.asset_id===id).map(v=>Number(v.version_no)));
    });
  }
  $('recordSave').disabled=false;$('recordModal').showModal();
}

async function refreshCatalog(){
  catalog=await request('catalog');
  for(const [id,rows,key,title,placeholder] of [
    ['outlet',catalog.outlets,'outlet_id','outlet_name','All outlets'],
    ['use',catalog.uses,'use_category_id','category_name','All uses'],
    ['assetPick',catalog.assets,'asset_id','title'],
    ['outletPick',catalog.outlets,'outlet_id','outlet_name'],
    ['usePick',catalog.uses,'use_category_id','category_name']]){
    const select=$(id),previous=select.value;
    choose(select,rows,key,title,placeholder);
    if([...select.options].some(o=>o.value===previous))select.value=previous;
  }
}

function recordNotice(message,sql){
  $('recordStatus').replaceChildren(document.createTextNode(message+' '));
  const button=document.createElement('button');button.className='link';button.textContent='View executed SQL';
  button.onclick=()=>showSQL(sql);$('recordStatus').append(button);
}

async function saveRecord(event){
  event.preventDefault();
  const {name,row,spec}=editingRecord;
  const values={};
  for(const input of $('recordFields').querySelectorAll('input,select')){
    if(input.disabled)continue;
    if(input.dataset.columns){
      const columns=JSON.parse(input.dataset.columns),parts=JSON.parse(input.value);
      columns.forEach((k,i)=>values[k]=parts[i]);
    }else values[input.name]=input.value;
  }
  $('recordSave').disabled=true;$('recordError').hidden=true;
  $('recordStatus').textContent='Saving record…';$('add').disabled=true;
  let reply;
  try{
    reply=await request('records',{method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify({table:name,action:row?'update':'create',key:row?recordKey(spec,row):{},values})});
  }catch(error){
    $('recordError').textContent=error.message;$('recordError').hidden=false;
    $('recordStatus').textContent='Record not saved.';$('recordSave').disabled=false;$('add').disabled=false;return;
  }
  try{await refreshCatalog();await loadRecords();recordNotice('Record saved.',reply.sql);}
  catch(error){problem(new Error('Record saved, but refresh failed. '+error.message));}
  finally{$('recordModal').close();$('recordSave').disabled=false;$('add').disabled=false;}
}

function confirmDelete(name,row){
  const spec=recordSpecs[name];deletingRecord={name,row,spec};
  $('deleteDescription').textContent='Delete from '+spec.label.toLowerCase()+': '+recordIdentity(spec,row)+'?';
  $('deleteError').hidden=true;$('deleteConfirm').disabled=false;$('deleteModal').showModal();
}

async function deleteRecord(event){
  event.preventDefault();
  const {name,row,spec}=deletingRecord;
  $('deleteConfirm').disabled=true;$('deleteError').hidden=true;
  $('recordStatus').textContent='Deleting record…';$('add').disabled=true;
  let reply;
  try{
    reply=await request('records',{method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify({table:name,action:'delete',key:recordKey(spec,row),values:{}})});
  }catch(error){
    $('deleteError').textContent=error.message;$('deleteError').hidden=false;
    $('recordStatus').textContent='Record not deleted.';$('deleteConfirm').disabled=false;$('add').disabled=false;return;
  }
  try{await refreshCatalog();await loadRecords();recordNotice('Record deleted.',reply.sql);}
  catch(error){problem(new Error('Record deleted, but refresh failed. '+error.message));}
  finally{$('deleteModal').close();$('deleteConfirm').disabled=false;$('add').disabled=false;}
}

$('recordType').onchange=()=>{$('recordSearch').value='';loadRecords().catch(problem);};
$('recordRefresh').onclick=()=>loadRecords().catch(problem);
$('recordSearch').oninput=()=>{if(recordSpecs)renderRecords();};
$('recordNew').onclick=()=>openRecord().catch(problem);
$('recordForm').onsubmit=saveRecord;
$('deleteForm').onsubmit=deleteRecord;
