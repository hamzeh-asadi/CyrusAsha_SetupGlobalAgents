// Optional native disclosure enhancement; no duplicate theme state/controller.
for (const picker of document.querySelectorAll('.ca-theme-picker')) {
  const trigger=picker.querySelector('summary');
  picker.addEventListener('keydown',event=>{
    if(event.key==='Escape' && picker.open){event.preventDefault();picker.open=false;trigger.focus();}
  });
  document.addEventListener('pointerdown',event=>{
    if(picker.open&&!picker.contains(event.target))picker.open=false;
  });
  picker.addEventListener('focusout',event=>{
    if(picker.open&&event.relatedTarget&&!picker.contains(event.relatedTarget))picker.open=false;
  });
}
