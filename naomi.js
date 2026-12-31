// Кадры из Naomi Studio 07. Смещения таза измерены в тысячных долях высоты кадра.
function createNaomi(root, translate, reducedMotion) {
  root.append(document.querySelector('#character').content.cloneNode(true));
  const model = root.querySelector('.model');
  const figure = model.querySelector('img');
  const bubble = root.querySelector('.speech');
  const phrase = root.querySelector('.phrase');
  const walk = root.querySelector('.walk');
  const speak = root.querySelector('.speak');
  const voice = window.speechSynthesis;
  const offsets = [
    0,0,0,-1,-3,-8,-9,-5,3,13,23,30,38,47,54,61,67,75,83,93,104,117,
    133,151,170,191,213,236,260,285,313,342,371,401,431,462,493,524,
    556,587,619,650,682,714,745,777,808,839,870,900,931,960,987,1012,
    1037,1062,1086,1109,1132,1153,1172,1188,1202,1214,1224,1231,1237,1240
  ];
  const tips = [
    ['Я Наоми. Погладь меня или нажми на стрелки, и я пройдусь.', 'I’m Naomi. Give me a pat or use the arrows to take me for a walk.'],
    ['Видишь лису у часов? Нажми на неё, я покажу остров.', 'See the fox by the clock? Click it to explore the island.'],
    ['Давай выберем цвет. Следи за кончиком лисьего хвоста.', 'Pick a colour and watch the tip of the fox’s tail.'],
    ['Свой трек можно открыть во вкладке «Музыка».', 'Try opening a track of your own in the Music tab.'],
    ['Нажми на название месяца, чтобы вернуться к сегодняшней дате.', 'Click the month to jump back to today.']
  ];
  const actions = {
    react: { cols: 8, rows: 6, duration: 2800 },
    walk: { cols: 10, rows: 8, duration: 5400 }
  };
  let tip = 0, current = tips[0], active = '', left = false, utterance;

  function stopVoice() {
    if (utterance) voice.cancel();
    utterance = null;
  }

  function update() {
    stopVoice();
    phrase.textContent = translate(...current);
    const lang = document.documentElement.lang;
    const available = voice?.getVoices().find(v => v.lang.toLowerCase().startsWith(lang));
    speak.hidden = !available || !window.SpeechSynthesisUtterance;
    speak.onclick = () => {
      stopVoice();
      utterance = new SpeechSynthesisUtterance(phrase.textContent);
      utterance.lang = available.lang;
      utterance.voice = available;
      voice.speak(utterance);
    };
  }

  function say(pair) {
    current = pair;
    bubble.hidden = false;
    update();
  }

  function hint(index) {
    tip = index;
    say(tips[index]);
  }

  async function animate(key) {
    if (active === 'walk' || (active && key === 'react')) return;
    active = key;
    const action = actions[key];
    const moving = key === 'walk';
    function finish() {
      if (moving) {
        left = !left;
        root.classList.toggle('left', left);
      }
      root.classList.remove('walking');
      figure.style.removeProperty('opacity');
      model.removeAttribute('style');
      active = '';
    }
    if (reducedMotion.matches) return finish();
    if (!action.image) {
      action.image = new Image();
      action.image.src = 'assets/' + key + '.webp';
    }
    try {
      await action.image.decode();
    } catch {
      action.image = null;
      if (active === key) finish();
      return;
    }
    if (active !== key) return;
    if (moving) root.classList.add('walking');
    const start = performance.now();
    const { cols, rows, duration } = action;
    // Для узкой арки берём вход, два шага и разворот из той же походки.
    const short = moving && root.clientWidth < model.offsetHeight * 1.1;
    const skip = short ? 30 : 0;
    const travel = short ? offsets[49] - offsets[19] : 0;
    figure.style.opacity = '0';
    model.style.backgroundImage = 'url(' + action.image.src + ')';
    model.style.backgroundSize = cols * 100 + '% ' + rows * 100 + '%';
    let last = -1;
    function frame(now) {
      if (active !== key) return;
      const tick = Math.max(0, Math.floor((now - start) / duration * cols * rows));
      const i = tick < 19 ? tick : tick + skip;
      if (i >= cols * rows || reducedMotion.matches) {
        finish();
        return;
      }
      if (last !== i) {
        last = i;
        model.style.backgroundPosition = (i % cols * 100 / (cols - 1)) + '% ' +
          (Math.floor(i / cols) * 100 / (rows - 1)) + '%';
        if (moving) {
          const offset = (offsets[i] ?? 1240) - (tick < 19 ? 0 : travel);
          const distance = (root.clientWidth - model.offsetWidth) * offset / (1240 - travel);
          model.style.transform = left ? 'translateX(' + distance + 'px)' :
            'translateX(' + -distance + 'px) scaleX(-1)';
        }
      }
      requestAnimationFrame(frame);
    }
    requestAnimationFrame(frame);
  }

  model.onclick = () => {
    say(['Мур-р. Мне нравится, когда меня гладят.', 'Purr. I love a good head pat.']);
    animate('react');
  };
  model.onpointermove = event => {
    if (event.pointerType !== 'mouse' || active || reducedMotion.matches) return;
    const { top, height } = model.getBoundingClientRect();
    const y = (event.clientY - top) / height;
    if (y > .12 && y < .28) animate('react');
  };
  walk.onclick = () => {
    if (active === 'walk') return;
    say(['Так лучше видно?', 'Better view from here?']);
    animate('walk');
  };
  phrase.onclick = root.querySelector('.another').onclick = () => hint((tip + 1) % tips.length);
  root.querySelector('.hide').onclick = () => {
    stopVoice();
    bubble.hidden = true;
    model.focus({preventScroll: true});
  };
  voice?.addEventListener('voiceschanged', update);
  return { update, say, hint };
}
