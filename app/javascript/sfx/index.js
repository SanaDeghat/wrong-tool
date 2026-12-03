import { POCKET } from "sfx/packs"

// Interface sounds, on every page: a blip when you press a button, switch a tab, open a menu, pick a cell or type,
// and a jingle (with confetti) when a ship or a purchase goes through. Nothing plays until you've pressed something.
// View > Sounds mutes them in this browser.

const MUTED = "sfx-muted"
let muted = localStorage.getItem(MUTED) === "1"

export function setMuted(value) {
  muted = value
  if (value) localStorage.setItem(MUTED, "1")
  else localStorage.removeItem(MUTED)
  syncMenu()
}

export function play(moment, ...args) {
  if (!muted) POCKET[moment]?.(...args)
}

// The View menu's tick follows this browser's choice.
function syncMenu() {
  document.querySelectorAll("[data-menu-action='sounds']").forEach((entry) => entry.setAttribute("aria-checked", !muted))
}

// Which moment a press on this element is, or nothing.
function momentFor(target) {
  if (target.closest("[disabled], [aria-disabled='true']")) return target.closest("button, input, [role=button]") ? "deny" : null
  if (target.closest(".sheet-tab, [role=tab]")) return "tab"
  const expander = target.closest("[aria-expanded]")
  if (expander) return expander.getAttribute("aria-expanded") === "true" ? "close" : "open"
  if (target.closest(".menu-bar__item, summary")) return "open"
  if (target.closest("input[type=checkbox], input[type=radio], [role=switch], [aria-pressed], [role=menuitemcheckbox], .onboarding-chip")) return "toggle"
  if (target.closest(".onboarding-button--primary, [type=submit], .shop__tile-button")) return "primary"
  if (target.closest("button, [role=button], [role=menuitem], a[class*='button']")) return "press"
  return null
}

let lastSelect = 0
let lastPoint = { x: innerWidth / 2, y: innerHeight / 2 }

document.addEventListener("pointerdown", (event) => {
  lastPoint = { x: event.clientX, y: event.clientY }
  const moment = momentFor(event.target)
  if (moment) play(moment)
}, true)

// Cells: a quiet tick, and a ratchet while you drag a range.
document.addEventListener("cell-selection:select", () => {
  const now = performance.now()
  if (now - lastSelect < 45) return
  lastSelect = now
  play("select")
})

document.addEventListener("keydown", (event) => {
  if (event.metaKey || event.ctrlKey || event.altKey) return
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

document.addEventListener("turbo:load", syncMenu)

// Bits of paper from where you pressed. They hang off <html>, so the next page's swap leaves them falling.
function confetti(count) {
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) return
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
