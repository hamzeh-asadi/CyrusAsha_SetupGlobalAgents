/* Optional standalone controller for new pages. Do not load alongside an existing controller. */
(() => {
  'use strict';
  const root = document.documentElement;
  const palettes = ["indigo","teal","amber","rose","emerald","slate","cyrus-gold","sapphire","amethyst","copper","forest","aurora"];
  const modes = ['system','light','dark'];
  const key = 'ca-theme-v1:' + (root.dataset.caApp || 'default');
  const media = matchMedia('(prefers-color-scheme: dark)');
  const read = () => { try {return JSON.parse(localStorage.getItem(key)||'{}')||{}} catch {return {}} };
  let state = read();
  state = {mode:modes.includes(state.mode)?state.mode:'system',palette:palettes.includes(state.palette)?state.palette:'indigo',motion:state.motion==='off'?'off':'on'};
  function apply(persist=false) {
    root.dataset.mode = state.mode==='system'?(media.matches?'dark':'light'):state.mode;
    root.dataset.theme = state.palette;
    root.dataset.caMotion = state.motion;
    for(const el of document.querySelectorAll('[data-ca-mode]')) {
      if(el instanceof HTMLSelectElement) el.value=state.mode; else el.setAttribute('aria-pressed',String(el.dataset.caMode===state.mode));
    }
    for(const el of document.querySelectorAll('[data-ca-palette]')) {
      if(el instanceof HTMLSelectElement) el.value=state.palette; else el.setAttribute('aria-pressed',String(el.dataset.caPalette===state.palette));
    }
    for(const el of document.querySelectorAll('[data-ca-motion-control]')) if(el instanceof HTMLInputElement) el.checked = state.motion==='on';
    if(persist) try {localStorage.setItem(key,JSON.stringify(state))} catch {}
    document.dispatchEvent(new CustomEvent('ca:themechange',{detail:{...state,effectiveMode:root.dataset.mode}}));
  }
  document.addEventListener('change',event=>{
    const el=event.target;
    if(el.matches('[data-ca-mode]')&&modes.includes(el.value)){state.mode=el.value;apply(true)}
    if(el.matches('[data-ca-palette]')&&palettes.includes(el.value)){state.palette=el.value;apply(true)}
    if(el.matches('[data-ca-motion-control]')){state.motion=el.checked?'on':'off';apply(true)}
  });
  document.addEventListener('click',event=>{
    const el=event.target.closest('button[data-ca-mode], button[data-ca-palette]');
    if(!el)return;
    if(modes.includes(el.dataset.caMode)){state.mode=el.dataset.caMode;apply(true)}
    if(palettes.includes(el.dataset.caPalette)){state.palette=el.dataset.caPalette;apply(true)}
  });
  media.addEventListener('change',()=>{if(state.mode==='system')apply(false)});
  apply(false);
})();
