/* ==========================================================================
   BidarGeneration — theme controller
   Replaces Tempelate/geeks-rtl/js/vendors/darkMode.js (which only toggled
   Bootstrap's `data-bs-theme` and used the ambiguous `theme` storage key).

   Contract:
     - The inline snippet in each Layout sets `data-mode` before first paint
       (no FOUC). This file keeps state in sync afterwards.
     - `data-mode` / `data-bs-theme` are both mirrored so Bootstrap 5.3 and the
       Geeks template react.
     - Preference (`light` | `dark` | `auto`) is persisted in `bg-theme-v1`.
     - Existing markup (`[data-bs-theme-value]`) keeps working unchanged.
   ========================================================================== */
(function () {
    'use strict';

    var STORAGE_KEY = 'bg-theme-v1';
    var MEDIA_KEY = 'bg-reduce-motion-v1';
    // Color palettes (6 × 2 modes) — see themes.css §2.3.
    var PALETTE_KEY = 'bg-palette-v1';
    var DEFAULT_PALETTE = 'indigo';
    var PALETTES = ['indigo', 'teal', 'amber', 'rose', 'emerald', 'slate'];
    var root = document.documentElement;
    var mq = window.matchMedia('(prefers-color-scheme: dark)');
    var transitionTimer = null;

    function readPreference() {
        try {
            var saved = localStorage.getItem(STORAGE_KEY);
            if (saved === 'light' || saved === 'dark' || saved === 'auto') {
                return saved;
            }
        } catch (e) { /* storage blocked (private mode) — fall through */ }
        return 'auto';
    }

    function resolve(pref) {
        return pref === 'auto' ? (mq.matches ? 'dark' : 'light') : pref;
    }

    function readPalette() {
        try {
            var saved = localStorage.getItem(PALETTE_KEY);
            if (saved && PALETTES.indexOf(saved) !== -1) {
                return saved;
            }
        } catch (e) { /* storage blocked — fall through */ }
        return DEFAULT_PALETTE;
    }

    function syncPalettes(name) {
        document.querySelectorAll('[data-ds-palette]').forEach(function (btn) {
            var isActive = btn.getAttribute('data-ds-palette') === name;
            btn.classList.toggle('active', isActive);
            btn.setAttribute('aria-pressed', isActive ? 'true' : 'false');
        });
    }

    function applyPalette(name, persist) {
        if (PALETTES.indexOf(name) === -1) { name = DEFAULT_PALETTE; }
        root.setAttribute('data-theme', name);
        if (persist) {
            try { localStorage.setItem(PALETTE_KEY, name); } catch (e) { }
        }
        syncPalettes(name);
        document.dispatchEvent(new CustomEvent('bg:palettechange', {
            detail: { palette: name }
        }));
    }

    function applyReduceMotion(enabled, persist) {
        root.classList.toggle('ds-reduce-motion', enabled);
        if (persist) {
            try { localStorage.setItem(MEDIA_KEY, enabled ? '1' : '0'); } catch (e) { }
        }
        document.querySelectorAll('[data-ds-reduce-motion-toggle]').forEach(function (el) {
            el.setAttribute('aria-pressed', enabled ? 'true' : 'false');
        });
    }

    function syncControls(pref, mode) {
        document.querySelectorAll('[data-bs-theme-value]').forEach(function (btn) {
            var isActive = btn.getAttribute('data-bs-theme-value') === pref;
            btn.classList.toggle('active', isActive);
            btn.setAttribute('aria-pressed', isActive ? 'true' : 'false');
        });

        var label = pref === 'auto'
            ? 'خودکار (' + (mode === 'dark' ? 'تاریک' : 'روشن') + ')'
            : (mode === 'dark' ? 'تاریک' : 'روشن');

        document.querySelectorAll('.bs-theme-text').forEach(function (el) {
            el.textContent = label;
        });

        var holder = document.querySelector('.theme-icon-active');
        var source = document.querySelector('[data-bs-theme-value="' + pref + '"] .theme-icon');
        if (holder && source) {
            holder.innerHTML = source.outerHTML;
        }

        // NOTE: selector is a stable data-attribute, not the aria-label: the label changes on the first
        // sync, so an aria-label-based selector silently stopped updating after the first toggle.
        document.querySelectorAll('[data-theme-toggle]').forEach(function (btn) {
            btn.setAttribute('aria-label', 'تغییر موضوع — ' + label);
            btn.setAttribute('title', 'تغییر موضوع — ' + label);
        });
    }

    function apply(pref, persist) {
        var mode = resolve(pref);

        // One-frame cross-fade so the palette flip is not a hard cut.
        if (root.getAttribute('data-mode') && root.getAttribute('data-mode') !== mode) {
            root.classList.add('ds-theme-transition');
            window.clearTimeout(transitionTimer);
            transitionTimer = window.setTimeout(function () {
                root.classList.remove('ds-theme-transition');
            }, 320);
        }

        root.setAttribute('data-mode', mode);
        root.setAttribute('data-bs-theme', mode);
        root.setAttribute('data-theme-preference', pref);

        if (persist) {
            try { localStorage.setItem(STORAGE_KEY, pref); } catch (e) { }
        }

        syncControls(pref, mode);

        document.dispatchEvent(new CustomEvent('bg:themechange', {
            detail: { mode: mode, preference: pref }
        }));
    }

    function bind() {
        document.querySelectorAll('[data-bs-theme-value]').forEach(function (btn) {
            if (btn.dataset.dsThemeBound === '1') { return; }
            btn.dataset.dsThemeBound = '1';
            btn.addEventListener('click', function () {
                apply(btn.getAttribute('data-bs-theme-value'), true);
            });
        });

        document.querySelectorAll('[data-ds-reduce-motion-toggle]').forEach(function (el) {
            if (el.dataset.dsMotionBound === '1') { return; }
            el.dataset.dsMotionBound = '1';
            el.addEventListener('click', function () {
                applyReduceMotion(!root.classList.contains('ds-reduce-motion'), true);
            });
        });

        document.querySelectorAll('[data-ds-palette]').forEach(function (btn) {
            if (btn.dataset.dsPaletteBound === '1') { return; }
            btn.dataset.dsPaletteBound = '1';
            btn.addEventListener('click', function () {
                applyPalette(btn.getAttribute('data-ds-palette'), true);
            });
        });
    }

    function initReveal() {
        var items = document.querySelectorAll('.ds-reveal:not(.is-visible)');
        if (!items.length) { return; }

        var reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
        if (reduced || !('IntersectionObserver' in window)) {
            items.forEach(function (el) { el.classList.add('is-visible'); });
            return;
        }

        var observer = new IntersectionObserver(function (entries) {
            entries.forEach(function (entry) {
                if (!entry.isIntersecting) { return; }
                entry.target.classList.add('is-visible');
                observer.unobserve(entry.target);
            });
        }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });

        items.forEach(function (el) { observer.observe(el); });

        // Safety net: never leave content invisible if the observer never fires.
        window.setTimeout(function () {
            items.forEach(function (el) { el.classList.add('is-visible'); });
        }, 3000);
    }

    function start() {
        bind();
        apply(readPreference(), false);
        applyPalette(readPalette(), false);

        var storedMotion = null;
        try { storedMotion = localStorage.getItem(MEDIA_KEY); } catch (e) { }
        if (storedMotion === '1' || (storedMotion === null &&
            window.matchMedia('(prefers-reduced-motion: reduce)').matches)) {
            applyReduceMotion(true, false);
        }

        initReveal();
    }

    // `auto` follows the OS while the page is open.
    var onSchemeChange = function () {
        if (readPreference() === 'auto') { apply('auto', false); }
    };
    if (typeof mq.addEventListener === 'function') {
        mq.addEventListener('change', onSchemeChange);
    } else if (typeof mq.addListener === 'function') {
        mq.addListener(onSchemeChange);
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', start);
    } else {
        start();
    }

    // Re-bind when Bootstrap replaces dropdown markup dynamically.
    document.addEventListener('bg:rebind', bind);

    window.BGTheme = {
        set: function (pref) { apply(pref, true); },
        setPalette: function (name) { applyPalette(name, true); },
        get: function () {
            return {
                preference: readPreference(),
                mode: root.getAttribute('data-mode') || resolve(readPreference()),
                palette: root.getAttribute('data-theme') || readPalette()
            };
        },
        toggle: function () {
            apply(resolve(readPreference()) === 'dark' ? 'light' : 'dark', true);
        },
        setReduceMotion: function (enabled) { applyReduceMotion(!!enabled, true); }
    };
})();
