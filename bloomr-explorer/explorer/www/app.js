(() => {
 const $id=id=>document.getElementById(id);
 const narrow=matchMedia('(max-width:760px)');
 function fit(){
   requestAnimationFrame(()=>window.Bloomr?.instances.get('map')?.resize());
 }
 Shiny.addCustomMessageHandler('displayMode',m=>{
   if($id('stage').dataset.mode===m.mode && document.body.dataset.theme===m.theme &&
      document.body.dataset.page===m.page) return;
   $id('stage').dataset.mode=m.mode;
   document.body.dataset.theme=m.theme;
   document.body.dataset.page=m.page;
   fit();
 });
 narrow.addEventListener('change',fit);
 document.addEventListener('input',e=>{
   const id=e.target.dataset.color;
   if(id){const field=$id(id);field.value=e.target.value;field.dispatchEvent(new Event('input',{bubbles:true}));}
   if(e.target.matches('.paint input[type=text]') && /^#[a-f0-9]{6}$/i.test(e.target.value))
     e.target.parentNode.querySelector('[type=color]').value=e.target.value;
 });
 // Preview picker movement locally, even on a slow Connect session.
 document.addEventListener('input',e=>{
   const key=e.target.id;
   if(!key.startsWith('ink_') || !/^#[a-f0-9]{6}$/i.test(e.target.value)) return;
   const m=window.Bloomr?.instances.get('map');
   if(!m?.ready || !['explore','appearance'].includes(document.body.dataset.page)) return;
   const f=m.counties.find(f=>String(f.__geoid)===key.slice(4));
   f?.pathEl?.setAttribute('fill',e.target.value);
 });
 // Adapter for the bundled bloomr 0.2.0 widget. Wait for active motion,
 // retain only the latest settings and never apply them to a replacement.
 const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
 function applySettings(m,msg){
   const c=m.config;
   c.appearance=msg.appearance;
   m.el.dataset.bloomAppearance=c.appearance;
   if(!msg.options)return;
   const o=msg.options;
   const openNow=c.initialState!==o.initialState && o.initialState==='expanded' && !m.countyExpanded;
   const zoomChanged=c.mapZoom!==o.mapZoom;
   const oldOrigin=c.localOrigin;
   const areas=msg.areas?.length?msg.areas:null;
   const changedAreas=!same(areas,c.bloomAreas??null);
   if(!m.liveDrag){
     m.liveDrag=new WeakSet();
     for(const f of [...m.counties,...m.locals])
       if(c.draggable && f.__bloom!==false)m.liveDrag.add(f);
     const attach=m._attachDrag.bind(m);
     m._attachDrag=(f,level)=>{
       if(!c.draggable || f.__bloom===false || m.liveDrag.has(f))return;
       attach(f,level);
       m.liveDrag.add(f);
     };
     m.svg.addEventListener('pointerdown',e=>{
       const f=e.target;
       if(!f.matches('.bloomr-county,.bloomr-local'))return;
       if(!c.draggable || (f.matches('.bloomr-county') && !f.classList.contains('bloomr-moved')))
         e.stopPropagation();
     },true);
   }
   if(!same(c.labelAreas||[],o.labelAreas))m.pinnedLabels=new Set(o.labelAreas||[]);
   // Retain changes made in the widget's own display menu.
   for(const [k,v] of Object.entries(o)){
     if(!m.lastOptions || !same(m.lastOptions[k],v))c[k]=v;
   }
   m.lastOptions=o;
   m.el.dataset.bloomTheme=c.theme==='auto'?(matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light'):c.theme;
   m.shell.querySelector('.bloomr-toolbar').hidden=!c.controls;
   if(!c.controls)m._closeDisplay();
   m.overviewOption.control.checked=c.overviewBoundaries;
   m.localOption.control.checked=c.localBoundaries;
   m.localOriginOption.control.checked=c.localOrigin==='expanded';
   m.dotsOption.control.checked=c.dots;
   m.labelSelect.value=c.labels;
   m._updateBoundaryVisibility();
   m._updateDotVisibility();
   if(zoomChanged)m.zoom(o.mapZoom/m.camera.k);

   const style=msg.style||{};
   if(!same(m.visualStyle,style)){
     for(const k of m.styleProperties)m.el.style.removeProperty(k);
     m.styleProperties=[];
     m.visualStyle=c.style=style;
     for(const [key,value] of Object.entries(style)){
       if(value==null || key==='connector_opacity'||key==='dot_size')continue;
       const pattern=key==='connector_pattern';
       const prop=pattern?'--bloom-connector-dash':'--bloom-'+key.replaceAll('_','-');
       const val=pattern?({dotted:'2.5 5.5',dashed:'8 5',solid:'none'})[value]:
         key.endsWith('_width')?value+'px':value;
       m.el.style.setProperty(prop,val);
       m.styleProperties.push(prop);
     }
     m._applyBloomOutlineHighlight();
   }
   if(changedAreas){
     c.bloomAreas=areas;
     const ids=new Set(areas);
     for(const f of m.counties)f.__bloom=!areas||ids.has(f.__id)||ids.has(f.__geoid);
     m._computeCountyOffsets();
     m._setMovedClasses(m.counties,m.countyExpanded);
   }
   for(const f of [...m.counties,...m.locals]){
     if(c.draggable && f.__bloom!==false && !m.liveDrag.has(f)){
       m._attachDrag(f,f.__level);
       m.liveDrag.add(f);
     }
     m._renderNode(f,Number(f.__level==='local'?m.localExpanded:m.countyExpanded));
   }
   if(m.localExpanded && (changedAreas || oldOrigin!==c.localOrigin)){
     const before=m.localBaseShift;
     const next=c.localOrigin==='expanded'?m._offset(m.selected):{x:0,y:0};
     m.localBaseShift={...next};
     m._positionLocalLayers();
     m.setCamera(m.camera.k,m.camera.x+(before.x-next.x)*m.camera.k,m.camera.y+(before.y-next.y)*m.camera.k);
   }
   m._updateLabels();
   m._refreshToolbar();
   if(openNow)m.expandCounties();
   if(msg.config){
     Object.assign(c,msg.config);
     c.data=msg.rows;
     c.tooltipRows=msg.tooltipRows;
     m.command('data',{rows:c.data,palette:c.palette,tooltipRows:c.tooltipRows});
   }
 }
 Shiny.addCustomMessageHandler('explorerSettings',msg=>{
   const m=window.Bloomr?.instances.get('map');
   if(!m)return;
   m.pendingSettings=msg;
   if(m.settingsFrame)return;
   const deadline=performance.now()+60000;
   function flush(){
     m.settingsFrame=null;
     if(m.destroyed||window.Bloomr.instances.get('map')!==m)return;
     if(!m.ready||m.busy||m.loadingLocal||m.drag){
       if(!m.el.isConnected || performance.now()>deadline)return;
       m.settingsFrame=requestAnimationFrame(flush);
       return;
     }
     applySettings(m,m.pendingSettings);
     m.pendingSettings=null;
   }
   m.settingsFrame=requestAnimationFrame(flush);
 });
 const code=$id('snippet');
 new MutationObserver(()=>{
   if(code.querySelector('span')) return;
   const parts=code.textContent.split(/("(?:[^"\\]|\\.)*"|#[^\n]*|\b[a-zA-Z_.]+(?=\())/g);
   if(parts.length<2)return;
   const frag=document.createDocumentFragment();
   parts.forEach((s,i)=>{
     if(i%2===0)frag.append(s);
     else{const span=document.createElement('span');span.className=s.startsWith('"')?'str':s.startsWith('#')?'comment':'fun';span.textContent=s;frag.append(span);}
   });
   code.replaceChildren(frag);
 }).observe(code,{childList:true});
 $id('copy').onclick=async e=>{
   const button=e.currentTarget;
   try{await navigator.clipboard.writeText(code.textContent);button.textContent='Copied';}
   catch{const range=document.createRange();range.selectNodeContents(code);const sel=getSelection();sel.removeAllRanges();sel.addRange(range);button.textContent='Text selected';}
   setTimeout(()=>button.textContent='Copy code',1700);
 };
})();

document.getElementById('formatHelp').addEventListener('click',function(){
 const guide=document.getElementById('formatGuide');
 guide.hidden=!guide.hidden;
 this.setAttribute('aria-expanded',String(!guide.hidden));
});
