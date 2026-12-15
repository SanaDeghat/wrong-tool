// A tiny Web Audio synth for interface sounds: every sound is made here, so there are no files to load.
// The context starts on the first press (browsers won't play sound before one).

let context, master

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
