(() => {
  'use strict';
  const $ = selector => document.querySelector(selector);
  const all = selector => [...document.querySelectorAll(selector)];
  const page = document.body.className;
  const here = $('.views a[data-page="' + page + '"]');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const query = new URLSearchParams(location.search);
  let language = query.get('lang') === 'en' ? 'en' : 'ru';
  const tr = (ru, en) => language === 'ru' ? ru : en;
  const naomi = createNaomi($('.companion'), tr, reduced);
  here?.setAttribute('aria-current', 'page');

  function menu(open) {
    $('#toggle').setAttribute('aria-expanded', open);
    $('#links').classList.toggle('open', open);
    if (open && here) $('.views').open = false;
  }
  $('#toggle').onclick = () => menu(!$('#links').classList.contains('open'));
  document.addEventListener('click', event => {
    if (here && !event.target.closest('.views')) $('.views').open = false;
    if (!event.target.closest('#toggle')) menu(false);
  });
  document.addEventListener('keydown', event => {
    if (event.key !== 'Escape') return;
    if ($('.views')?.open) {
      $('.views').open = false;
      $('.views summary').focus();
    }
    if ($('#links').classList.contains('open')) {
      menu(false);
      $('#toggle').focus();
    }
  });

  for (const panel of all('.panel')) panel.append($('#strip').content.cloneNode(true));
  const tones = [
    ['#ffb78b', '#994521', 'Персиковый', 'Peach'],
    ['#a7e5ce', '#18644f', 'Мятный', 'Mint'],
    ['#cbb9ff', '#6540a0', 'Лавандовый', 'Lavender'],
    ['#99d5fa', '#175f93', 'Голубой', 'Sky']
  ];
  const walls = ['dusk', 'lake', 'dawn', 'night'];
  let accent = page === 'naomi' ? 2 : page === 'workshop' ? 1 : 0;
  let wall = page === 'workshop' ? 1 : page === 'naomi' ? 2 : 0;
  let bottom = false;
  const style = document.body.style;
  function palette() {
    style.setProperty('--tone', tones[accent][0]);
    style.setProperty('--ink', tones[accent][1]);
    all('.tones input').forEach(input => input.checked = Number(input.value) === accent);
    drawFoxes();
  }
  all('.tones').forEach((group, id) => {
    group.setAttribute('role', 'group');
    tones.forEach(([colour], i) => {
      const input = document.createElement('input');
      input.type = 'radio';
      input.name = 'accent' + id;
      input.value = i;
      input.style.setProperty('--swatch', colour);
      input.onchange = () => {
        accent = i;
        palette();
        naomi.say([tones[i][2] + ' акцент. Теперь и хвост у лисы в тон.', tones[i][3] + ' accent. Even the fox’s tail matches.']);
      };
      group.append(input);
    });
  });

  function placement() {
    document.body.classList.toggle('bottom', bottom);
    for (const label of all('.place span')) label.textContent = bottom ? tr('Панель вверх', 'Move up') : tr('Панель вниз', 'Move down');
  }
  for (const button of all('.place')) button.onclick = () => {
    bottom = !bottom;
    placement();
    naomi.say(bottom ? ['Оставлю место для панели внизу.', 'I’ll make room for the panel below.'] :
      ['Часы снова наверху.', 'The clock is back on top.']);
  };
  $('.slider input').oninput = event => {
    style.setProperty('--opacity', event.target.value + '%');
    $('output').value = event.target.value + '%';
  };
  function wallpaper() {
    document.body.dataset.wall = walls[wall];
    for (const spaces of all('.spaces')) {
      const selected = Number(spaces.querySelector('[aria-pressed="true"]').textContent);
      spaces.closest('.desktop').dataset.wall = walls[(wall + selected - 1) % walls.length];
    }
  }
  for (const button of all('.wallpaper')) button.onclick = () => {
    wall = (wall + 1) % walls.length;
    wallpaper();
    naomi.say([
      ['Лиса вернулась на утёс.', 'The fox is back on the cliff.'],
      ['Похоже, лиса уже у озера.', 'Looks like the fox made it to the lake.'],
      ['Над горами светает.', 'First light over the mountains.'],
      ['Луна уже над водой.', 'The moon is out over the water.']
    ][wall]);
  };
  for (const button of all('.spaces button')) button.onclick = () => {
    for (const other of all('.spaces button')) other.setAttribute('aria-pressed', button.textContent === other.textContent);
    wallpaper();
    naomi.say(['У каждого пространства свои обои.', 'Each workspace has its own wallpaper.']);
  };

  // Та же сетка и порядок цветов, что в ui/modules/island/Fox.qml.
  function fox(canvas, pose = { rest: 1 }) {
    const palette = ['', '#ff9746', '#fff0cb', '#94472e', '#c75229', '#ff9746', tones[accent][0], '#2a1927'];
    const ctx = canvas.getContext('2d');
    ctx.clearRect(0, 0, 52, 30);
    window.render(pose).forEach((ink, i) => {
      if (!ink) return;
      ctx.fillStyle = palette[ink];
      ctx.fillRect(i % 52, Math.floor(i / 52), 1, 1);
    });
  }
  const drawFoxes = () => all('canvas').forEach(canvas => fox(canvas));
  function expand(open) {
    $('#panes').hidden = !open;
    $('#island .live-clock').setAttribute('aria-expanded', open);
  }
  for (const clock of all('.live-clock')) {
    const canvas = clock.querySelector('canvas');
    clock.onpointerenter = () => {
      if (!reduced.matches) fox(canvas, { rest: 0, head: 1, tail: 2 });
    };
    clock.onpointerleave = () => fox(canvas);
    clock.onclick = () => expand(clock.tagName === 'A' || $('#panes').hidden);
  }
  function now() {
    const date = new Date();
    for (const node of all('time')) {
      node.dateTime = date.toTimeString().slice(0, 5);
      node.textContent = node.dateTime;
    }
    for (const node of all('.date')) node.textContent = date.toLocaleDateString(language, { day: 'numeric', month: 'short' });
  }
  setInterval(now, 10000);
  for (const button of all('.tabs button')) button.onclick = () => {
    for (const item of all('.tabs button')) {
      item.setAttribute('aria-pressed', item === button);
      document.getElementById(item.getAttribute('aria-controls')).hidden = item !== button;
    }
  };

  const forecast = [
    [16, 'Ясно', 'Clear'], [14, 'Облачно', 'Cloudy'], [11, 'Туман', 'Fog'],
    [9, 'Дождь', 'Rain'], [1, 'Снег', 'Snow'], [8, 'Гроза', 'Thunderstorm']
  ];
  let day = 0;
  function weather() {
    $('.days').replaceChildren();
    forecast.forEach(([temp, ru, en], index) => {
      const date = new Date();
      date.setDate(date.getDate() + index);
      const button = document.createElement('button');
      button.textContent = date.toLocaleDateString(language, {weekday:'short'});
      button.setAttribute('aria-pressed', index === day);
      button.onclick = () => {
        day = index;
        for (const item of all('.days button')) item.setAttribute('aria-pressed', item === button);
        $('.forecast').style.backgroundPosition = (index % 2 * 100) + '% ' + (Math.floor(index / 2) * 50) + '%';
        $('.forecast strong').textContent = temp + '°';
        $('.forecast span').textContent = tr(ru, en);
      };
      $('.days').append(button);
      if (index === day) button.click();
    });
  }

  let month = 0;
  function calendar() {
    const today = new Date();
    const first = new Date(today.getFullYear(), today.getMonth() + month, 1);
    $('#today').textContent = first.toLocaleDateString(language, {month:'long', year:'numeric'});
    $('#today').title = tr('Вернуться к сегодняшней дате', 'Back to today');
    const dates = $('.dates');
    dates.replaceChildren();
    const size = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate();
    for (let i = 1; i <= size; i++) {
      const span = document.createElement('span');
      span.textContent = i;
      if (i === 1) span.style.gridColumnStart = (first.getDay() + 6) % 7 + 1;
      if (!month && today.getDate() === i) span.setAttribute('aria-current', 'date');
      dates.append(span);
    }
  }
  all('.months button').forEach((button, i) => {
    button.onclick = () => {
      month = i === 1 ? 0 : month + i - 1;
      calendar();
    };
  });

  const audio = $('audio');
  const file = $('#player input');
  $('#choose').onclick = () => file.click();
  file.onchange = () => {
    const track = file.files[0];
    if (!track) return;
    if (audio.src) URL.revokeObjectURL(audio.src);
    $('.track strong').textContent = track.name;
    audio.src = URL.createObjectURL(track);
    audio.hidden = false;
    audio.play().catch(() => {});
  };
  audio.onerror = () => {
    $('#player small').textContent = tr('Не удалось открыть этот файл', 'Cannot open this file');
  };
  audio.onloadedmetadata = () => {
    $('#player small').textContent = tr('Файл остаётся на устройстве', 'The file stays on this device');
  };

  let step = 0;
  function tour() {
    if (!$('#tour')) return;
    all('#tour section').forEach((section, i) => section.hidden = step !== i);
    $('#count').textContent = (step + 1) + ' / 3';
    $('progress').value = step + 1;
    $('#next span').textContent = [tr('Начать экскурсию', 'Start the tour'), tr('К палитре', 'Pick a colour'), tr('Ещё раз', 'Restart tour')][step];
  }
  if ($('#tour')) {
    for (const button of [$('#back'), $('#next')]) button.onclick = () => {
      step = (step + (button.id === 'back' ? 2 : 1)) % 3;
      tour();
      naomi.hint(step);
    };
  }

  const dialog = $('dialog');
  for (const link of all('.preview')) link.onclick = event => {
    if (!dialog.showModal || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    dialog.showModal();
  };
  dialog.onclick = event => { if (event.target === dialog) dialog.close(); };

  let reset;
  $('#copy').onclick = async () => {
    const code = $('code');
    try {
      await navigator.clipboard.writeText(code.textContent);
      $('#copy').textContent = tr('Скопировано', 'Copied');
    } catch {
      window.getSelection()?.selectAllChildren(code);
      $('#copy').textContent = tr('Нажмите Ctrl+C', 'Press Ctrl+C');
    }
    clearTimeout(reset);
    reset = setTimeout(() => $('#copy').textContent = tr('Скопировать', 'Copy'), 2800);
  };

  const texts = all('[data-en]').map(node => [node, node.textContent, node.dataset.en]);
  const labels = all('[data-label]').map(node => [node, node.getAttribute('aria-label'), node.dataset.label]);
  function localize() {
    document.documentElement.lang = language;
    for (const [node, ru, en] of texts) node.textContent = tr(ru, en);
    for (const [node, ru, en] of labels) {
      node.title = tr(ru, en);
      node.setAttribute('aria-label', node.title);
    }
    if (here) {
      $('.views summary span').textContent = here.textContent;
      $('.views summary').setAttribute('aria-label', tr('Вариант сайта', 'Site version') + ' · ' + here.textContent);
      document.title = 'Hoshira Shell — ' + here.textContent + ' · Niri / Biri';
      for (const link of all('.views a')) link.search = '?lang=' + language;
    } else {
      document.title = tr('Hoshira Shell — рабочий стол для Niri и Biri', 'Hoshira Shell — desktop for Niri and Biri');
    }
    for (const button of all('.languages button')) button.setAttribute('aria-pressed', button.lang === language);
    for (const group of all('.tones')) {
      group.setAttribute('aria-label', tr('Акцент', 'Accent'));
      group.dataset.caption = tr('Акцент', 'Accent');
    }
    for (const input of all('.tones input')) {
      const [, , ru, en] = tones[input.value];
      input.title = tr(ru, en);
      input.setAttribute('aria-label', input.title);
    }
    for (const button of all('.spaces button')) button.title = tr('Пространство ', 'Workspace ') + button.textContent;
    if (file.files.length) $('.track strong').textContent = file.files[0].name;
    now();
    weather();
    calendar();
    placement();
    tour();
    naomi.update();
  }
  for (const button of all('.languages button')) button.onclick = () => {
    language = button.lang;
    localize();
    if (location.protocol !== 'file:') history.replaceState(null, '', '?lang=' + language + location.hash);
  };
  palette();
  wallpaper();
  localize();
})();
