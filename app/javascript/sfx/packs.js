import { tone, drift } from "sfx/synth"

// Pocket: square-wave blips, like the handhelds in the shop. One sound per moment.

const NOTES = { C5: 523.25, E5: 659.25, G5: 783.99, C6: 1046.5, E6: 1318.5, G6: 1568, C7: 2093 }

export const POCKET = {
  press: () => tone({ freq: 880 * drift(0.02), dur: 0.035, type: "square", gain: 0.05 }),
  primary: () => tone({ freq: 660, to: 1320, dur: 0.08, type: "square", gain: 0.06 }),
  tab: () => tone({ freq: 1046 * drift(0.02), dur: 0.03, type: "square", gain: 0.045 }),
  open: () => tone({ freq: 440, to: 880, dur: 0.07, type: "square", gain: 0.05 }),
  close: () => tone({ freq: 880, to: 440, dur: 0.07, type: "square", gain: 0.05 }),
  select: () => tone({ freq: 1760, dur: 0.014, type: "square", gain: 0.025 }),
  type: () => tone({ freq: 1800 + Math.random() * 600, dur: 0.01, type: "square", gain: 0.02 }),
  toggle: () => { tone({ freq: 880, dur: 0.04, type: "square", gain: 0.05 }); tone({ freq: 1320, dur: 0.05, type: "square", gain: 0.05, at: 0.045 }) },
  deny: () => tone({ freq: 140, dur: 0.12, type: "square", gain: 0.06 }),
  // Holding to sign: a crackle that climbs as the button fills (`p` is 0 to 1).
  crackle: (p = 0) => tone({ freq: (300 + p * 900) * drift(0.08), dur: 0.02, type: "square", gain: 0.025 + p * 0.02 }),
  // The sheet breaking apart: a burst of falling blips.
  shatter: () => {
    for (let i = 0; i < 9; i++) tone({ freq: (2400 - i * 220) * drift(0.1), to: 200, dur: 0.12, type: "square", gain: 0.035, at: i * 0.025 })
    tone({ freq: 160, to: 60, dur: 0.35, type: "triangle", gain: 0.14 })
  },
  // Clippy talking: a soft blip every other letter, higher when he's excited.
  blip: () => tone({ freq: 520 * drift(0.06), dur: 0.028, type: "square", gain: 0.022 }),
  blipHigh: () => tone({ freq: 760 * drift(0.06), dur: 0.026, type: "square", gain: 0.022 }),
  // Shipped: a run up two octaves over a low note.
  ship: () => {
    [ NOTES.C5, NOTES.E5, NOTES.G5, NOTES.C6, NOTES.E6, NOTES.G6, NOTES.C7 ].forEach((freq, i) =>
      tone({ freq, dur: i === 6 ? 0.4 : 0.07, type: "square", gain: 0.05, at: i * 0.055 }))
    tone({ freq: 130.8, dur: 0.6, type: "triangle", gain: 0.12, at: 0.33 })
  },
  // Bought: two notes up a fifth.
  coin: () => { tone({ freq: NOTES.C6, dur: 0.06, type: "square", gain: 0.05 }); tone({ freq: NOTES.G6, dur: 0.35, type: "square", gain: 0.05, at: 0.06 }) },
  error: () => tone({ freq: 220, to: 90, dur: 0.3, type: "square", gain: 0.06 })
}
