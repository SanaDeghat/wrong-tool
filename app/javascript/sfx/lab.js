import { PACKS, MOMENTS } from "sfx/packs"
import { setVolume } from "sfx/synth"

// The sounds & feel lab: an exploration layer over the real app, off for everyone until it's opened with ?sfx=lab
// (and closed with ?sfx=off). A panel in the corner switches between sound packs and how much buttons move, and
// it remembers the choice in this browser. Nothing here changes the app's markup.

const KEY = "sfx-lab"
const params = new URLSearchParams(location.search)
if (params.get("sfx") === "lab") localStorage.setItem(KEY, JSON.stringify({ pack: "bubble", feel: "bouncy", volume: 0.6, open: true, ...read() }))
if (params.get("sfx") === "off") localStorage.removeItem(KEY)

function read() {
  try { return JSON.parse(localStorage.getItem(KEY)) || {} } catch { return {} }
}

const settings = read()
if (settings.pack) start()

function save() {
  localStorage.setItem(KEY, JSON.stringify(settings))
}

function play(moment) {
  const pack = PACKS[settings.pack]
  if (pack?.[moment]) pack[moment]()
}

// Which moment a press on this element is, or nothing.
function momentFor(target) {
  if (target.closest("[disabled], [aria-disabled='true']")) return target.closest("button, input, [role=button]") ? "deny" : null
  if (target.closest(".sheet-tab, [role=tab]")) return "tab"
  const expander = target.closest("[aria-expanded]")
  if (expander) return expander.getAttribute("aria-expanded") === "true" ? "close" : "open"
  if (target.closest(".menu-bar__item, summary")) return "open"
  if (target.closest("input[type=checkbox], input[type=radio], [role=switch], [aria-pressed], .onboarding-chip")) return "toggle"
  if (target.closest(".onboarding-button--primary, [type=submit], .shop__tile-button")) return "primary"
  if (target.closest("button, [role=button], [role=menuitem], a[class*='button'], .menu-bar__menu a")) return "press"
  return null
}

let lastSelect = 0
let lastPoint = { x: innerWidth / 2, y: innerHeight / 2 }

function start() {
  setVolume(settings.volume ?? 0.6)
  document.documentElement.dataset.feel = settings.feel

  document.addEventListener("pointerdown", (event) => {
    lastPoint = { x: event.clientX, y: event.clientY }
    if (event.target.closest("[data-sfx-ignore]")) return
    const moment = momentFor(event.target)
    if (moment) play(moment)
  }, true)

  // Cells: a quiet tick, and a ratchet while you drag a range.
  document.addEventListener("cell-selection:select", () => {
    const now = performance.now()
    if (now - lastSelect < 45) return
    lastSelect = now
    play("select")
    if (settings.feel === "bouncy") pop(document.querySelector(".sheet__selection"))
  })

  document.addEventListener("keydown", (event) => {
    if (event.metaKey || event.ctrlKey || event.altKey || event.target.closest?.("[data-sfx-ignore]")) return
    const typing = event.target.matches?.("input, textarea, [contenteditable]") || event.target.closest?.("[data-controller~='sheet-editor']")
    if (!typing) return
    if (event.key === "Enter") play("press")
    else if (event.key.length === 1 || event.key === "Backspace") play("type")
  }, true)

  // The big moments, once the server says they worked.
  document.addEventListener("turbo:submit-end", ({ target, detail }) => {
    if (!detail.success) return play("error")
    if (target.matches(".ship__form")) { play("ship"); confetti(48) }
    else if (target.matches(".shop__tile")) { play("coin"); confetti(24) }
  })

  panel()
}

// The selection box gives a little bounce when it lands.
function pop(element) {
  if (!element) return
  element.classList.remove("sfx-pop")
  void element.offsetWidth
  element.classList.add("sfx-pop")
}

