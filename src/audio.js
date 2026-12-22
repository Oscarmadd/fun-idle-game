/** Every sound in the game, built from noise and tones. Silent until `enable()` is called from a click. */

/** Crack brightness, body pitch, length, and how much low end. */
const GUNS = {
  pm9: [5200, 190, 0.13, 0.55], breaker: [2600, 95, 0.34, 1], kestrel: [5600, 220, 0.1, 0.5], kr5: [6000, 140, 0.17, 0.75], vk308: [4600, 105, 0.26, 0.95],
  longbow: [3800, 72, 0.5, 1.15], harrow: [4000, 90, 0.36, 1], mauler: [4600, 112, 0.2, 0.9], wisp: [2400, 170, 0.09, 0.3],
};
/** Clicks that make up a reload, as seconds in and pitch. */
const RELOADS = { breaker: [[0.05, 900], [0.2, 520]], longbow: [[0.1, 700], [0.5, 480], [1.5, 620], [1.85, 1100]], other: [[0.08, 800], [0.35, 420], [1.15, 560], [1.5, 1200]] };

export class Sound {
  #ctx = null;
  #out = null;
  #noise = null;
  #beds = null;
  /** Share of the full weather sound, from the pause menu. */
  weather = 0.6;
  #volume = 0.7;
  #beat = 0;
  on = false;

  enable(on) {
    this.on = on;
    if (on && !this.#ctx) this.#open();
    if (this.#out) this.#out.gain.value = on ? this.#volume * 1.1 : 0;
  }

  set volume(v) {
    this.#volume = v;
    if (this.#out) this.#out.gain.value = this.on ? v * 1.1 : 0;
  }

  #open() {
    try {
      const ctx = new AudioContext();
      this.#ctx = ctx;
      // Keeps a firefight from clipping.
      const press = ctx.createDynamicsCompressor();
      press.threshold.value = -16;
      press.ratio.value = 6;
      press.release.value = 0.18;
      this.#out = ctx.createGain();
      this.#out.connect(press).connect(ctx.destination);
      this.#noise = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
      const data = this.#noise.getChannelData(0);
      for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
    } catch {
      this.on = false;
    }
  }

  /** Where a sound sits: quieter and duller with distance, and off to one side. */
  #place({ volume = 1, pan = 0, muffle = 0 }) {
    const gain = this.#ctx.createGain();
    const side = this.#ctx.createStereoPanner();
    const dull = this.#ctx.createBiquadFilter();
    gain.gain.value = volume;
    side.pan.value = pan;
    dull.type = 'lowpass';
    dull.frequency.value = 18000 * (1 - muffle) ** 2 + 350;
    gain.connect(dull).connect(side).connect(this.#out);
    return gain;
  }

  #tone(to, freq, length, { type = 'square', gain = 0.2, slide = freq, delay = 0 } = {}) {
    const t = this.#ctx.currentTime + delay;
    const osc = this.#ctx.createOscillator();
    const amp = this.#ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, t);
    osc.frequency.exponentialRampToValueAtTime(Math.max(20, slide), t + length);
    amp.gain.setValueAtTime(gain, t);
    amp.gain.exponentialRampToValueAtTime(0.001, t + length);
    osc.connect(amp).connect(to);
    osc.start(t);
    osc.stop(t + length);
  }

  #hiss(to, length, { cutoff = 2000, slide = cutoff, gain = 0.3, delay = 0, type = 'lowpass', q = 0.7, rise = 0 } = {}) {
    const t = this.#ctx.currentTime + delay;
    const src = this.#ctx.createBufferSource();
    const filter = this.#ctx.createBiquadFilter();
    const amp = this.#ctx.createGain();
    src.buffer = this.#noise;
    filter.type = type;
    filter.Q.value = q;
    filter.frequency.setValueAtTime(cutoff, t);
    filter.frequency.exponentialRampToValueAtTime(Math.max(40, slide), t + length);
    amp.gain.setValueAtTime(rise ? 0.001 : gain, t);
    if (rise) amp.gain.exponentialRampToValueAtTime(gain, t + rise);
    amp.gain.exponentialRampToValueAtTime(0.001, t + length);
    src.connect(filter).connect(amp).connect(to);
    src.start(t, Math.random() * 1.2, length);
  }

