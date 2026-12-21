"use strict";
const $ = selector => document.querySelector(selector);
const all = selector => [...document.querySelectorAll(selector)];
const icon = name => '<svg class="glyph" aria-hidden="true"><use href="#i-' + name + '"/></svg>';
const menu = $('.menu');
function toggleMenu(show) {
  $('#nav').classList.toggle('open', show);
  menu.setAttribute('aria-expanded', show);
  menu.innerHTML = icon(show ? 'close' : 'menu');
}
menu.onclick = () => toggleMenu(!$('#nav').classList.contains('open'));
document.addEventListener('click', event => {
  if (!event.composedPath().includes(menu) && $('#nav').classList.contains('open')) toggleMenu(false);
});
const sections = all('nav a').map(link => [link, $(link.hash)]);
function highlightSection() {
  const active = sections.filter(([,section]) => section.getBoundingClientRect().top <= 115).pop();
  sections.forEach(([a]) => {
    if (a === active?.[0]) a.setAttribute('aria-current','location');
    else a.removeAttribute('aria-current');
  });
}
addEventListener('scroll', highlightSection, {passive:true});
highlightSection();

// Page numbers follow the Word contents and the presentation's seven-query appendix.
const docs = {
  report: {
    name:'Project report', path:'07_Report/07_Report_Enterprise_360.pdf', count:19,
    chapters:[[1,'Cover'],[2,'Contents'],[3,'Domain analysis'],[4,'Data profiling'],[5,'Conceptual design'],[6,'Logical design'],[7,'Sample tables'],[9,'Sample queries'],[10,'Physical design and ETL'],[11,'Analytical SQL'],[17,'Power BI'],[19,'Findings and sources']]
  },
  slides: {
    name:'Presentation', path:'08_Presentation/08_Enterprise_360_Presentation.pdf', count:22,
    chapters:[[1,'Cover'],[2,'Invoice example'],[3,'Business questions'],[4,'Source data'],[5,'Dimensional fact model'],[6,'Logical schema'],[7,'Stock group allocation'],[8,'ETL'],[9,'Query checks'],[10,'Sales findings'],[13,'Power BI demo'],[15,'Conclusions'],[16,'SQL appendix']]
  }
};
const reader = $('#reader'), paper = $('#paper'), outline = $('#outline');
const compact = matchMedia('(max-width:810px)');
let current, page, zoom, pdfModule, pendingRender, revision = 0, resizeTimer;
function contents(show) {
  outline.hidden = !show;
  $('#toc').setAttribute('aria-expanded',show);
}
contents(!compact.matches);
compact.addEventListener('change', () => contents(!compact.matches));
$('#toc').onclick = () => contents(outline.hidden);
paper.onclick = () => {if (compact.matches) contents(false);};

function toolbar() {
  $('#page').max = current.count;
  $('#page').value = page;
  $('#total').textContent = '/ ' + current.count;
  $('#prev').disabled = page === 1;
  $('#next').disabled = page === current.count;
  $('#scale').textContent = Math.round(zoom * 100) + '%';
  $('#smaller').disabled = zoom <= 0.5;
  $('#bigger').disabled = zoom >= 3;
  const active = current.chapters.filter(([p]) => p <= page).pop()[0];
  for (const b of outline.children) {
    if (Number(b.value) === active) b.setAttribute('aria-current','page');
    else b.removeAttribute('aria-current');
  }
  $('#announcement').textContent = current.name + ', page ' + page + ' of ' + current.count;
}
function go(value) {
  page = Math.min(current.count, Math.max(1, Math.trunc(value) || page));
  if (compact.matches) contents(false);
  renderPage();
}
function choose(key) {
  current = docs[key];
  page = 1;
  zoom = 1;
  all('[data-doc]').forEach(b => b.setAttribute('aria-pressed', b.dataset.doc === key));
  $('#filename').textContent = current.name;
  $('#download').href = current.path;
  outline.replaceChildren(...current.chapters.map(([number,label]) => {
    const button = document.createElement('button');
    button.value = number;
    button.textContent = label;
    const span = document.createElement('span');
    span.textContent = number;
    button.append(span);
    button.onclick = () => go(number);
    return button;
  }));
  renderPage();
}