function confetti(count) {
  if (settings.feel === "off" || matchMedia("(prefers-reduced-motion: reduce)").matches) return
  const colors = [ "#ec3750", "#1e7b45", "#1a73e8", "#f9c513", "#ff8c37" ]
  for (let i = 0; i < count; i++) {
    const bit = document.createElement("i")
    bit.className = "sfx-confetti"
    bit.style.cssText = `left:${lastPoint.x}px;top:${lastPoint.y}px;background:${colors[i % colors.length]}`
    document.documentElement.append(bit)
    const angle = Math.random() * Math.PI * 2
    const speed = 80 + Math.random() * 160
    const dx = Math.cos(angle) * speed
    const dy = Math.sin(angle) * speed - 120
    bit.animate([
      { transform: "translate(-50%, -50%) rotate(0deg)", opacity: 1 },
      { transform: `translate(calc(-50% + ${dx}px), calc(-50% + ${dy + 260}px)) rotate(${Math.random() * 720 - 360}deg)`, opacity: 0 }
    ], { duration: 900 + Math.random() * 500, easing: "cubic-bezier(.2,.7,.4,1)" }).onfinish = () => bit.remove()
  }
}

// The lab's own panel. It hangs off <html>, so Turbo's page swaps leave it alone.
function panel() {
  const box = document.createElement("aside")
  box.className = "sfx-lab"
  box.dataset.sfxIgnore = ""
  box.dataset.open = settings.open !== false
  const choice = (name, options) => `<div class="sfx-lab__row" role="radiogroup">${options.map(([ value, label, title = "" ]) =>
    `<button type="button" data-${name}="${value}" title="${title}" aria-pressed="${settings[name] === value}">${label}</button>`).join("")}</div>`
  box.innerHTML = `
    <button type="button" class="sfx-lab__head" data-toggle>🔊 Sounds &amp; feel <small>lab</small></button>
    <div class="sfx-lab__body">
      <p class="sfx-lab__label">Sound</p>
      ${choice("pack", [ [ "off", "Off" ], ...Object.entries(PACKS).map(([ key, pack ]) => [ key, pack.label, pack.blurb ]) ])}
      <p class="sfx-lab__label">Feel</p>
      ${choice("feel", [ [ "off", "Still" ], [ "subtle", "Subtle" ], [ "bouncy", "Bouncy" ] ])}
      <p class="sfx-lab__label">Volume</p>
      <input type="range" min="0" max="1" step="0.05" value="${settings.volume ?? 0.6}" data-volume>
      <p class="sfx-lab__label">Try each one</p>
      <div class="sfx-lab__board">${Object.entries(MOMENTS).map(([ key, label ]) => `<button type="button" data-moment="${key}">${label}</button>`).join("")}</div>
      <p class="sfx-lab__hint">Then click around the real app. <a href="?sfx=off">Close the lab</a></p>
    </div>`
  document.documentElement.append(box)

  box.addEventListener("click", (event) => {
    const button = event.target.closest("button")
    if (!button) return
    if (button.dataset.toggle !== undefined) {
      settings.open = box.dataset.open !== "true"
      box.dataset.open = settings.open
    } else if (button.dataset.pack) {
      settings.pack = button.dataset.pack
      play("primary")
    } else if (button.dataset.feel) {
      settings.feel = document.documentElement.dataset.feel = button.dataset.feel
      play("toggle")
    } else if (button.dataset.moment) {
      const moment = button.dataset.moment
      play(moment)
      if (moment === "ship") confetti(48)
      if (moment === "coin") confetti(24)
    }
    box.querySelectorAll("[data-pack]").forEach((b) => b.setAttribute("aria-pressed", b.dataset.pack === settings.pack))
    box.querySelectorAll("[data-feel]").forEach((b) => b.setAttribute("aria-pressed", b.dataset.feel === settings.feel))
    save()
  })
  box.addEventListener("pointerdown", (event) => { lastPoint = { x: event.clientX, y: event.clientY } })
  box.querySelector("[data-volume]").addEventListener("input", (event) => {
    settings.volume = Number(event.target.value)
    setVolume(settings.volume)
    save()
  })
  box.querySelector("[data-volume]").addEventListener("change", () => play("press"))
}
