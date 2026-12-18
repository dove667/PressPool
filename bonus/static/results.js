function resultGrid(box,label,columns,rows){
  box.replaceChildren();
  const caption=document.createElement('div');
  caption.className='resultcaption';
  caption.textContent=label;
  const count=document.createElement('span');
  count.textContent='MySQL  ·  '+rows.length+(rows.length===1?' row':' rows');
  caption.append(count);
  const table=document.createElement('table');
  table.className='result';
  const header=table.createTHead().insertRow();
  for(const column of columns){
    const heading=document.createElement('th');
    heading.textContent=column;
    header.append(heading);
  }
  const body=table.createTBody();
  for(const values of rows){
    const row=body.insertRow();
    for (const v of values) row.insertCell().textContent=v??'NULL';
  }
  box.append(caption,table);
}
