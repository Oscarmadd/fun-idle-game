/** Small synthesised sounds. Silent until `enable()` is called from a click. */
export class Sound {
  #ctx = null;
  #out = null;
  #noise = null;
  on = false;

  enable(on) {
    this.on = on;
    if (!on || this.#ctx) return;
    try {
      const ctx = new AudioContext();
      this.#ctx = ctx;
      this.#out = ctx.createGain();
      this.#out.gain.value = 0.35;
      this.#out.connect(ctx.destination);
      this.#noise = ctx.createBuffer(1, ctx.sampleRate / 2, ctx.sampleRate);
      const data = this.#noise.getChannelData(0);
      for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
    } catch {
      this.on = false;
    }
  }

  #tone(freq, length, { type = 'square', gain = 0.2, to = freq, delay = 0 } = {}) {
    const t = this.#ctx.currentTime + delay;
    const osc = this.#ctx.createOscillator();
    const amp = this.#ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, t);
    osc.frequency.exponentialRampToValueAtTime(Math.max(20, to), t + length);
    amp.gain.setValueAtTime(gain, t);
    amp.gain.exponentialRampToValueAtTime(0.001, t + length);
    osc.connect(amp).connect(this.#out);
    osc.start(t);
    osc.stop(t + length);
  }

  #hiss(length, { cutoff = 2000, gain = 0.3, to = cutoff } = {}) {
    const t = this.#ctx.currentTime;
    const src = this.#ctx.createBufferSource();
    const filter = this.#ctx.createBiquadFilter();
    const amp = this.#ctx.createGain();
    src.buffer = this.#noise;
    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(cutoff, t);
    filter.frequency.exponentialRampToValueAtTime(Math.max(40, to), t + length);
    amp.gain.setValueAtTime(gain, t);
    amp.gain.exponentialRampToValueAtTime(0.001, t + length);
    src.connect(filter).connect(amp).connect(this.#out);
    src.start(t, Math.random() * 0.2, length);
  }

  play(name, data = {}) {
    if (!this.on || !this.#ctx) return;
    const near = data.volume ?? 1;
    const notes = (list, step, opts) => list.forEach((f, i) => this.#tone(f, 0.16, { ...opts, delay: i * step }));
    const sounds = {
      shot: () => {
        const [cutoff, body, length] = { pm9: [4200, 210, 0.13], breaker: [2300, 110, 0.32], kestrel: [4800, 230, 0.1], kr5: [5200, 160, 0.17], vk308: [3900, 120, 0.26], longbow: [3000, 85, 0.5], harrow: [3300, 105, 0.36], mauler: [4000, 125, 0.2], wisp: [2200, 180, 0.09] }[data.gun];
        if (data.quiet) return this.#hiss(0.06, { cutoff: 1500, to: 500, gain: 0.18 * near });
        this.#hiss(length, { cutoff, to: 220, gain: 0.34 * near });
        return this.#tone(body, length * 0.5, { to: 45, gain: 0.2 * near, type: 'sawtooth' });
      },
      hit: () => this.#tone(180, 0.06, { to: 70, gain: 0.08, type: 'triangle' }),
      hurt: () => this.#tone(150, 0.14, { to: 60, gain: 0.2, type: 'sawtooth' }),
      kill: () => this.#tone(130, 0.25, { to: 40, gain: 0.16, type: 'triangle' }),
      reload: () => {
        this.#hiss(0.04, { cutoff: 3500, gain: 0.12 });
        notes([210, 160], 0.16, { gain: 0.05, type: 'triangle' });
      },
      unlock: () => {
        this.#hiss(0.05, { cutoff: 3000, gain: 0.16 });
        notes([240, 180, 320], 0.13, { gain: 0.07, type: 'triangle' });
      },
      heal: () => this.#hiss(0.3, { cutoff: 900, to: 2400, gain: 0.07 }),
      search: () => this.#hiss(0.22, { cutoff: 700, to: 1500, gain: 0.07 }),
      boom: () => {
        this.#hiss(0.5, { cutoff: 1400, to: 60, gain: 0.8 });
        this.#tone(90, 0.45, { to: 28, gain: 0.5, type: 'sine' });
      },
      loot: () => notes([392, 523], 0.07, { gain: 0.04, type: 'triangle' }),
      rare: () => notes([523, 659, 784, 1046], 0.08, { gain: 0.1, type: 'triangle' }),
      legendary: () => {
        notes([392, 523, 659, 784, 1046, 1318, 1568], 0.12, { gain: 0.16 });
        notes([196, 262, 330, 392, 523, 659, 784], 0.12, { gain: 0.12, type: 'triangle' });
        this.#hiss(0.5, { cutoff: 300, to: 7000, gain: 0.12 });
      },
      extracted: () => notes([392, 494, 587, 784], 0.13, { gain: 0.12, type: 'triangle' }),
      died: () => notes([330, 262, 196, 131], 0.2, { gain: 0.14, type: 'sawtooth' }),
      alert: () => this.#tone(98, 0.4, { gain: 0.09, type: 'triangle' }),
      click: () => this.#hiss(0.025, { cutoff: 2600, gain: 0.08 }),
      money: () => notes([740, 988], 0.06, { gain: 0.04, type: 'triangle' }),
    };
    sounds[name]?.();
  }
}