// Self-hosted Mozilla PDF.js 5.6.205. Direct file previews use the browser's PDF viewer.
async function loadPDF(doc) {
  pdfModule ??= import('./pdfjs/pdf.min.js');
  const lib = await pdfModule;
  lib.GlobalWorkerOptions.workerSrc = new URL('site/pdfjs/pdf.worker.min.js', document.baseURI).href;
  return lib.getDocument({url:doc.path, isEvalSupported:false}).promise;
}
function nativeReader() {
  const frame = document.createElement('iframe');
  frame.title = current.name;
  frame.src = current.path + '#page=' + page + '&zoom=' + Math.round(zoom*100);
  const note = document.createElement('a');
  note.href = current.path;
  note.target = '_blank';
  note.rel = 'noopener';
  note.textContent = 'Open ' + current.name.toLowerCase() + ' in your PDF viewer';
  paper.replaceChildren(frame,note);
  paper.classList.add('native');
}
async function renderPage() {
  const doc = current, ticket = ++revision;
  pendingRender?.cancel();
  toolbar();
  $('#original').href = doc.path + '#page=' + page;
  if (location.protocol === 'file:' || doc.native) return nativeReader();
  paper.classList.remove('native');
  paper.setAttribute('aria-busy','true');
  try {
    doc.loading ??= loadPDF(doc);
    const pdf = await doc.loading;
    if (ticket !== revision) return;
    doc.count = pdf.numPages;
    const sheet = await pdf.getPage(page);
    if (ticket !== revision) return;
    const base = sheet.getViewport({scale:1});
    const pad = 2 * parseFloat(getComputedStyle(paper).paddingLeft);
    const fit = Math.min((paper.clientWidth-pad)/base.width, (paper.clientHeight-pad)/base.height);
    const factor = Math.max(.1,fit) * zoom;
    const ratio = Math.min(2.5, Math.max(1.5,devicePixelRatio), 4096 / (factor*Math.max(base.width,base.height)));
    const viewport = sheet.getViewport({scale:factor*ratio});
    const canvas = document.createElement('canvas');
    canvas.width = Math.floor(viewport.width);
    canvas.height = Math.floor(viewport.height);
    canvas.style.width = Math.floor(base.width*factor)+'px';
    canvas.style.height = Math.floor(base.height*factor)+'px';
    canvas.setAttribute('role','img');
    canvas.setAttribute('aria-label', doc.name + ', page ' + page + '. Open the original PDF for selectable text and links.');
    pendingRender = sheet.render({canvasContext:canvas.getContext('2d'),viewport});
    await pendingRender.promise;
    if (ticket !== revision) return;
    pendingRender = null;
    paper.replaceChildren(canvas);
    paper.scrollTop = 0;
    paper.scrollLeft = Math.max(0,(paper.scrollWidth-paper.clientWidth)/2);
  } catch (error) {
    if (ticket !== revision) return;
    doc.native = true;
    nativeReader();
  } finally {
    if (ticket === revision) paper.removeAttribute('aria-busy');
  }
}
function expand(on) {
  reader.classList.toggle('big',on);
  const b = $('#fill');
  b.innerHTML = icon(on ? 'close':'expand');
  b.setAttribute('aria-pressed',on);
  b.title = on ? 'Exit expanded view' : 'Expand viewer';
  b.setAttribute('aria-label',b.title);
  if (!on) reader.scrollIntoView({block:'nearest'});
  b.focus({preventScroll:true});
}
$('#fill').onclick = () => expand(!reader.classList.contains('big'));
$('#prev').onclick = () => go(page-1);
$('#next').onclick = () => go(page+1);
$('#page').onchange = e => go(Number(e.target.value));
$('#page').onkeydown = e => {if (e.key === 'Enter') e.target.blur();};
$('#smaller').onclick = () => {zoom = Math.max(.5,zoom-.25);renderPage();};
$('#bigger').onclick = () => {zoom = Math.min(3,zoom+.25);renderPage();};
$('#scale').onclick = () => {zoom = 1;renderPage();};
reader.onkeydown = e => {
  if (e.target.tagName === 'INPUT') return;
  if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
    e.preventDefault();
    go(page + (e.key === 'ArrowRight' ? 1 : -1));
  }
  if (e.key === 'Tab' && reader.classList.contains('big')) {
    if (e.shiftKey && (e.target === $('#toc') || e.target === reader)) {e.preventDefault();paper.focus();}
    if (!e.shiftKey && e.target === paper) {e.preventDefault();$('#toc').focus();}
  }
};
all('[data-doc],[data-open]').forEach(b => b.onclick = () => choose(b.dataset.doc || b.dataset.open));
choose('report');
if ('ResizeObserver' in window) new ResizeObserver(() => {
  clearTimeout(resizeTimer);
  resizeTimer = setTimeout(()=> {
    if (paper.querySelector('canvas') || pendingRender) renderPage();
  },110);
}).observe(paper);
document.addEventListener('keydown', e => {
  if (e.key === 'Escape') {
    if (reader.classList.contains('big')) expand(false);
    else if ($('#nav').classList.contains('open')) {toggleMenu(false);menu.focus();}
    else if (compact.matches && !outline.hidden) contents(false);
  }
});

