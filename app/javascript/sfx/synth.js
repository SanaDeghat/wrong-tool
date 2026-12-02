// A tiny Web Audio synth for interface sounds: every sound is made here, so there are no files to load.
// The context starts on the first press (browsers won't play sound before one).

let context, master, noiseBuffer

export function audio() {
  if (!context) {
    context = new AudioContext()
    master = context.createGain()
    master.gain.value = 0.6
    master.connect(context.destination)
  }
  if (context.state === "suspended") context.resume()
  return { context, master }
}

export function setVolume(volume) {
  audio().master.gain.value = volume
}

// Small random pitch drift, so the same click twice doesn't sound like a machine.
export const drift = (amount = 0.03) => 1 + (Math.random() * 2 - 1) * amount

// One oscillator note. `to` glides the pitch there over the note.
export function tone({ freq, to, dur = 0.08, type = "sine", gain = 0.3, at = 0, attack = 0.003 }) {
  const { context, master } = audio()
  const start = context.currentTime + at
  const oscillator = context.createOscillator()
  const envelope = context.createGain()
  oscillator.type = type
  oscillator.frequency.setValueAtTime(freq, start)
  if (to) oscillator.frequency.exponentialRampToValueAtTime(to, start + dur)
  envelope.gain.setValueAtTime(0, start)
  envelope.gain.linearRampToValueAtTime(gain, start + attack)
  envelope.gain.exponentialRampToValueAtTime(0.0001, start + dur)
  oscillator.connect(envelope).connect(master)
  oscillator.start(start)
  oscillator.stop(start + dur + 0.05)
}

// A burst of filtered noise: clicks, clacks, swishes.
export function noise({ dur = 0.03, gain = 0.2, at = 0, freq = 2000, to, q = 1, filter = "bandpass" }) {
  const { context, master } = audio()
  if (!noiseBuffer) {
    noiseBuffer = context.createBuffer(1, context.sampleRate, context.sampleRate)
    const data = noiseBuffer.getChannelData(0)
    for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1
  }
  const start = context.currentTime + at
  const source = context.createBufferSource()
  source.buffer = noiseBuffer
  const shape = context.createBiquadFilter()
  shape.type = filter
  shape.frequency.setValueAtTime(freq, start)
  if (to) shape.frequency.exponentialRampToValueAtTime(to, start + dur)
  shape.Q.value = q
  const envelope = context.createGain()
  envelope.gain.setValueAtTime(gain, start)
  envelope.gain.exponentialRampToValueAtTime(0.0001, start + dur)
  source.connect(shape).connect(envelope).connect(master)
  source.start(start, Math.random() * 0.5)
  source.stop(start + dur + 0.05)
}

// A struck bell: a few inharmonic partials that ring out.
export function bell({ freq, dur = 1.2, gain = 0.2, at = 0 }) {
  [ [ 1, 1 ], [ 2.76, 0.4 ], [ 5.4, 0.15 ] ].forEach(([ ratio, level ]) =>
    tone({ freq: freq * ratio, dur: dur / ratio ** 0.5, gain: gain * level, at, attack: 0.002 }))
}