  /** A small piece of metal moving. */
  #click(to, pitch, delay = 0, gain = 0.22) {
    this.#hiss(to, 0.035, { cutoff: pitch * 3.4, gain, delay, type: 'bandpass', q: 2.5 });
    this.#tone(to, pitch, 0.03, { slide: pitch * 0.6, gain: gain * 0.35, delay, type: 'triangle' });
  }

  /** `where` places the sound. `data` is whatever the event said. */
  play(name, data = {}, where = {}) {
    if (!this.on || !this.#ctx) return;
    const to = this.#place(where);
    const far = where.muffle ?? 0;
    const notes = (list, step, opts) => list.forEach((f, i) => this.#tone(to, f, 0.16, { ...opts, delay: i * step }));
    const sounds = {
      shot: () => {
        const [bright, body, length, low] = GUNS[data.gun];
        if (data.quiet) {
          this.#hiss(to, 0.07, { cutoff: 1700, slide: 500, gain: 0.35 });
          return this.#click(to, 520, 0.02, 0.12);
        }
        const wobble = 0.94 + Math.random() * 0.12;
        this.#hiss(to, 0.025, { cutoff: bright, gain: 1.2 * (1 - far), type: 'highpass' });
        this.#hiss(to, length, { cutoff: bright * wobble, slide: 260, gain: 1.4 });
        this.#tone(to, body * wobble, length * 0.7, { slide: 38, gain: 0.95 * low, type: 'sine' });
        // The valley answering.
        this.#hiss(to, 0.5 + length * 2, { cutoff: 900, slide: 120, gain: 0.13 + far * 0.18, delay: 0.05 });
      },
      dry: () => this.#click(to, 1500, 0, 0.3),
      reload: () => { for (const [at, pitch] of RELOADS[data.gun] ?? RELOADS.other) this.#click(to, pitch, at, data.theirs ? 0.16 : 0.26); },
      swap: () => { this.#hiss(to, 0.16, { cutoff: 900, slide: 2200, gain: 0.12, type: 'bandpass' }); this.#click(to, 640, 0.22); },
      step: () => {
        const loud = { run: 0.34, walk: 0.17, sneak: 0.06 }[data.pace];
        const on = { hard: [1500, 0.05], wood: [620, 0.08], wet: [2600, 0.13] }[data.ground] ?? [800, 0.09];
        this.#hiss(to, on[1], { cutoff: on[0] * (0.85 + Math.random() * 0.3), slide: 180, gain: loud * (data.mine ? 0.7 : 1.5), type: data.ground === 'wet' ? 'bandpass' : 'lowpass' });
        this.#tone(to, 85, 0.06, { slide: 45, gain: loud * 0.5, type: 'sine' });
      },
      whizz: () => this.#hiss(to, 0.13, { cutoff: 5200, slide: 1100, gain: 0.4, type: 'bandpass', q: 5 }),
      spark: () => this.#hiss(to, 0.06, { cutoff: 3600, slide: 700, gain: 0.16, type: 'bandpass', q: 1.5 }),
      hit: () => { this.#hiss(to, 0.06, { cutoff: data.stopped ? 3800 : 900, slide: 200, gain: 0.4 }); if (data.head) this.#click(to, 1900, 0, 0.3); },
      hurt: () => { this.#tone(to, 130, 0.16, { slide: 48, gain: 0.55, type: 'sine' }); this.#hiss(to, 0.1, { cutoff: data.stopped ? 3400 : 1000, slide: 160, gain: 0.5 }); },
      kill: () => { this.#hiss(to, 0.2, { cutoff: 420, slide: 90, gain: 0.5, delay: 0.12 }); this.#tone(to, 80, 0.16, { slide: 36, gain: 0.3, type: 'sine', delay: 0.12 }); },
      alerted: () => this.#tone(to, 150 + Math.random() * 40, 0.13, { slide: 100, gain: 0.12, type: 'sawtooth' }),
      unlock: () => { for (const [at, pitch] of [[0, 1400], [0.14, 900], [0.3, 360]]) this.#click(to, pitch, at, 0.34); },
      locked: () => { for (const at of [0, 0.11]) this.#click(to, 420, at, 0.3); },
      heal: () => { this.#hiss(to, 0.4, { cutoff: 1200, slide: 3400, gain: 0.14, type: 'bandpass' }); this.#hiss(to, 0.3, { cutoff: 2600, slide: 1300, gain: 0.12, type: 'bandpass', delay: 0.6 }); },
      search: () => { for (const at of [0, 0.24, 0.5]) this.#hiss(to, 0.2, { cutoff: 600 + Math.random() * 900, slide: 1500, gain: 0.13, type: 'bandpass', delay: at }); },
      opened: () => { this.#click(to, 340, 0, 0.26); this.#hiss(to, 0.14, { cutoff: 700, slide: 1600, gain: 0.12, delay: 0.03, type: 'bandpass' }); },
      bag: () => this.#hiss(to, 0.2, { cutoff: 1700, slide: 600, gain: 0.13, type: 'bandpass' }),
      put: () => { this.#hiss(to, 0.07, { cutoff: 1100, slide: 400, gain: 0.2 }); this.#click(to, 480, 0.02, 0.08); },
      throw: () => { this.#click(to, 1700, 0, 0.24); this.#hiss(to, 0.2, { cutoff: 700, slide: 1900, gain: 0.14, type: 'bandpass', delay: 0.06 }); },
      boom: () => {
        this.#hiss(to, 0.9, { cutoff: 2200, slide: 50, gain: 1.5 });
        this.#tone(to, 85, 0.6, { slide: 24, gain: 1, type: 'sine' });
        this.#hiss(to, 1.8, { cutoff: 500, slide: 80, gain: 0.3, delay: 0.1 });
      },
      place: () => notes([196, 247], 0.14, { gain: 0.06, type: 'triangle' }),
      spotted: () => { this.#tone(to, 62, 1.2, { slide: 55, gain: 0.35, type: 'sawtooth' }); this.#tone(to, 93, 1.2, { slide: 88, gain: 0.12, type: 'triangle' }); },
      extracting: () => { for (const at of [0, 0.18]) this.#hiss(to, 0.09, { cutoff: 1900, gain: 0.14, type: 'bandpass', q: 4, delay: at }); },
      legendary: () => { notes([196, 247, 294, 392, 494], 0.13, { gain: 0.14, type: 'triangle' }); notes([98, 123, 147, 196, 247], 0.13, { gain: 0.16, type: 'sine' }); },
      extracted: () => notes([196, 247, 294, 392], 0.15, { gain: 0.16, type: 'triangle' }),
      died: () => { notes([165, 131, 98, 65], 0.28, { gain: 0.24, type: 'triangle' }); this.#hiss(to, 1.4, { cutoff: 600, slide: 60, gain: 0.3 }); },
      click: () => this.#hiss(to, 0.025, { cutoff: 2600, gain: 0.14 }),
      money: () => notes([740, 988], 0.06, { gain: 0.06, type: 'triangle' }),
    };
    sounds[name]?.();
  }

  /** Wind and rain, which run the whole raid, and a heartbeat when things look bad. Null turns them off. */
  ambience(scene, now = 0) {
    if (!this.#ctx) return;
    if (!this.#beds) {
      // Brown noise: all low rumble, with none of the hiss that sounds like static.
      const rate = this.#ctx.sampleRate;
      const soft = this.#ctx.createBuffer(1, rate * 6, rate);
      const data = soft.getChannelData(0);
      const fade = rate / 2;
      const raw = new Float32Array(data.length + fade);
      for (let i = 1; i < raw.length; i++) raw[i] = (raw[i - 1] + 0.02 * (Math.random() * 2 - 1)) / 1.004;
      // The end melts into the start, so the loop can't be heard.
      for (let i = 0; i < data.length; i++) data[i] = 4 * (i < fade ? raw[i] * Math.sqrt(i / fade) + raw[data.length + i] * Math.sqrt(1 - i / fade) : raw[i]);
      const bed = (low, high) => {
        const src = this.#ctx.createBufferSource();
        const top = this.#ctx.createBiquadFilter();
        const bottom = this.#ctx.createBiquadFilter();
        const gain = this.#ctx.createGain();
        src.buffer = soft;
        src.loop = true;
        top.type = 'lowpass';
        top.frequency.value = high;
        bottom.type = 'highpass';
        bottom.frequency.value = low;
        gain.gain.value = 0;
        src.connect(top).connect(bottom).connect(gain).connect(this.#out);
        src.start(0, Math.random() * 5);
        return { top, gain };
      };
      this.#beds = { wind: bed(70, 320), rain: bed(500, 2200), roof: bed(120, 700) };
    }
    const { wind, rain, roof } = this.#beds;
    const ease = (param, value) => param.setTargetAtTime(value, this.#ctx.currentTime, 0.8);
    const wet = (scene?.rain ?? 0) * this.weather;
    // Slow gusts with near silence between them.
    const gust = Math.max(0, Math.sin(now * 0.19) * 0.6 + Math.sin(now * 0.47 + 1) * 0.4);
    ease(wind.gain.gain, scene ? (0.003 + 0.01 * gust) * this.weather * (scene.inside ? 0.3 : 1) : 0);
    ease(wind.top.frequency, 260 + 160 * gust);
    ease(rain.gain.gain, wet * (scene?.inside ? 0.006 : 0.028));
    ease(roof.gain.gain, wet * (scene?.inside ? 0.014 : 0.002));
    if (!scene || scene.health > 0.35 || now < this.#beat || !this.on) return;
    this.#beat = now + 0.65 + scene.health;
    const to = this.#place({});
    this.#tone(to, 62, 0.13, { slide: 38, gain: 0.55, type: 'sine' });
    this.#tone(to, 55, 0.13, { slide: 34, gain: 0.4, type: 'sine', delay: 0.18 });
  }
}
