// Identity pages: show/hide toggle on every password field.
(function () {
    'use strict';
    document.querySelectorAll('input[type="password"]').forEach((input) => {
        const holder = input.closest('.form-floating') || input.parentElement;
        if (!holder || holder.querySelector('.identity-password__toggle')) return;
        holder.classList.add('identity-password');
        const button = document.createElement('button');
        button.type = 'button';
        button.className = 'identity-password__toggle';
        button.setAttribute('aria-label', 'Hiện mật khẩu');
        button.innerHTML = '<i class="fa fa-eye" aria-hidden="true"></i>';
        button.addEventListener('click', () => {
            const show = input.type === 'password';
            input.type = show ? 'text' : 'password';
            button.setAttribute('aria-label', show ? 'Ẩn mật khẩu' : 'Hiện mật khẩu');
            button.innerHTML = `<i class="fa ${show ? 'fa-eye-slash' : 'fa-eye'}" aria-hidden="true"></i>`;
            input.focus();
        });
        holder.append(button);
    });
})();