// Keep the original PNGs available for zooming and for direct links without JavaScript.
const lightbox = $('#lightbox'), photo = $('#picture'), scrollBox = $('#image-scroll');
let magnification = 1;
function sizeImage(level) {
  magnification = Math.min(6,Math.max(1,level));
  const w = scrollBox.clientWidth, h = scrollBox.clientHeight;
  const factor = Math.min(w/photo.naturalWidth,h/photo.naturalHeight);
  photo.style.width = Math.floor(photo.naturalWidth*factor*magnification)+'px';
  photo.style.cursor = level > 1 ? 'zoom-out':'zoom-in';
  $('#less').disabled = magnification <= 1;
  $('#more').disabled = magnification >= 6;
  scrollBox.scrollLeft = (scrollBox.scrollWidth-w)/2;
  scrollBox.scrollTop = (scrollBox.scrollHeight-h)/2;
}
all('.preview').forEach(a => a.onclick = e => {
  if (!lightbox.showModal || e.ctrlKey || e.metaKey || e.shiftKey) return;
  e.preventDefault();
  $('#picture-title').textContent = a.parentElement.querySelector('h3').textContent;
  $('#fullsize').href = a.href;
  photo.alt = a.querySelector('img').alt;
  photo.onload = () => sizeImage(1);
  photo.src = a.href;
  lightbox.showModal();
  if (photo.naturalWidth) sizeImage(1);
});
$('#close').onclick = () => lightbox.close();
$('#less').onclick = () => sizeImage(magnification-.5);
$('#more').onclick = () => sizeImage(magnification+.5);
$('#fit').onclick = () => sizeImage(1);
photo.onclick = () => sizeImage(magnification > 1 ? 1 : 2);
addEventListener('resize',()=>{if (lightbox.open) sizeImage(magnification);});

all('pre').forEach(pre => {
  const button = document.createElement('button');
  const code = pre.querySelector('code');
  button.className = 'copy';
  button.innerHTML = icon('copy') + ' Copy';
  button.setAttribute('aria-live','polite');
  pre.append(button);
  button.onclick = async () => {
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.innerHTML = icon('check')+' Copied';
    } catch {
      const range = document.createRange();
      range.selectNodeContents(code);
      const selection = getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      button.textContent = 'Selected';
    }
    setTimeout(()=>button.innerHTML = icon('copy')+' Copy',2000);
  };
});
