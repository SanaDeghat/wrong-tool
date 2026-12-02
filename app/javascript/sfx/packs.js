import { tone, noise, bell, drift } from "sfx/synth"

// The moments that get a sound, and how each pack plays them.
export const MOMENTS = {
  press: "Button",
  primary: "Main button",
  tab: "Tab",
  open: "Menu opens",
  close: "Menu closes",
  select: "Cell",
  type: "Typing",
  toggle: "Toggle / chip",
  deny: "Can't press that",
  ship: "Shipped",
  coin: "Bought / unlocked",
  error: "Something failed"
}

const NOTES = { C5: 523.25, E5: 659.25, G5: 783.99, C6: 1046.5, E6: 1318.5, G6: 1568, C7: 2093 }

export const PACKS = {
  // Soft, round pops: the quietest of the three, like a modern phone.
  bubble: {
    label: "Bubble",
    blurb: "soft round pops",
    press: () => tone({ freq: 520 * drift(), to: 360, dur: 0.07, gain: 0.16 }),
    primary: () => { tone({ freq: 660 * drift(), to: 430, dur: 0.09, gain: 0.2 }); tone({ freq: 1320, to: 900, dur: 0.05, gain: 0.05 }) },
    tab: () => tone({ freq: 760 * drift(), to: 620, dur: 0.05, gain: 0.12 }),
    open: () => tone({ freq: 420, to: 760, dur: 0.09, gain: 0.12 }),
    close: () => tone({ freq: 700, to: 400, dur: 0.08, gain: 0.1 }),
    select: () => tone({ freq: 1250 * drift(0.05), dur: 0.025, gain: 0.04 }),
    type: () => noise({ freq: 3200 * drift(0.2), dur: 0.015, gain: 0.05, q: 2 }),
    toggle: () => { tone({ freq: 600, to: 560, dur: 0.05, gain: 0.12 }); tone({ freq: 900, to: 860, dur: 0.07, gain: 0.12, at: 0.05 }) },
    deny: () => tone({ freq: 240, to: 180, dur: 0.14, type: "triangle", gain: 0.16 }),
    ship: () => [ NOTES.C5, NOTES.E5, NOTES.G5, NOTES.C6 ].forEach((freq, i) =>
      tone({ freq, dur: i === 3 ? 0.6 : 0.18, gain: 0.16, at: i * 0.075 })),
    coin: () => { tone({ freq: NOTES.C6, dur: 0.12, gain: 0.14 }); tone({ freq: NOTES.G6, dur: 0.5, gain: 0.14, at: 0.08 }) },
    error: () => { tone({ freq: 330, to: 300, dur: 0.12, type: "triangle", gain: 0.16 }); tone({ freq: 250, to: 220, dur: 0.2, type: "triangle", gain: 0.16, at: 0.12 }) }
  },

  // Square-wave blips, like a handheld: matches the prizes.
  pocket: {
    label: "Pocket",
    blurb: "8-bit handheld blips",
    press: () => tone({ freq: 880 * drift(0.02), dur: 0.035, type: "square", gain: 0.05 }),
    primary: () => tone({ freq: 660, to: 1320, dur: 0.08, type: "square", gain: 0.06 }),
    tab: () => tone({ freq: 1046 * drift(0.02), dur: 0.03, type: "square", gain: 0.045 }),
    open: () => tone({ freq: 440, to: 880, dur: 0.07, type: "square", gain: 0.05 }),
    close: () => tone({ freq: 880, to: 440, dur: 0.07, type: "square", gain: 0.05 }),
    select: () => tone({ freq: 1760, dur: 0.014, type: "square", gain: 0.025 }),
    type: () => tone({ freq: 1800 + Math.random() * 600, dur: 0.01, type: "square", gain: 0.02 }),
    toggle: () => { tone({ freq: 880, dur: 0.04, type: "square", gain: 0.05 }); tone({ freq: 1320, dur: 0.05, type: "square", gain: 0.05, at: 0.045 }) },
    deny: () => tone({ freq: 140, dur: 0.12, type: "square", gain: 0.06 }),
    ship: () => {
      [ NOTES.C5, NOTES.E5, NOTES.G5, NOTES.C6, NOTES.E6, NOTES.G6, NOTES.C7 ].forEach((freq, i) =>
        tone({ freq, dur: i === 6 ? 0.4 : 0.07, type: "square", gain: 0.05, at: i * 0.055 }))
      tone({ freq: 130.8, dur: 0.6, type: "triangle", gain: 0.12, at: 0.33 })
    },
    coin: () => { tone({ freq: NOTES.C6, dur: 0.06, type: "square", gain: 0.05 }); tone({ freq: NOTES.G6, dur: 0.35, type: "square", gain: 0.05, at: 0.06 }) },
    error: () => tone({ freq: 220, to: 90, dur: 0.3, type: "square", gain: 0.06 })
  },

  // Clicky and mechanical, with a desk bell: the office Clippy came from.
  desk: {
    label: "Desk",
    blurb: "keyboard clicks + a bell",
    press: () => { noise({ freq: 4200 * drift(0.1), dur: 0.012, gain: 0.22, q: 3 }); tone({ freq: 150, dur: 0.03, gain: 0.1 }) },
    primary: () => { noise({ freq: 3400, dur: 0.015, gain: 0.25, q: 3 }); noise({ freq: 2600, dur: 0.02, gain: 0.2, q: 3, at: 0.05 }); tone({ freq: 120, dur: 0.05, gain: 0.12 }) },
    tab: () => noise({ freq: 1800, to: 3600, dur: 0.06, gain: 0.08, q: 0.7 }),
    open: () => noise({ freq: 900, to: 3000, dur: 0.1, gain: 0.07, q: 0.7 }),
    close: () => noise({ freq: 3000, to: 900, dur: 0.09, gain: 0.06, q: 0.7 }),
    select: () => noise({ freq: 6000, dur: 0.006, gain: 0.08, q: 4 }),
    type: () => { noise({ freq: 2500 * drift(0.25), dur: 0.02, gain: 0.12, q: 2 }); noise({ freq: 5000, dur: 0.008, gain: 0.06, q: 4, at: 0.004 }) },
    toggle: () => { noise({ freq: 4200, dur: 0.01, gain: 0.2, q: 3 }); noise({ freq: 3000, dur: 0.012, gain: 0.18, q: 3, at: 0.07 }) },
    deny: () => tone({ freq: 95, dur: 0.12, gain: 0.25 }),
    ship: () => { bell({ freq: NOTES.G5, gain: 0.18 }); bell({ freq: NOTES.C6, gain: 0.16, at: 0.18, dur: 1.6 }) },
    coin: () => { noise({ freq: 3000, dur: 0.04, gain: 0.15, q: 1 }); bell({ freq: NOTES.E6, gain: 0.15, at: 0.05, dur: 0.9 }) },
    error: () => { tone({ freq: 100, dur: 0.1, gain: 0.25 }); tone({ freq: 90, dur: 0.14, gain: 0.25, at: 0.13 }) }
  }
}
