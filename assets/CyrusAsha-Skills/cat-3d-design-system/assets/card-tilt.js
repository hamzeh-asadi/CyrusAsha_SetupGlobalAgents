(() => {
  const media=matchMedia('(hover:hover) and (pointer:fine) and (prefers-reduced-motion:no-preference)');
  let active=null, point=null, frame=0;
  const enabled=()=>media.matches&&document.documentElement.dataset.caMotion!=='off';
  function clear(){
    cancelAnimationFrame(frame);frame=0;point=null;
    active?.classList.remove('is-tracking');active=null;
  }
  function draw(){
    frame=0;if(!active||!point||!enabled()){clear();return;}
    const r=active.getBoundingClientRect();
    if(!r.width||!r.height){clear();return;}
    const bound=v=>Math.min(1,Math.max(0,v));
    const x=bound((point[0]-r.left)/r.width),y=bound((point[1]-r.top)/r.height);
    const cap=Math.min(18,Math.max(0,Number(active.dataset.caTilt||14)||14));
    const dx=2*x-1,dy=2*y-1,normal=Math.max(1,Math.hypot(dx,dy));
    active.style.setProperty('--tilt-rx',(-dy*cap/normal).toFixed(2)+'deg');
    active.style.setProperty('--tilt-ry',(dx*cap/normal).toFixed(2)+'deg');
    active.style.setProperty('--tilt-x',(x*100).toFixed(1)+'%');
    active.style.setProperty('--tilt-y',(y*100).toFixed(1)+'%');
    active.classList.add('is-tracking');
  }
  document.querySelectorAll('[data-ca-tilt]').forEach(el=>{
    el.addEventListener('pointermove',e=>{
      if(e.pointerType!=='mouse'||!enabled())return;
      if(active!==el){clear();active=el;}
      point=[e.clientX,e.clientY];if(!frame)frame=requestAnimationFrame(draw);
    },{passive:true});
    const reset=()=>{if(active===el)clear();};
    el.addEventListener('pointerleave',e=>{if(!e.relatedTarget||!el.contains(e.relatedTarget))reset();});
    el.addEventListener('pointercancel',reset);
    el.addEventListener('focusin',e=>{if(e.target.matches(':focus-visible'))reset();});
  });
  media.addEventListener('change',clear);
  window.addEventListener('blur',clear);
  new MutationObserver(clear).observe(document.documentElement,{attributes:true,attributeFilter:['data-ca-motion']});
})();
