// Live page refresh: when the server pushes "DataChanged" (re-dispatched by notifications.js as "pp:data-changed"),
// re-render the parts of the page marked with data-live-region, so new orders, status changes and claim updates
// appear without pressing F5.
//
//   data-live-region="orders" | "claims" | "orders,claims"   what the region shows
//   data-live-id="14"                                         only react to that order/claim (details pages)
//   data-live-keep (with an id) on a child                    kept as is (e.g. the order chat, which refreshes itself)
//   data-live-mode="reload"                                   reload the whole page instead (page scripts bind on load)
//
// The user's work always wins: if they are typing, have changed a field, ticked rows or opened a panel inside the
// region, nothing is replaced; a small bar offers to reload instead.
(function () {
    'use strict';

    const regions = () => Array.from(document.querySelectorAll('[data-live-region]'));
    if (regions().length === 0) return;

    // "/Staff/Orders/Details/14", "/Orders/Details/14", "/Claims/Details/3" ... -> { topic, id }
    function parse(url) {
        if (url === '*') return { topic: '*', id: null };
        const match = /\/(orders|claims)(?:\/details\/(\d+))?/i.exec(url || '');
        return match ? { topic: match[1].toLowerCase(), id: match[2] ? Number(match[2]) : null } : null;
    }

    function concerns(region, change) {
        if (change.topic === '*') return true;
        const topics = region.dataset.liveRegion.split(',').map(topic => topic.trim().toLowerCase());
        if (!topics.includes(change.topic)) return false;
        const id = region.dataset.liveId;
        return !id || change.id === null || Number(id) === change.id;
    }

    const isField = element => element instanceof HTMLElement && /^(INPUT|TEXTAREA|SELECT)$/.test(element.tagName);

    // True when replacing the region would throw away something the user is doing.
    function isBusy(region, fresh) {
        const active = document.activeElement;
        if (isField(active) && region.contains(active) && !active.closest('[data-live-keep]')) return true;

        for (const field of region.querySelectorAll('input, textarea, select')) {
            if (field.closest('[data-live-keep]') || field.type === 'hidden') continue;
            if ((field.type === 'checkbox' || field.type === 'radio') ? field.checked !== field.defaultChecked
                : field.tagName === 'SELECT' ? Array.from(field.options).some(option => option.selected !== option.defaultSelected)
                : field.value !== field.defaultValue) {
                return true;
            }
        }

        // A panel the user opened (e.g. "Hủy đơn") that the server renders hidden.
        for (const element of fresh.querySelectorAll('[id][hidden]')) {
            const current = document.getElementById(element.id);
            if (current && region.contains(current) && !current.hidden) return true;
        }
        return false;
    }

    let notice = null;
    function showNotice() {
        if (notice) return;
        notice = document.createElement('div');
        notice.className = 'pp-live-notice';
        notice.setAttribute('role', 'status');
        const text = document.createElement('span');
        text.textContent = 'Có cập nhật mới trên trang này.';
        const reload = document.createElement('button');
        reload.type = 'button';
        reload.textContent = 'Tải lại';
        reload.addEventListener('click', () => window.location.reload());
        const close = document.createElement('button');
        close.type = 'button';
        close.className = 'pp-live-notice__close';
        close.setAttribute('aria-label', 'Đóng');
        close.textContent = '×';
        close.addEventListener('click', () => { notice.remove(); notice = null; });
        notice.append(text, reload, close);
        document.body.append(notice);
    }

    function swap(region, fresh) {
        // Keep self-refreshing children (their event listeners and typed text survive).
        const kept = new Map();
        region.querySelectorAll('[data-live-keep][id]').forEach(element => kept.set(element.id, element));
        const next = fresh.cloneNode(true);
        kept.forEach((element, id) => next.querySelector(`#${CSS.escape(id)}`)?.replaceWith(element));
        region.replaceChildren(...next.childNodes);
        region.classList.remove('pp-live-flash');
        void region.offsetWidth; // restart the highlight animation
        region.classList.add('pp-live-flash');
    }

    let running = false;
    let again = false;
    async function refresh() {
        if (running) { again = true; return; }
        running = true;
        try {
            const response = await fetch(window.location.href, {
                headers: { 'X-Requested-With': 'live-refresh' },
                cache: 'no-store',
                credentials: 'same-origin'
            });
            // Signed out or redirected elsewhere (e.g. to the login page): leave the page alone.
            if (!response.ok || response.redirected) return;

            const page = new DOMParser().parseFromString(await response.text(), 'text/html');
            const freshRegions = Array.from(page.querySelectorAll('[data-live-region]'));
            let changed = false;
            regions().forEach((region, index) => {
                const fresh = freshRegions[index];
                if (!fresh || fresh.dataset.liveRegion !== region.dataset.liveRegion) return;
                if (fresh.innerHTML === region.innerHTML) return;
                if (isBusy(region, fresh)) { showNotice(); return; }
                // Pages whose scripts bind to elements on load reload instead of re-rendering in place.
                if (region.dataset.liveMode === 'reload') { window.location.reload(); return; }
                swap(region, fresh);
                changed = true;
            });
            if (changed) document.dispatchEvent(new CustomEvent('pp:live-updated'));
        } catch {
            /* network hiccup: the next change or a manual reload will catch up */
        } finally {
            running = false;
            if (again) { again = false; refresh(); }
        }
    }

    let timer = null;
    document.addEventListener('pp:data-changed', event => {
        const change = parse(event.detail?.url);
        if (!change || !regions().some(region => concerns(region, change))) return;
        clearTimeout(timer);
        timer = setTimeout(refresh, 400); // several pushes for one action -> one request
    });

    // A tab left in the background may have missed pushes while the connection slept: catch up when it is shown again.
    document.addEventListener('visibilitychange', () => {
        if (document.visibilityState === 'visible') {
            document.dispatchEvent(new CustomEvent('pp:data-changed', { detail: { url: '*' } }));
        }
    });
})();
