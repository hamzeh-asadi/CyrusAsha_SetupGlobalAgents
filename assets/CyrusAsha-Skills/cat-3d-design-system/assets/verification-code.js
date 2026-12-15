(() => {
  'use strict';
  for (const box of document.querySelectorAll('.ca-code')) {
    const input = box.querySelector('.ca-code__input');
    const slots = box.querySelector('.ca-code__slots');
    if (!input || !slots) continue;
    const length = /^[4-8]$/.test(box.dataset.length ?? '') ? Number(box.dataset.length) : 5;
    const otp = box.dataset.kind !== 'captcha';
    const clean = otp
      ? value => value.replace(/[\u0660-\u0669\u06F0-\u06F9]/g, digit => String(digit.charCodeAt(0) & 15)).replace(/[^0-9]/g, '')
      : value => value.replace(/[^A-Za-z0-9]/g, '');
    input.inputMode = otp ? 'numeric' : 'text';
    input.autocomplete = otp ? 'one-time-code' : 'off';
    input.setAttribute('pattern', (otp ? '[0-9]' : '[A-Za-z0-9]') + '{' + length + '}');
    input.dir = 'ltr';
    input.spellcheck = false;
    input.setAttribute('autocapitalize', 'none');
    slots.setAttribute('aria-hidden', 'true');
    const cells = Array.from({length}, () => {
      const cell = document.createElement('span');
      cell.className = 'ca-code__slot';
      return cell;
    });
    slots.replaceChildren(...cells);
    const render = () => {
      const active = document.activeElement === input;
      const current = Math.min(input.selectionStart ?? input.value.length, length - 1);
      cells.forEach((cell, i) => {
        cell.textContent = input.value[i] ?? '';
        cell.toggleAttribute('data-filled', Boolean(input.value[i]));
        cell.toggleAttribute('data-current', active && i === current);
      });
    };
    const sync = () => {
      const start = input.selectionStart ?? input.value.length;
      const end = input.selectionEnd ?? start;
      const value = clean(input.value).slice(0, length);
      if (value !== input.value) {
        const a = Math.min(length, clean(input.value.slice(0, start)).length);
        const b = Math.min(length, clean(input.value.slice(0, end)).length);
        input.value = value;
        input.setSelectionRange(a, b);
      }
      render();
    };
    input.addEventListener('input', event => { if (!event.isComposing) sync(); });
    input.addEventListener('compositionend', sync);
    for (const event of ['focus', 'blur', 'keyup', 'select']) input.addEventListener(event, render);
    input.addEventListener('click', event => {
      if (event.detail !== 1 || matchMedia('(forced-colors: active)').matches) return;
      const index = cells.findIndex(cell => event.clientX <= cell.getBoundingClientRect().right);
      const point = Math.min(index < 0 ? length : index, input.value.length);
      input.setSelectionRange(point, point);
      render();
    });
    input.form?.addEventListener('reset', () => setTimeout(sync, 0));
    box.style.setProperty('--ca-code-length', String(length));
    box.dataset.ready = '';
    sync();
  }
})();
