// Order support thread: send without reloading, quick replies, Enter to send, live refresh over SignalR
// (notifications.js re-dispatches "OrderMessageReceived" as the DOM event "pp:order-message").
(function () {
    'use strict';
    if (window.ppOrderChatReady) return; // the partial may be rendered once per page, guard anyway
    window.ppOrderChatReady = true;

    function init(chat) {
        const thread = chat.querySelector('[data-chat-thread]');
        const form = chat.querySelector('[data-chat-form]');
        const textarea = form.querySelector('textarea');
        const button = form.querySelector('button[type="submit"]');
        const error = chat.querySelector('[data-chat-error]');
        const orderId = Number(chat.dataset.orderId);

        const scrollToEnd = () => { thread.scrollTop = thread.scrollHeight; };
        const showError = (text) => { error.textContent = text; error.hidden = !text; };
        scrollToEnd();

        async function refresh() {
            const response = await fetch(chat.dataset.threadUrl, { headers: { 'X-Requested-With': 'fetch' } });
            if (response.ok) {
                thread.innerHTML = await response.text();
                scrollToEnd();
            }
        }

        form.addEventListener('submit', async (event) => {
            event.preventDefault();
            if (!textarea.value.trim()) {
                textarea.focus();
                return;
            }

            button.disabled = true;
            showError('');
            try {
                const response = await fetch(form.action, {
                    method: 'POST',
                    body: new FormData(form),
                    headers: { 'X-Requested-With': 'fetch' }
                });
                const text = await response.text();
                if (!response.ok) {
                    showError(text || 'Không gửi được tin nhắn, vui lòng thử lại.');
                    return;
                }

                thread.innerHTML = text;
                textarea.value = '';
                scrollToEnd();
            } catch {
                showError('Mất kết nối, vui lòng thử lại.');
            } finally {
                button.disabled = false;
                textarea.focus();
            }
        });

        // Enter sends, Shift+Enter adds a new line.
        textarea.addEventListener('keydown', (event) => {
            if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) {
                event.preventDefault();
                form.requestSubmit();
            }
        });

        chat.addEventListener('click', (event) => {
            const chip = event.target instanceof Element ? event.target.closest('[data-chat-fill]') : null;
            if (chip) {
                textarea.value = chip.dataset.chatFill;
                textarea.focus();
            }
        });

        document.addEventListener('pp:order-message', (event) => {
            if (event.detail && Number(event.detail.orderId) === orderId) {
                refresh();
            }
        });
    }

    const start = () => {
        document.querySelectorAll('.order-chat').forEach(init);
        // Links from notifications / unread badges end with #order-chat: bring the thread into view.
        if (window.location.hash === '#order-chat') {
            setTimeout(() => document.getElementById('order-chat')?.scrollIntoView({ block: 'start' }), 50);
        }
    };
    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', start);
    } else {
        start();
    }
})();
