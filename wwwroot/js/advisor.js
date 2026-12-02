// "Tư vấn sản phẩm" quizzes (racket advisor and the other product advisors).
// Once every required question (data-required="Level,Style,...") is answered, each change fetches the results
// partial from data-results-url and swaps it in, so the advice updates instantly without a page reload.
(function () {
    'use strict';
    const form = document.getElementById('advisor-form');
    const results = document.getElementById('advisor-results');
    if (!form || !results) return;

    const required = (form.dataset.required || '').split(',').map(name => name.trim()).filter(Boolean);
    let requestId = 0;

    const complete = () => required.every(name => form.querySelector(`[name="${CSS.escape(name)}"]:checked`));
    const query = () => {
        const params = new URLSearchParams();
        for (const [key, value] of new FormData(form)) {
            if (value !== '') params.append(key, value);
        }
        return params.toString();
    };

    async function refresh() {
        if (!complete()) return;
        const params = query();
        const current = ++requestId;
        results.classList.add('is-loading');
        try {
            const response = await fetch(`${form.dataset.resultsUrl}?${params}`, { headers: { 'X-Requested-With': 'fetch' } });
            if (!response.ok) throw new Error(response.statusText);
            const html = await response.text();
            if (current !== requestId) return;
            results.innerHTML = html;
            history.replaceState(null, '', `${form.getAttribute('action')}?${params}`);
            if (window.innerWidth < 992) results.scrollIntoView({ behavior: 'smooth', block: 'start' });
        } catch {
            form.submit();
        } finally {
            if (current === requestId) results.classList.remove('is-loading');
        }
    }

    form.addEventListener('change', refresh);
    form.addEventListener('submit', event => {
        if (complete()) {
            event.preventDefault();
            refresh();
        }
    });
})();
