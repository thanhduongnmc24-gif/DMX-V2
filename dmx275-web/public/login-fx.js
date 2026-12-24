/* ============================================================================
 * DMX275 — Interactive Login Screen FX (Flip Tagline, Twinkles, Tilt, Mascot)
 * ============================================================================ */
(function () {
  const FLIP_WORDS = ['nhanh hơn', 'gọn hơn', 'chuẩn hơn', 'wow hơn'];
  const ERR_BUBBLES = [
    'Hmm… kiểm tra lại nha 🤨',
    'Sai mật khẩu rồi nè 😅',
    'Gõ chậm lại tí xem nào 👀',
    'Ủa? Caps Lock đang bật hả? 🤔',
  ];
  let flipIdx = 0;
  let errCount = 0;
  let bubbleTimer = null;

  function initTwinkles() {
    const host = document.getElementById('dmx-lfx-twinkles');
    if (!host || host.dataset.ready) return;
    host.dataset.ready = '1';
    const coords = [
      [8, 18], [18, 72], [24, 34], [36, 12], [44, 84], [58, 22],
      [68, 78], [76, 30], [84, 62], [92, 16], [14, 52], [88, 86],
    ];
    coords.forEach(([x, y], i) => {
      const s = document.createElement('span');
      s.className = 'dmx-lfx-tw';
      s.textContent = i % 2 === 0 ? '✦' : '✧';
      s.style.left = `${x}%`;
      s.style.top = `${y}%`;
      s.style.animationDelay = `${(i * 0.37).toFixed(2)}s`;
      host.appendChild(s);
    });
  }

  function initFlipTagline() {
    const el = document.getElementById('dmx-lfx-flip');
    if (!el || el.dataset.ready) return;
    el.dataset.ready = '1';
    setInterval(() => {
      if (document.getElementById('login-screen')?.classList.contains('hidden')) return;
      el.classList.add('flipping');
      setTimeout(() => {
        flipIdx = (flipIdx + 1) % FLIP_WORDS.length;
        el.textContent = FLIP_WORDS[flipIdx];
        el.classList.remove('flipping');
      }, 220);
    }, 2600);
  }

  function initMouseParallax() {
    const screen = document.getElementById('login-screen');
    const card = screen?.querySelector('.login-card');
    if (!screen || !card || screen.dataset.tiltReady) return;
    if (window.matchMedia('(hover: none) and (pointer: coarse)').matches) return;
    screen.dataset.tiltReady = '1';

    screen.addEventListener('mousemove', (e) => {
      if (screen.classList.contains('hidden')) return;
      const nx = (e.clientX / window.innerWidth - 0.5) * 2;
      const ny = (e.clientY / window.innerHeight - 0.5) * 2;
      document.documentElement.style.setProperty('--px', nx.toFixed(3));
      document.documentElement.style.setProperty('--py', ny.toFixed(3));
      if (!card.classList.contains('shake')) {
        card.style.transform = `rotateY(${(nx * 4.2).toFixed(2)}deg) rotateX(${(-ny * 4.2).toFixed(2)}deg)`;
      }
    });
    screen.addEventListener('mouseleave', () => {
      card.style.transform = '';
    });
  }

  function initPasswordPeekAndToggle() {
    const pwInp = document.getElementById('login-password');
    const eyeBtn = document.getElementById('dmx-pw-eye');
    const bot = document.getElementById('dmx-lfx-bot');
    if (pwInp && !pwInp.dataset.fxReady) {
      pwInp.dataset.fxReady = '1';
      pwInp.addEventListener('focus', () => {
        if (pwInp.type === 'password') bot?.classList.add('is-peek');
      });
      pwInp.addEventListener('blur', () => {
        bot?.classList.remove('is-peek');
      });
      pwInp.addEventListener('input', () => {
        pwInp.classList.remove('has-err');
      });
    }
    if (eyeBtn && pwInp && !eyeBtn.dataset.fxReady) {
      eyeBtn.dataset.fxReady = '1';
      eyeBtn.addEventListener('click', () => {
        const show = pwInp.type === 'password';
        pwInp.type = show ? 'text' : 'password';
        eyeBtn.textContent = show ? '🙈' : '👁️';
        bot?.classList.toggle('is-peek', !show && document.activeElement === pwInp);
      });
    }
  }

  function spawnParticles() {
    const host = document.getElementById('dmx-lfx-particles');
    if (!host) return;
    const symbols = ['✦', '★', '♥', '✧', '✦'];
    const colors = ['#ff4d8d', '#ffd400', '#ff8ab5', '#ffffff', '#7cc4ff'];
    for (let i = 0; i < 12; i++) {
      const p = document.createElement('span');
      p.className = 'dmx-lfx-puff';
      p.textContent = symbols[i % symbols.length];
      p.style.color = colors[i % colors.length];
      const dx = (Math.random() - 0.5) * 120;
      const dy = -30 - Math.random() * 64;
      const dr = (Math.random() - 0.5) * 70;
      p.style.setProperty('--dx', `${dx.toFixed(0)}px`);
      p.style.setProperty('--dy', `${dy.toFixed(0)}px`);
      p.style.setProperty('--dr', `${dr.toFixed(0)}deg`);
      p.style.left = `${(Math.random() - 0.5) * 28}px`;
      host.appendChild(p);
      setTimeout(() => p.remove(), 950);
    }
  }

  function triggerError(message) {
    const screen = document.getElementById('login-screen');
    const card = screen?.querySelector('.login-card');
    const bot = document.getElementById('dmx-lfx-bot');
    const say = document.getElementById('dmx-lfx-say');
    const pwInp = document.getElementById('login-password');

    if (card) {
      card.style.transform = '';
      card.classList.remove('shake');
      void card.offsetWidth;
      card.classList.add('shake');
      setTimeout(() => card.classList.remove('shake'), 550);
    }

    if (bot) {
      bot.classList.remove('is-error');
      void bot.offsetWidth;
      bot.classList.add('is-error');
      setTimeout(() => bot.classList.remove('is-error'), 1800);
    }

    if (pwInp) pwInp.classList.add('has-err');

    if (say) {
      const text = message && message.includes('khóa')
        ? 'Tạm khóa rồi, đợi xíu nhé ⏳'
        : ERR_BUBBLES[errCount % ERR_BUBBLES.length];
      errCount += 1;
      say.textContent = text;
      say.classList.remove('hidden');
      say.style.animation = 'none';
      void say.offsetWidth;
      say.style.animation = '';
      if (bubbleTimer) clearTimeout(bubbleTimer);
      bubbleTimer = setTimeout(() => say.classList.add('hidden'), 3800);
    }

    spawnParticles();
  }

  function triggerSuccess() {
    const say = document.getElementById('dmx-lfx-say');
    const pwInp = document.getElementById('login-password');
    if (pwInp) pwInp.classList.remove('has-err');
    if (say) say.classList.add('hidden');
    errCount = 0;
  }

  function init() {
    initTwinkles();
    initFlipTagline();
    initMouseParallax();
    initPasswordPeekAndToggle();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }

  window.DMXLoginFX = { init, triggerError, triggerSuccess };
})();
