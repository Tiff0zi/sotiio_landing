(function () {
  'use strict';

  const copy = {
    title: ['Создать пространство', 'Create a workspace'],
    space: ['Название пространства', 'Workspace name'],
    address: ['Адрес для входа команды', 'Your team’s sign-in address'],
    name: ['Ваше имя', 'Your name'],
    name_hint: ['Как к вам обращаться?', 'What should we call you?'],
    phone: ['Телефон', 'Phone'],
    country: ['Страна и телефонный код', 'Country and calling code'],
    phone_number: ['Номер телефона', 'Phone number'],
    optional: ['необязательно', 'optional'],
    email: ['Электронная почта', 'Email'],
    email_hint: ['Сюда отправим данные для входа администратора и напишем, если возникнут вопросы.',
      'We’ll send your admin sign-in details to this address and use it to contact you if we have questions.'],
    submit: ['Отправить запрос', 'Send request'],
    sending: ['Отправляем запрос…', 'Sending request…'],
    close: ['Закрыть', 'Close'],
    done: ['Готово', 'Done'],
    accepted: ['Запрос принят', 'Request received'],
    detail: ['Как только пространство {domain} будет создано, мы отправим данные для входа администратора на {email}.',
      'Once {domain} is ready, we’ll send your admin sign-in details to {email}.'],
    contact_email: ['Если возникнут вопросы, мы напишем вам на почту.', 'If we have questions, we’ll email you.'],
    contact_phone: ['Если возникнут вопросы, мы напишем вам на почту или позвоним по указанному номеру.',
      'If we have questions, we’ll email you or call the number you provided.'],
    required_space: ['Введите название пространства.', 'Enter a workspace name.'],
    invalid_space: ['Только латинские буквы, от 1 до 20.', 'Use 1–20 letters (A–Z) only.'],
    name_length: ['Имя может содержать до 200 символов.', 'Use up to 200 characters for your name.'],
    phone_unavailable: ['Не удалось проверить номер. Обновите страницу или оставьте телефон пустым.',
      'Phone validation is unavailable. Reload the page or leave the phone field blank.'],
    unavailable: ['Это название недоступно. Выберите другое.', 'This name is unavailable. Choose a different one.'],
    taken: ['Этот адрес уже занят. Выберите другое название.', 'This address is taken. Choose a different name.'],
    invalid_name: ['Укажите ваше имя.', 'Enter your name.'],
    invalid_email: ['Укажите почту в формате name@company.com.', 'Enter an email address such as name@company.com.'],
    invalid_phone: ['Проверьте код страны и номер телефона.', 'Check the country code and phone number.'],
    retry_later: ['Слишком много запросов. Попробуйте позже.', 'Too many requests. Please try again later.'],
    failed: ['Не удалось подтвердить приём запроса. Проверьте подключение и попробуйте позже.',
      'We couldn’t confirm your request. Check your connection and try again later.'],
    rejected: ['Запрос отклонён. Проверьте данные и попробуйте ещё раз.',
      'Your request was declined. Check your details and try again.']
  };
  const prefix = 'landing.space_request.';
  window.SOTIIO_I18N = window.SOTIIO_I18N || [];
  window.SOTIIO_I18N.push(...Object.entries(copy).map(([key, [ru, en]]) => ({
    key: prefix + key, file: 'index.html', page: 'landing',
    text: [{lang: 'Russian', value: ru}, {lang: 'English', value: en}]
  })));

  function init() {
    const trigger = document.querySelector('.workspace-create');
    const dialog = document.getElementById('team-dialog');
    const form = document.getElementById('space-request');
    if (!trigger || !dialog || !form) return;
    const lang = () => document.documentElement.lang === 'ru' ? 'ru' : 'en';
    const t = key => window.SotiioLandingI18n?.t(prefix + key, '') || copy[key][lang() === 'ru' ? 0 : 1];
    const fields = form.querySelector('fieldset');
    const [space, person, email, phone] = ['space_name', 'name', 'email', 'phone'].map(k => form.elements.namedItem(k));
    const inputs = [space, person, email, phone];
    const hint = form.querySelector('#sr-address-info');
    const buttonText = form.querySelector('button[type=submit] span');
    const problem = form.querySelector('.sr-problem');
    const success = dialog.querySelector('#sr-confirmation');
    const successTitle = success.querySelector('h2');
    const close = dialog.querySelector('.sr-close');
    const domain = slug => slug + '.sotiio.com';
    // New requests use a stricter format than existing workspace sign-in URLs.
    const reserved = new Set(['www', 'app', 'api', 'auth', 'n8n', 'keycloak', 'master', 'db']);
    const validSlug = value => /^[a-zA-Z]{1,20}$/.test(value);
    function slugIssue(value) {
      if (!value) return 'required_space';
      if (reserved.has(value.toLowerCase())) return 'unavailable';
      return validSlug(value) ? '' : 'invalid_space';
    }
    function updateAddress() {
      const slug = space.value.trim();
      hint.hidden = !!slug && !!slugIssue(slug);
      hint.querySelector('bdi').textContent = domain(validSlug(slug) ? slug.toLowerCase() : 'space');
    }
    // A long paste must never silently request a different, truncated hostname.
    space.addEventListener('paste', event => {
      const pasted = event.clipboardData?.getData('text');
      if (!pasted) return;
      const next = space.value.slice(0, space.selectionStart) + pasted.trim() + space.value.slice(space.selectionEnd);
      event.preventDefault();
      space.value = next;
      space.dispatchEvent(new Event('input', {bubbles:true}));
    });

    const numbers = window.libphonenumber;
    const country = document.getElementById('sr-country');
    const dial = form.querySelector('.sr-dial');
    const flag = form.querySelector('.sr-flag');
    const flagFor = iso => String.fromCodePoint(...[...iso].map(c => 127397 + c.charCodeAt(0)));
    const exampleFor = iso => numbers.getExampleNumber(iso, window.SotiioPhoneExamples);
    const localPart = parsed => parsed.formatInternational().slice(parsed.countryCallingCode.length + 1).trim();
    function displayCountry() {
      if (!numbers || !country.value) return;
      const iso = country.value;
      const example = exampleFor(iso);
      dial.textContent = '+' + numbers.getCountryCallingCode(iso);
      flag.textContent = flagFor(iso);
      phone.placeholder = example ? localPart(example) : t('phone_number');
    }
    function setupCountries() {
      if (!numbers) {
        country.parentElement.hidden = true;
        phone.placeholder = t('phone_number');
        return;
      }
      const locale = lang();
      const names = typeof Intl.DisplayNames === 'function' ? new Intl.DisplayNames([locale], {type:'region'}) : null;
      const initial = locale === 'ru' ? 'RU' : 'US';
      if (!country.options.length) {
        const list = numbers.getCountries().map(iso => ({
          iso, name: names?.of(iso) || iso, code: numbers.getCountryCallingCode(iso)
        })).sort((a,b) => a.name.localeCompare(b.name, locale));
        for (const {iso,name,code} of list) {
          country.add(new Option(name + ' (+' + code + ')', iso, iso === initial, iso === initial));
        }
      }
      displayCountry();
    }

    function parsePhone() {
      const raw = phone.value.trim();
      if (!numbers || !raw || raw.length > 48 || !/^\+?[\d ().-]+$/.test(raw)) return;
      const value = raw.replace(/^00/, '+');
      const parsed = numbers.parsePhoneNumberFromString(value, {defaultCountry:country.value, extract:false});
      if (!parsed || !parsed.isValid() || !parsed.country || !/^\+[1-9]\d{1,14}$/.test(parsed.number)) return;
      if (!value.startsWith('+') && parsed.countryCallingCode !== numbers.getCountryCallingCode(country.value)) return;
      return parsed;
    }
    function formatPhone() {
      const parsed = parsePhone();
      if (!parsed) return;
      if (parsed.country !== country.value) {
        country.value = parsed.country;
        displayCountry();
      }
      phone.value = localPart(parsed);
    }
    country.addEventListener('change', () => {
      displayCountry();
      problem.textContent = '';
      showError(phone, check(phone));
      if (!phone.hasAttribute('aria-invalid')) formatPhone();
    });
    phone.addEventListener('input', event => {
      // Switch the dial code when a full international number is pasted or autofilled.
      if (/^(?:\+|00)/.test(phone.value.trim()) && event.inputType !== 'insertText') formatPhone();
    });
    phone.addEventListener('blur', formatPhone);

    function showError(input, key) {
      const error = document.getElementById(input.id + '-error');
      error.textContent = key ? t(key) : '';
      if (key) input.setAttribute('aria-invalid', 'true');
      else input.removeAttribute('aria-invalid');
    }
    function check(input) {
      const value = input.value.trim();
      if (input === space) return slugIssue(value);
      if (input === person && !value) return 'invalid_name';
      if (input === person && value.length > 200) return 'name_length';
      if (input === email) {
        const local = value.split('@')[0];
        if (!email.validity.valid || value.length > 254 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(value)
            || local.startsWith('.') || local.endsWith('.') || local.includes('..')) return 'invalid_email';
      }
      if (input === phone && value && !numbers) return 'phone_unavailable';
      if (input === phone && value && !parsePhone()) return 'invalid_phone';
      return '';
    }
    inputs.forEach(input => {
      input.addEventListener('input', () => {
        problem.textContent = '';
        const liveCheck = input === space || input.hasAttribute('aria-invalid');
        showError(input, liveCheck && input.value.trim() ? check(input) : '');
        if (input === space) updateAddress();
      });
      input.addEventListener('blur', () => {
        if (input.value.trim() && !input.hasAttribute('aria-invalid')) showError(input, check(input));
      });
    });
    function setBusy(busy) {
      fields.disabled = busy;
      form.setAttribute('aria-busy', String(busy));
      buttonText.textContent = t(busy ? 'sending' : 'submit');
    }
    function confirmRequest() {
      const values = {domain: domain(space.value), email: email.value};
      // Insert user input as text, including when a value contains markup.
      const detail = success.querySelector('#sr-success-detail');
      detail.replaceChildren(...t('detail').split(/(\{domain\}|\{email\})/).map(part => {
        if (part !== '{domain}' && part !== '{email}') return part;
        const el = document.createElement('bdi');
        el.dir = 'ltr';
        el.textContent = values[part.slice(1, -1)];
        return el;
      }));
      success.querySelector('#sr-contact').textContent = t(phone.value ? 'contact_phone' : 'contact_email');
      form.hidden = true;
      success.hidden = false;
      dialog.setAttribute('aria-labelledby', successTitle.id);
      if (dialog.open) {
        dialog.scrollTop = 0;
        successTitle.focus({preventScroll: true});
      }
    }

    function serverError(status, data) {
      const code = String(data?.code || data?.error || '').toLowerCase();
      if (status === 409 || ['space_taken', 'space_name_taken', 'space_exists'].includes(code)) {
        showError(space, 'taken');
      } else if (code === 'invalid_space_name') {
        showError(space, 'invalid_space');
      } else if (['reserved_space', 'invalid_space'].includes(code)) {
        showError(space, 'unavailable');
      } else if (code === 'invalid_name') showError(person, code);
      else if (code === 'invalid_email') showError(email, code);
      else if (code === 'invalid_phone') showError(phone, code);
      else if (status === 429) problem.textContent = t('retry_later');
      else if (data?.accepted === false || status === 400 || status === 422) problem.textContent = t('rejected');
      else problem.textContent = t('failed');
    }

    form.addEventListener('submit', async event => {
      event.preventDefault();
      if (fields.disabled || form.hidden) return;
      problem.textContent = '';
      for (const input of inputs) input.value = input.value.trim();
      if (validSlug(space.value)) space.value = space.value.toLowerCase();
      updateAddress();
      for (const input of inputs) showError(input, check(input));
      const firstInvalid = form.querySelector('[aria-invalid=true]');
      if (firstInvalid) { firstInvalid.focus(); return; }

      // Same form encoding and explicit acceptance as the other n8n public forms.
      const body = new URLSearchParams(new FormData(form));
      body.set('phone', phone.value ? parsePhone().number : '');
      body.set('lang', lang());
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 15000);
      setBusy(true);
      try {
        const response = await fetch(form.action, {
          method: 'POST', credentials: 'omit', cache: 'no-store', redirect: 'error',
          referrerPolicy: 'no-referrer', body, signal: controller.signal
        });
        const data = await response.json().catch(() => null);
        if (response.ok && data?.accepted === true) confirmRequest();
        else serverError(response.status, data);
      } catch {
        problem.textContent = t('failed');
      } finally {
        clearTimeout(timeout);
        setBusy(false);
        if (dialog.open && !form.hidden) {
          (form.querySelector('[aria-invalid=true]') || problem).focus();
        }
      }
    });

    trigger.addEventListener('click', () => {
      if (dialog.open) return;
      setupCountries();
      updateAddress();
      dialog.showModal();
      dialog.scrollTop = 0;
      const target = !success.hidden ? successTitle : fields.disabled ? close : space;
      target.focus({preventScroll: true});
    });
    close.addEventListener('click', () => dialog.close());
    success.querySelector('button').addEventListener('click', () => dialog.close());
    dialog.addEventListener('click', event => {
      if (event.target !== dialog) return;
      const b = dialog.getBoundingClientRect();
      if (event.clientX < b.left || event.clientX > b.right || event.clientY < b.top || event.clientY > b.bottom) dialog.close();
    });
    dialog.addEventListener('close', () => {
      if (!success.hidden) {
        form.reset();
        success.hidden = true;
        form.hidden = false;
        success.querySelector('#sr-success-detail').replaceChildren();
        dialog.setAttribute('aria-labelledby', 'space-request-title');
        updateAddress();
      }
      trigger.focus({preventScroll: true});
    });
    trigger.disabled = false;
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init, {once:true});
  else init();
})();
