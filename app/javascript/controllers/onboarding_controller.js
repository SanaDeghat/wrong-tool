import { Controller } from "@hotwired/stimulus"
import { Clippy } from "mascot/clippy"
import { Story } from "mascot/story"
import { capture, previewing } from "analytics"
import { play } from "sfx"

// The onboarding sheet: pick a wrong tool (A1), roll or write an idea (A2), pick a handheld (A3), then commit to a
// pace and sign the pledge it adds up to (A4). Clippy narrates in his box. Not signed in, signing goes through his
// portal first (who Hack Club is, the prizes, then your email and the hold), and holding inks the pledge and hands
// you over to Hack Club Auth (the handoff). Rows go by name (data-step-name). Tapping an answer moves on after a
// short flash; answered rows fold into cells that reopen them. Answers live in this tab (sessionStorage keeps them
// across the trip to Hack Club Auth), and the pledge signs itself once you're back.
const PICK_DELAY = 360
// The pace that's picked until you pick another: most people start at 45 minutes a day.
const DEFAULT_PACE = 45
const ANSWERS_KEY = "wrong-tool:onboarding"
// How long "This is Hack Club." takes to zoom out from your game, before Clippy speaks.
const PORTAL_ZOOM = 1900

// A pace as its chip says it: "45 min", "1 hr", "2 hrs".
const paceLabel = (minutes) => minutes < 60 ? `${minutes} min` : `${minutes / 60} hr${minutes > 60 ? "s" : ""}`

const ANSWERS = [ "step", "tool", "custom", "genre", "phrase", "twist", "idea", "ideaTool", "ideaOwn", "ideaSkipped", "prize",
                  "pace", "buildTime", "pledged", "signedOn", "held", "email", "emailDone" ]
// Set while the pledge is out being signed at Hack Club Auth, so coming back plays the ceremony.
const SIGNING_KEY = "wrong-tool:signing-pledge"
// The handoff to Hack Club Auth stays up long enough to read (its three steps light up and it counts down), then
// the browser goes. The sheet breaks first, for `breaking` ms.
const HANDOFF = { email: 3000, known: 2000, reduced: 1500, breaking: 450 }
// Holding the sign button: it fills over 1.3s (and signs when full); let go early and it runs back in 0.35s.
// A press shorter than `tap` ms shows how far a hold would get (`demo`) and says to hold; tap again and it fills
// by itself (`taps`).
const HOLD = { fill: 1300, rewind: 350, step: 30, tap: 260, demo: 0.25, taps: 2 }
// The signing ceremony, in 70ms ticks: the name finishes going on, Clippy congratulates you (hopping on the
// ticks in `hops`), the pledge counts as signed from the 6th tick and it's over after the 28th.
const CEREMONY = { tick: 70, signed: 6, ticks: 28, hops: [ 2, 5, 8 ] }
// What Clippy says when you pick each tool, before he rolls you an idea.
const TOOL_REACTIONS = {
  spreadsheet: "Spreadsheet? Bold. I respect it.",
  figma: "Figma? A game made of frames. Love it.",
  email: "Email? Every reply is a turn. Iconic.",
  ssh: "SSH? Just you and a terminal. Respect.",
  shaders: "Shaders? Straight on the GPU. Brave."
}

export default class extends Controller {
  static targets = [
    "row", "summary", "value", "number", "cell",
    "tool", "otherName", "otherInput", "otherSubmit", "otherVerdict", "otherMood",
    "idea", "reel", "article", "dice", "rollLabel", "useIdea", "ownInput", "useOwn",
    "prize", "prizeTarget", "mascot", "mascotSprite", "mascotSay",
    "commit", "pace", "finishLine", "buildTime",
    "pledgePace", "pledgeEvery", "pledgeIdea", "pledgePreposition", "pledgeTool", "pledgeDate", "accountable", "pledgeTracker", "ink",
    "signature", "saveError",
    "signIn", "holdFill", "signInLabel", "signHint",
    "signInForm", "email", "emailNote", "emailFix", "nextEmail",
    "portal", "portalYou", "portalHold", "portalHoldFill", "portalHoldLabel",
    "handoff", "handoffLead", "handoffStatus", "handoffFormula", "handoffCell", "shatter",
    "fileName", "progress", "nameBox", "formula", "projectTab",
    "storyBox", "storyLine", "storyChoices", "storySprite"
  ]
  static values = {
    tools: Array, genres: Array, twists: Array, taken: Object, engines: Array, prizes: Array, hours: Number, sounds: Object,
    signedIn: Boolean, name: String, whoamiUrl: String, program: Object, checkIns: Object, codeNames: String,
    projectUrl: String, hasProject: Boolean
  }

  connect() {
    this.state = {
      step: 1, tool: null, custom: "", otherOpen: false,
      genre: "", phrase: "", twist: "", idea: "", ideaTool: null, ideaOwn: false, ideaSkipped: false,
      rolling: false, stop1: true, stop2: true, stop3: true, spin: 0, ownOpen: false, own: "",
      prize: null, pace: DEFAULT_PACE, buildTime: null, pledged: false, signedOn: null, signing: false, signTick: -1,
      held: false, email: "", emailTried: false, emailDone: false, portal: null,
      holdP: 0, holding: false, letGo: false, taps: 0, autofill: false,
      ...this.#restoreAnswers()
    }
    // A pledge is only signed for whoever's signed in, and only once it's saved as your project: without one (the
    // save failed, or the project's gone since), a pledge this tab remembers is there to sign again.
    if (!this.signedInValue || !this.hasProjectValue) this.state.pledged = false
    if (this.state.pledged) this.state.step = this.#at("commit")
    // Signed in, holding signs right away.
    if (this.signedInValue) this.state.held = false
    this.state.step = Math.min(this.state.step, this.rowTargets.length)
    // Ideas rolled this visit (as the pledge would store them), so "Roll again" never shows one twice.
    this.rolled = new Set()
    this.clippy = new Clippy(this.mascotSpriteTarget, this.soundsValue)
    this.story = new Story({ box: this.storyBoxTarget, line: this.storyLineTarget, choices: this.storyChoicesTarget })
    this.storyClippy = new Clippy(this.storySpriteTarget)
    this.element.toggleAttribute("data-story", true)
    const fresh = this.state.step === 1 && !this.state.tool && !this.state.pledged
    this.#render()
    this.#viewed()
    this.onPageHide = () => this.#abandoned()
    addEventListener("pagehide", this.onPageHide)
    this.#askWhoami()
    if (fresh) this.#hello()
    else if (!this.state.pledged) this.#narrate()
    if (this.signedInValue && takeSigningFlag() && this.#commitReady()) {
      this.state.step = this.#at("commit")
      this.#render()
      this.ceremonyTimer = setTimeout(() => this.#signPledge(), 400)
    }
  }

  disconnect() {
    removeEventListener("pagehide", this.onPageHide)
    this.#abandoned()
    clearTimeout(this.pickTimer)
    clearTimeout(this.rollTimer)
    clearTimeout(this.mascotTimer)
    this.clippy.stop()
    this.story.disconnect()
    this.storyClippy.stop()
    clearTimeout(this.ceremonyTimer)
    clearInterval(this.ceremonyTicker)
    clearInterval(this.holdTicker)
    clearTimeout(this.hopTimer)
    clearTimeout(this.handoffTimer)
    clearInterval(this.countdown)
  }

  // An answered row, reopened.
  open({ params: { step } }) {
    this.#goTo(step)
  }

  // A1

  pickTool({ params: { tool } }) {
    const s = this.state
    if (tool === "other") {
      if (!s.otherOpen) {
        this.#did("other_opened")
        this.#set({ otherOpen: true })
      }
      this.otherInputTarget.focus()
      return
    }
    this.#endIntro()
    this.#set({ tool, otherOpen: false, ideaSkipped: s.tool === tool && s.ideaSkipped })
    this.#completed(this.#at("tool"), { tool })
    this.#after(PICK_DELAY, () => this.#goTo(this.#at("idea")))
  }

  typeOther({ target }) {
    this.#set({ custom: target.value })
  }

  otherKey(event) {
    if (event.key === "Escape") this.#set({ otherOpen: false })
  }

  confirmOther(event) {
    event?.preventDefault()
    const custom = this.state.custom.trim()
    if (!custom) return
    if (this.#verdict().kind === "engine") return this.#did("other_engine_blocked", { custom_tool: custom })
    this.#endIntro()
    this.#set({ tool: "other", otherOpen: false, ideaSkipped: false, ideaTool: null })
    this.#completed(this.#at("tool"), { tool: "other", custom_tool: custom })
    this.#after(PICK_DELAY - 60, () => this.#goTo(this.#at("idea")))
  }

  // A quick answer under Other: it's your tool.
  pickChip({ params: { name } }) {
    this.#did("other_chip_picked", { custom_tool: name })
    this.#set({ custom: name })
    this.confirmOther()
  }

  // Does what you typed under Other count? Anything does but a game engine (enginesValue). Says how its hours
  // would be tracked too. Clippy's feeling about it goes on its own line.
  #verdict() {
    const name = this.state.custom.trim()
    if (!name) return { kind: "none", text: "", mood: "" }
    const engines = new RegExp(`\\b(?:${this.enginesValue.map(escapeRegExp).join("|")})\\b`, "i")
    if (engines.test(name)) {
      return { kind: "engine", text: `${name}? That's a game engine, so it's the right tool. Pick something stranger.`,
               mood: "clippy is unmoved." }
    }
    const hours = this.#tracker() === "hackatime"
      ? "Hours come from the Hackatime plugin in your editor."
      : "Code in an editor counts through the Hackatime plugin. Everything else, record with Lapse."
    return { kind: "yes", text: `${name}? Yes, that counts. ${hours}`, mood: "clippy is intrigued." }
  }

  // A2. Three reels: the genre stops on its 11th tick, the tool's setting on its 16th and the twist on its 21st,
  // slowing down as they go. Where they land is decided up front (#pickIdea).

  roll(event) {
    if (this.state.rolling && !this.state.ownOpen) return
    if (event) this.#did("idea_rerolled")
    clearTimeout(this.rollTimer)
    const phrases = this.#phrases()
    const [ genre, twist ] = this.#pickIdea()
    const phrase = phrases.length > 1 ? pickOther(phrases, this.state.phrase) : phrases[0]
    const settle = () => ({ genre, phrase, twist, idea: ideaText(genre, phrase, twist), stop1: true, stop2: true, stop3: true,
                            rolling: false, ideaTool: this.state.tool, ideaOwn: false })

    this.#set({ rolling: true, stop1: false, stop2: false, stop3: false, ownOpen: false, ideaSkipped: false })
    this.#offerIdea()
    if (reducedMotion()) {
      this.#set(settle())
      return this.#offerIdea()
    }

    let tick = 0
    const spin = () => {
      tick++
      const s = this.state
      const changes = { spin: s.spin + 1 }
      if (!s.stop1) Object.assign(changes, tick >= 11 ? { genre, stop1: true } : { genre: any(this.genresValue) })
      if (!s.stop2) Object.assign(changes, tick >= 16 ? { phrase, stop2: true } : { phrase: any(phrases) })
      if (!s.stop3) Object.assign(changes, tick >= 21 ? settle() : { twist: any(this.twistsValue) })
      this.#set(changes)
      if (tick < 21) this.rollTimer = setTimeout(spin, 38 + tick * tick * 0.36)
      else this.#offerIdea()
    }
    spin()
  }

  // The genre and twist to land on. Both change from what's showing, and it's not one rolled this visit. Of
  // those, an idea nobody's pledged yet (takenValue counts pledges of each), or failing that one pledged just
  // once: at most two people end up building the same thing. Only once every idea's taken twice is any fair game.
  #pickIdea() {
    const s = this.state
    const pairs = this.genresValue.flatMap(genre => this.twistsValue.map(twist => [ genre, twist ]))
    const taken = ([ genre, twist ]) => this.takenValue[pledgeText(genre, twist)] ?? 0
    const untried = pairs.filter(([ genre, twist ]) => genre !== s.genre && twist !== s.twist && !this.rolled.has(pledgeText(genre, twist)))
    const pool = [ untried.filter(pair => taken(pair) === 0), untried.filter(pair => taken(pair) < 2), untried, pairs ].find(list => list.length)
    const pick = any(pool)
    this.rolled.add(pledgeText(...pick))
    return pick
  }

  useIdea() {
    if (this.state.rolling || !this.state.idea) return
    this.#completed(this.#at("idea"), { idea_source: this.state.ideaOwn ? "own" : "rolled" })
    this.#afterIdea()
  }

  openOwn() {
    clearTimeout(this.rollTimer)
    const s = this.state
    this.#did("own_idea_opened")
    this.#set({ ownOpen: true, rolling: false, stop1: true, stop2: true, stop3: true, own: s.ideaOwn ? s.idea : s.own })
    this.#say("Ooh, tell me. Type it in, then press Use my idea.")
    this.ownInputTarget.focus()
  }

  closeOwn() {
    this.#did("own_idea_closed")
    this.#set({ ownOpen: false })
    if (!this.state.idea || this.state.ideaOwn) this.roll()
  }

  typeOwn({ target }) {
    this.#set({ own: target.value })
  }

  useOwn(event) {
    event.preventDefault()
    const own = this.state.own.trim()
    if (!own) return
    this.#set({ idea: own, ideaOwn: true, ideaSkipped: false, ownOpen: false, ideaTool: this.state.tool })
    this.#completed(this.#at("idea"), { idea_source: "own" })
    this.#afterIdea()
  }

  skipIdea() {
    clearTimeout(this.rollTimer)
    this.#set({ ideaSkipped: true, idea: "", genre: "", phrase: "", twist: "", rolling: false, stop1: true, stop2: true, stop3: true,
                ideaOwn: false })
    this.#completed(this.#at("idea"), { idea_source: "skipped" })
    this.#afterIdea()
  }

  // A3. Pointing at a prize shows what a game needs for it; picking one moves straight on, with the mascot popping
  // up to congratulate you on the way.

  previewPrize({ type, currentTarget }) {
    this.previewed = type === "mouseenter" || type === "focus" ? currentTarget.dataset.prize : null
    this.#renderPrizes()
  }

  claim({ params: { prize } }) {
    this.#set({ prize })
    this.#completed(this.#at("prize"), { prize })
    this.#cheerPrize()
    this.#goTo(this.#afterPrize())
  }

  // The commit. The pace starts at 45 min; when you build is yours to pick.

  pickPace({ target }) {
    this.#set({ pace: Number(target.value) })
    this.#did("pace_picked", { pace_minutes: this.state.pace })
    this.#hop()
    this.#reactToPace()
  }

  pickBuildTime({ target }) {
    this.#set({ buildTime: target.value })
    this.#did("build_time_picked", { build_time: target.value })
    this.#hop()
    this.#reactToPace()
  }

  // Back (from Hack Club Auth, say) to a page the browser kept as it was: the button is ready to try again.
  resume({ persisted }) {
    if (persisted) this.left = false
    if (persisted && this.state.signing) {
      clearTimeout(this.handoffTimer)
      clearInterval(this.countdown)
      this.#closeHandoff()
      this.#set({ signing: false, holdP: this.state.held ? 1 : 0 })
    }
  }

  // Hold to sign: pressing fills the button, and the signature goes on with it. Full means signed.
  holdStart(event) {
    const s = this.state
    if (!this.#commitReady() || s.signing || s.pledged || s.signTick >= 0 || s.holding) return
    // Inked already (back from Hack Club Auth without signing in): holding again goes straight back there.
    if (s.held && !this.signedInValue) return this.#signIn()
    // Not signed in, the pledge's button opens the portal; the hold that signs is in there, after your email.
    if (!this.signedInValue && event.currentTarget !== this.portalHoldTarget) {
      event.preventDefault?.()
      return this.openPortal()
    }
    if (!this.signedInValue && !this.hackClubEmail && !this.#emailOk()) {
      this.#did("email_invalid")
      this.#set({ emailTried: true })
      play("deny")
      return this.emailTarget.focus()
    }
    if (event.pointerId != null) {
      if (event.button !== 0) return
      try { event.currentTarget.setPointerCapture(event.pointerId) } catch {}
    }
    this.#did("hold_started")
    this.holdSince = performance.now()
    this.#set({ holding: true, letGo: false })
    this.#tickHold(HOLD.step / HOLD.fill, () => this.#finishHold())
  }

  // Letting go early runs it back. A tap (as if it were an ordinary button) runs a little way first, to show what
  // holding does; the second tap means holding isn't working for you, so it fills and signs by itself.
  holdEnd() {
    const s = this.state
    if (!s.holding || s.autofill) return
    const progress = Math.round(s.holdP * 100)
    const tapped = performance.now() - this.holdSince < HOLD.tap
    const taps = s.taps + (tapped ? 1 : 0)
    this.#did(tapped ? "sign_tapped" : "hold_let_go_early", { progress_percent: progress, taps })
    if (tapped && taps >= HOLD.taps) {
      this.#did("sign_autofilled", { taps })
      return this.#set({ taps, autofill: true })
    }
    this.#set({ holding: false, letGo: s.holdP > 0.05 || tapped, taps })
    if (tapped && s.holdP < HOLD.demo) {
      this.#tickHold(HOLD.step / HOLD.fill, null, HOLD.demo, () => this.#tickHold(-HOLD.step / HOLD.rewind))
    } else {
      this.#tickHold(-HOLD.step / HOLD.rewind)
    }
  }

  // Space or Enter can be held too.
  holdKey(event) {
    if (event.key !== " " && event.key !== "Enter") return
    event.preventDefault()
    if (!event.repeat) this.holdStart(event)
  }

  holdKeyEnd(event) {
    if (event.key === " " || event.key === "Enter") this.holdEnd()
  }

  // A click (or a long press's menu) isn't a hold, so it doesn't submit anything.
  holdClick(event) {
    event.preventDefault()
  }

  // Your email, in the portal: where Hack Club sends your code when you sign.

  typeEmail({ target }) {
    this.#set({ email: target.value, emailDone: false })
  }

  // Enter in the email field: nothing to submit yet, it's the hold that signs.
  submitEmail(event) {
    event.preventDefault()
    if (!this.#emailOk()) {
      this.#did("email_invalid")
      this.#set({ emailTried: true })
      return this.emailTarget.focus()
    }
    this.portalHoldTarget.focus()
    this.#say("Got it. Now hold the button to sign.")
  }

  #emailOk() {
    return !!this.state.email.trim() && this.emailTarget.checkValidity()
  }

  // "Did you mean …@gmail.com?": takes the fix and goes on to the hold.
  fixEmail() {
    const fixed = emailFix(this.state.email)
    if (!fixed) return
    this.#did("email_fixed")
    this.#set({ email: fixed, emailTried: false })
    this.portalHoldTarget.focus()
  }

  // The portal: Hack Clubbers, then prizes, then signing up. Already in Hack Club (whoami knows your email), it
  // goes straight to signing up.
  openPortal({ params: { scene } = {} } = {}) {
    if (this.signedInValue || !this.#commitReady() || this.state.signing) return
    const start = scene ?? (this.hackClubEmail ? "signup" : "people")
    this.#did("portal_opened", { scene: start })
    play("open")
    this.#showScene(start)
  }

  closePortal() {
    if (this.state.signing) return
    this.#did("portal_closed", { scene: this.state.portal })
    this.#set({ portal: null })
    this.#narrate()
    this.signInTarget.focus({ preventScroll: true })
  }

  portalKey(event) {
    if (event.key === "Escape" && this.state.portal) this.closePortal()
  }

  async #showScene(scene) {
    if (scene === "people") this.#startZoom()
    this.#set({ portal: scene })
    this.#did("portal_scene", { scene })
    const next = await this.#portalLine(scene)
    if (next !== "next" || this.state.portal !== scene) return
    play("open")
    this.#showScene(scene === "people" ? "treasure" : "signup")
  }

  // "This is Hack Club." zooms out from your game for PORTAL_ZOOM ms (none with reduced motion); Clippy speaks
  // once it has settled, or as soon as a click settles it.
  #startZoom() {
    this.portalYouTarget.textContent = this.#yourGame()
    this.portalTarget.removeAttribute("data-settled")
    this.zoomDone = new Promise(resolve => {
      this.settleZoom = () => { this.portalTarget.setAttribute("data-settled", ""); resolve() }
      setTimeout(this.settleZoom, reducedMotion() ? 0 : PORTAL_ZOOM)
    })
  }

  #afterZoom() {
    return this.zoomDone ?? Promise.resolve()
  }

  // True when a click went to settling the zoom (so it doesn't also move Clippy on).
  #settledZoom() {
    if (this.state.portal !== "people" || this.portalTarget.hasAttribute("data-settled")) return false
    this.settleZoom?.()
    return true
  }

  // "a murder mystery, in SSH": the kind of game you picked, in your tool.
  #yourGame() {
    const s = this.state
    const kind = !s.ideaOwn && s.genre ? `${/^[aeiou]/i.test(s.genre) ? "an" : "a"} ${s.genre}` : s.idea || "a game"
    const tool = this.#toolName()
    return tool ? `${kind}, in ${tool}` : kind
  }

  #portalLine(scene) {
    switch (scene) {
      case "people":
        return this.#afterZoom().then(() => this.#say("That's your game, in the middle of everyone's.",
                                                      { choices: [ { id: "next", label: "Whoa. And the prizes?", primary: true } ] }))
      case "treasure":
        return this.#say("And the prizes really show up. These are from #treasure-cove, the chat where people post what came in the mail.",
                         { choices: [ { id: "next", label: "Okay, I'm in", primary: true } ], excited: true })
      default:
        if (this.hackClubEmail) return this.#say("You're already in Hack Club, so this takes a second. Hold the button to sign.")
        requestAnimationFrame(() => { if (!this.state.email) this.emailTarget.focus({ preventScroll: true }) })
        return this.#say("Last thing: your email. Signing makes you a free Hack Club account. You type the code they email you, then you're right back here.")
    }
  }

  // On the pledge, Clippy hops for your prize (what he says about it is in #narrate).
  #cheerPrize() {
    if (this.state.prize) this.clippy.congratulate()
  }

  // Story: what Clippy says in his box.

  // Hi, for someone new: the sheet waits faded behind him until you answer (or just pick a tool).
  async #hello() {
    this.element.toggleAttribute("data-intro", true)
    this.storyClippy.play("Wave")
    const answer = await this.#say("Hi! I'm Clippy. It looks like you're trying to make a game.",
                                   { choices: [ { id: "yes", label: "Yes!", primary: true, advance: true }, { id: "what", label: "In what?" } ] })
    if (!answer || !this.element.hasAttribute("data-intro")) return
    this.#did("intro_answered", { answer })
    if (answer === "what") {
      const go = await this.#say("In the wrong tool! A spreadsheet, an email, Figma. Anything that isn't a game engine.",
                                 { choices: [ { id: "go", label: "Let's go", primary: true } ] })
      if (!go || !this.element.hasAttribute("data-intro")) return
    }
    this.#endIntro()
    this.#narrate()
  }

  #endIntro() {
    this.element.toggleAttribute("data-intro", false)
  }

  // His line for the step you're on.
  #narrate() {
    const s = this.state
    const prize = this.prizesValue.find(({ id }) => id === s.prize)
    switch (this.#nameOf(s.step)) {
      case "tool":
        return this.#say("Pick your platform: anything that isn't made for games. Game engines don't count.")
      case "idea": {
        if (s.ownOpen) return this.#say("Ooh, tell me. Type it in, then press Use my idea.")
        return this.#offerIdea()
      }
      case "prize":
        return this.#say("Start here. A game someone can finish is a real game, and it gets you a prize.", { excited: true })
      case "email":
        return this.#say("Where should Hack Club send your sign-in code?")
      case "commit": {
        if (s.buildTime) return this.#reactToPace()
        const cheer = prize ? `${prize.cheer} Finish your game and Hack Club ${prize.delivery}. ` : ""
        return this.#say(`${cheer}45 minutes a day is where most people start, so I picked it. When do you usually build?`)
      }
    }
  }

  #toolReaction() {
    const s = this.state
    if (s.tool === "other") return `${this.#toolName()}? Never seen that one. Let's go.`
    return TOOL_REACTIONS[s.tool] ?? ""
  }

  // The idea the reels landed on, with what you can do about it as his choices.
  async #offerIdea() {
    const s = this.state
    if (this.#nameOf(s.step) !== "idea" || s.ownOpen) return
    // While the reels spin you can already write your own, or leave it for later.
    const rolling = s.rolling
    const line = rolling ? (this.rolledOnce ? "Rolling…" : `${this.#toolReaction()} Want an idea? I'm rolling you one…`)
      : s.ideaSkipped && !s.idea ? "No idea yet? That's fine. Want me to roll one?"
      : s.ideaOwn ? `${capitalize(s.idea)}. Love it.`
      : s.genre ? `${capitalize(article(s.genre))} ${s.genre}… ${s.twist}?!`
      : "Want an idea?"
    const choices = [
      ...(s.idea && !rolling ? [ { id: "use", label: "Use this idea", primary: true } ] : []),
      ...(rolling ? [] : [ { id: "roll", label: "Roll again" } ]),
      { id: "own", label: "I have one" },
      { id: "later", label: "Decide later" }
    ]
    if (!rolling) this.rolledOnce = true
    const pick = await this.#say(line, { choices, excited: !rolling && !!s.genre && !s.ideaOwn })
    if (pick === "use") this.useIdea()
    else if (pick === "roll") this.roll({ type: "story" })
    else if (pick === "own") this.openOwn()
    else if (pick === "later") this.skipIdea()
  }

  async #reactToPace() {
    const s = this.state
    if (this.#nameOf(s.step) !== "commit") return
    if (!s.buildTime) return this.#say("When do you usually build?")
    const finish = this.#finishDate()
    const by = finish ? ` That's done by ${shortDate(finish)}.` : ""
    const checkIn = this.checkInsValue[s.buildTime]
    if (this.signedInValue) return this.#say(`I'll check in ${checkIn}.${by} Hold the button to sign your pledge.`)
    const pick = await this.#say(`I'll check in ${checkIn}.${by} One thing before you sign: who's behind all this.`,
                                 { choices: [ { id: "show", label: "Show me", primary: true } ] })
    if (pick === "show") this.openPortal()
  }

  // A click anywhere that isn't a control moves Clippy's story on (Story#advance), the way a click does in a visual
  // novel. Clicks on buttons, fields, links, tiles and cards do their own thing, and so does selecting text.
  advanceStory(event) {
    if (event.button !== 0 || event.defaultPrevented) return
    const control = event.target.closest("button, a, input, select, textarea, label, summary, [role=button], [contenteditable], [data-action*='click']")
    if (control && control !== this.element) return
    if (getSelection()?.toString()) return
    if (this.#settledZoom()) return
    this.story.advance()
  }

  #say(text, options) {
    return this.story.say(text, options)
  }

  // Flow

  #goTo(step) {
    clearTimeout(this.pickTimer)
    const moved = step !== this.state.step
    this.#set({ step, otherOpen: false })
    if (moved) this.#viewed()
    const s = this.state
    if (step === this.#at("idea") && !s.ideaSkipped && (!s.idea || (s.ideaTool !== s.tool && !s.ideaOwn))) this.roll()
    this.#narrate()
    this.rowTargets[step - 1].querySelector("h2").focus({ preventScroll: true })
  }

  // Rows by name, as numbered on the page (1 is the first), and the cell a row shows as.
  #at(name) {
    return this.rowTargets.findIndex(row => row.dataset.stepName === name) + 1
  }

  #nameOf(step) {
    return this.rowTargets[step - 1]?.dataset.stepName ?? null
  }

  #cell(step) {
    return `A${this.rowTargets.slice(0, step).filter(row => !row.hidden).length}`
  }

  #afterPrize() {
    return this.#at("commit")
  }

  // For PostHog. Each step is onboarding_step_viewed when you get to it, onboarding_action for what you try
  // there, and onboarding_step_completed (tool, idea, prize, email, then commit: the hold that signs in) once it's
  // answered.
  // Leaving before the pledge is signed is onboarding_abandoned, with where you were and what you did last.
  #completed(step, properties, options) {
    this.lastAction = "completed"
    capture("onboarding_step_completed", { step, step_name: this.#nameOf(step), ...properties }, options)
  }

  #viewed() {
    const { step, pledged } = this.state
    if (pledged || previewing()) return
    Object.assign(this, { stepSince: performance.now(), furthestStep: Math.max(this.furthestStep ?? 0, step) })
    capture("onboarding_step_viewed", { step, step_name: this.#nameOf(step) })
  }

  #did(action, properties = {}) {
    this.lastAction = action
    const { step } = this.state
    capture("onboarding_action", { action, step, step_name: this.#nameOf(step), ...properties })
  }

  // Off to Hack Club Auth, or done, isn't leaving.
  #abandoned() {
    const s = this.state
    if (this.left || this.stepSince == null || s.signing || s.pledged || s.signTick >= 0) return
    this.left = true
    capture("onboarding_abandoned", {
      step: s.step, step_name: this.#nameOf(s.step), furthest_step: this.furthestStep,
      seconds_on_step: Math.round((performance.now() - this.stepSince) / 1000), last_action: this.lastAction ?? null
    }, { transport: "sendBeacon" })
  }

  #afterIdea() {
    this.#goTo(this.state.prize ? this.#afterPrize() : this.#at("prize"))
  }

  // Moves the hold along by `delta` a step until it's full (then `full`) or empty, or, given `stop`, until it
  // gets that far (then `stopped`).
  #tickHold(delta, full, stop, stopped) {
    clearInterval(this.holdTicker)
    this.holdTicker = setInterval(() => {
      const holdP = Math.min(stop ?? 1, Math.max(0, this.state.holdP + delta))
      // A crackle building as it fills.
      if (delta > 0 && this.state.holding && (this.crackles = (this.crackles ?? 0) + 1) % 3 === 0) play("crackle", holdP)
      this.#set({ holdP })
      if (stop != null && holdP === stop) {
        clearInterval(this.holdTicker)
        return stopped?.()
      }
      if (holdP === 1 || holdP === 0) clearInterval(this.holdTicker)
      if (holdP === 1) full?.()
    }, HOLD.step)
  }

  // Signing the pledge is signing in. Already signed in, it signs right here. Otherwise the pledge is inked and it's
  // off to Hack Club Auth with the email you gave (or the one whoami knows, if you're signed in to Hack Club already).
  #finishHold() {
    this.#set({ holding: false, autofill: false })
    const s = this.state
    this.#completed(this.#at("commit"), { pace_minutes: s.pace, build_time: s.buildTime, signed_in: this.signedInValue },
                    { transport: "sendBeacon" })
    if (this.signedInValue) return this.#signPledge()

    this.#set({ held: true })
    this.#saveAnswers()
    this.#signIn()
  }

  // To Hack Club Auth, with the email you gave (or the one whoami knows). Without one, the portal asks for it.
  #signIn() {
    if (this.hackClubEmail) return this.#handOff("known")
    if (this.#emailOk()) {
      this.#set({ email: this.state.email.trim(), emailDone: true })
      return this.#handOff("email")
    }
    this.#showScene("signup")
  }

  // The handoff: the answers stay in this tab, the sheet breaks apart, and a dialog says what's about to happen (the
  // real address, the steps lighting up one by one, a countdown). Then the form goes to Hack Club Auth with your
  // email as login_hint, so it's already filled in there.
  #handOff(mode) {
    const s = this.state
    if (mode === "known") this.#set({ email: this.hackClubEmail })
    this.#saveAnswers()
    try { sessionStorage.setItem(SIGNING_KEY, "true") } catch {}
    this.#set({ signing: true })
    this.#did("handoff_shown", { mode })

    const name = this.#signerName()
    this.handoffLeadTarget.textContent = mode === "known"
      ? `You're already signed in to Hack Club${name ? ` as ${name}` : ""}, so this takes a second. Your pledge comes right back here.`
      : `Taking you to auth.hackclub.com as ${s.email}. Check the address bar: that's the only place you type your code.`
    this.handoffFormulaTarget.textContent = `=SIGN_IN("${s.email}") → #LOADING`
    this.handoffCellTarget.textContent = this.#cell(this.#at("commit"))
    const reduced = reducedMotion()
    const wait = reduced ? HANDOFF.reduced : HANDOFF[mode]
    const dialog = this.handoffTarget
    dialog.dataset.mode = mode
    dialog.style.setProperty("--handoff-ms", `${wait}ms`)

    // The break: the sheet shakes, tiles of it fly off, and the dialog comes up out of it.
    if (!reduced) {
      this.element.toggleAttribute("data-breaking", true)
      this.#shatter()
      play("shatter")
    }
    dialog.hidden = false
    const breaking = reduced ? 0 : HANDOFF.breaking
    setTimeout(() => {
      dialog.toggleAttribute("data-open", true)
      dialog.querySelector("h2").focus({ preventScroll: true })
    }, breaking)

    let left = Math.ceil(wait / 1000)
    const tick = () => { this.handoffStatusTarget.textContent = `Going by itself in ${left}…` }
    tick()
    clearInterval(this.countdown)
    this.countdown = setInterval(() => { left = Math.max(1, left - 1); tick() }, 1000)
    clearTimeout(this.handoffTimer)
    this.handoffTimer = setTimeout(() => this.goNow(), breaking + wait)
  }

  // Off to Hack Club Auth now (the countdown's end, or "Go now").
  goNow() {
    if (!this.state.signing) return
    clearTimeout(this.handoffTimer)
    clearInterval(this.countdown)
    this.handoffStatusTarget.textContent = "Off to Hack Club…"
    this.signInFormTarget.submit()
  }

  // Tiles of the sheet, each a cell with a bit of what you answered, flying out from the middle.
  #shatter() {
    const s = this.state
    const prize = this.prizesValue.find(({ id }) => id === s.prize)
    const bits = [ this.#toolName(), ...this.#pledgeIdea().split(" "), prize?.name, `${s.pace} min`, s.buildTime, "Pledge", "=SHIP(",
                   "TRUE", "A1", "A2", "A3", "A4", "" ].filter(bit => bit != null)
    const count = 22
    this.shatterTarget.replaceChildren(...Array.from({ length: count }, (_, i) => {
      const tile = document.createElement("span")
      const angle = (i / count) * Math.PI * 2 + Math.random() * 0.4
      const distance = 420 + Math.random() * 420
      tile.className = `onboarding-shatter__tile${i % 3 === 0 ? " onboarding-shatter__tile--blue" : ""}`
      tile.textContent = bits[i % bits.length]
      tile.style.left = `${50 + (Math.random() - 0.5) * 50}%`
      tile.style.top = `${50 + (Math.random() - 0.5) * 50}%`
      tile.style.setProperty("--dx", `${Math.cos(angle) * distance}px`)
      tile.style.setProperty("--dy", `${Math.sin(angle) * distance + 120}px`)
      tile.style.setProperty("--rot", `${(Math.random() - 0.5) * 140}deg`)
      tile.style.setProperty("--delay", `${Math.round(Math.random() * 160)}ms`)
      return tile
    }))
  }

  #closeHandoff() {
    this.handoffTarget.toggleAttribute("data-open", false)
    this.handoffTarget.hidden = true
    this.element.toggleAttribute("data-breaking", false)
    this.shatterTarget.replaceChildren()
  }

  // Signed in to Hack Club but not to us yet? Hack Club Auth's whoami tells us your first name, so the pledge
  // is signed in it as you hold. Anything else (not signed in there, or not allowed from here) leaves it unsigned.
  async #askWhoami() {
    if (!this.whoamiUrlValue) return
    try {
      const response = await fetch(this.whoamiUrlValue, { credentials: "include" })
      const { signed_in: signedIn, first_name: firstName, email } = await response.json()
      if (!signedIn) return
      if (firstName) this.hackClubName = firstName
      // Signed in to Hack Club already: no email to ask for.
      if (email) this.hackClubEmail = email
      this.#render()
    } catch {}
  }

  #signerName() {
    return this.nameValue || this.hackClubName || ""
  }

  #hop() {
    clearTimeout(this.hopTimer)
    this.mascotTarget.toggleAttribute("data-hop", true)
    this.hopTimer = setTimeout(() => this.mascotTarget.toggleAttribute("data-hop", false), 170)
  }

  #commitReady(s = this.state) {
    return !!(s.tool && s.prize && s.pace && s.buildTime)
  }

  // The ceremony (see CEREMONY). With reduced motion, it's simply signed (and Clippy still says so).
  #signPledge() {
    const signedOn = isoDate(new Date())
    if (reducedMotion()) {
      this.#set({ pledged: true, signing: false, signedOn })
      this.#congratulate(`Signed. I'll check in ${this.checkInsValue[this.state.buildTime]} to keep you on track.`)
      this.#showDayOne()
      this.#saveAnswers()
      return this.saveProject()
    }

    this.#set({ signing: false, signTick: 0, signedOn, holdP: 1 })
    this.#congratulate(`Signed. I'll check in ${this.checkInsValue[this.state.buildTime]} to keep you on track.`)
    clearInterval(this.ceremonyTicker)
    this.ceremonyTicker = setInterval(() => {
      const tick = this.state.signTick + 1
      if (CEREMONY.hops.includes(tick)) this.#hop()
      if (tick === CEREMONY.signed) {
        this.state.pledged = true
        this.#saveAnswers()
      }
      if (tick > CEREMONY.ticks) {
        clearInterval(this.ceremonyTicker)
        this.#set({ signTick: -1 })
        return this.saveProject()
      }
      this.#set({ signTick: tick })
      if (tick === CEREMONY.signed) this.#showDayOne()
    }, CEREMONY.tick)
  }

  // The signed pledge becomes your project, and off you go to it. (Try again, if it didn't save.) If you'd already
  // pledged, your project stays as it was.
  async saveProject() {
    const s = this.state
    this.saveErrorTarget.hidden = true
    const project = { tool: s.tool, tool_name: this.#toolName(), idea: this.#pledgeIdea(), prize: s.prize,
                      pace_minutes: s.pace, build_time: s.buildTime }
    try {
      const response = await fetch(this.projectUrlValue, {
        method: "POST",
        headers: { "Content-Type": "application/json", Accept: "application/json",
                   "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content },
        body: JSON.stringify({ project })
      })
      if (!response.ok) throw new Error(`Saving the pledge: ${response.status}`)
      const { location } = await response.json()
      // Anything Turbo kept of the project from before it existed was the redirect back here.
      window.Turbo?.cache.clear()
      window.Turbo ? window.Turbo.visit(location) : window.location.assign(location)
    } catch (error) {
      this.#did("pledge_save_failed", { error: String(error.message ?? error) })
      this.saveErrorTarget.hidden = false
    }
  }

  // "Day 1 starts now." can land below the fold on a short screen; bring it up.
  #showDayOne() {
    this.commitTarget.querySelector(".onboarding-commit__signed")
      .scrollIntoView({ block: "nearest", behavior: reducedMotion() ? "auto" : "smooth" })
  }

  // The day you'd log your last hour: sessions of `pace` minutes, one a day (only Saturdays and Sundays if you
  // The hours your pick takes (its price through the shop's rates), or the first-tier hours before you've picked.
  #hoursNeeded(s = this.state) {
    return this.prizesValue.find(({ id }) => id === s.prize)?.hours ?? this.hoursValue
  }

  // build on weekends), from the day wrong tool starts, or today if that's later.
  #finishDate(s = this.state) {
    if (!s.pace) return null
    let sessions = Math.ceil((this.#hoursNeeded(s) * 60) / s.pace)
    const today = new Date()
    const day = new Date(Math.max(localDate(this.programValue.start), new Date(today.getFullYear(), today.getMonth(), today.getDate())))
    for (;;) {
      if (s.buildTime !== "weekends" || [ 0, 6 ].includes(day.getDay())) sessions--
      if (sessions <= 0) return day
      day.setDate(day.getDate() + 1)
    }
  }

  // What the pledge says you'll ship: the genre and twist you rolled (the tool comes after "in"), what you wrote,
  // or something cursed if you skipped.
  #pledgeIdea(s = this.state) {
    if (!s.idea) return "something cursed"
    if (!s.ideaOwn && s.genre) return pledgeText(s.genre, s.twist)
    return s.idea
  }

  // Clippy, perched on the pledge, congratulates you, saying `message` if there is one (it stays up a little
  // after he's done). Another reason to congratulate you starts him over.
  #congratulate(message = "") {
    clearTimeout(this.mascotTimer)
    this.mascotSayTarget.textContent = message
    if (message) this.#say(message, { excited: true })
    this.clippy.congratulate(() => {
      this.mascotTimer = setTimeout(() => { this.mascotSayTarget.textContent = "" }, 1200)
    })
  }

  #after(delay, callback) {
    clearTimeout(this.pickTimer)
    this.pickTimer = setTimeout(callback, delay)
  }

  #set(changes) {
    Object.assign(this.state, changes)
    this.#render()
  }

  #tool(s = this.state) {
    return this.toolsValue.find(tool => tool.id === s.tool)
  }

  #toolName(s = this.state) {
    const tool = this.#tool(s)
    if (!tool) return ""
    return tool.id === "other" ? (s.custom.trim() || "Other") : tool.name
  }

  // Where the hours will come from: the tool's tracker, or for Other, the Hackatime plugin if the name sounds like
  // code (Project::CODE_NAMES) and Lapse otherwise.
  #tracker() {
    const tool = this.#tool()
    if (tool?.tracker) return tool.tracker
    return new RegExp(this.codeNamesValue, "i").test(this.state.custom) ? "hackatime" : "lapse"
  }

  #phrases() {
    const tool = this.#tool()
    if (!tool) return [ "in the wrong tool" ]
    if (tool.id !== "other") return tool.phrases
    const name = this.state.custom.trim() || "your tool"
    return [ `in ${name}`, `built inside ${name}`, `that only runs in ${name}`, `where ${name} is the engine` ]
  }

  #saveAnswers() {
    const answers = Object.fromEntries(ANSWERS.map(key => [ key, this.state[key] ]))
    try { sessionStorage.setItem(ANSWERS_KEY, JSON.stringify(answers)) } catch {}
  }

  #restoreAnswers() {
    try {
      const answers = JSON.parse(sessionStorage.getItem(ANSWERS_KEY)) ?? {}
      return Object.fromEntries(ANSWERS.filter(key => key in answers).map(key => [ key, answers[key] ]))
    } catch {
      return {}
    }
  }

  // Drawing

  #render() {
    const s = this.state
    const tool = this.#tool()
    const toolName = this.#toolName()
    const prize = this.prizesValue.find(prize => prize.id === s.prize)
    const finish = this.#finishDate()
    const held = s.held && !this.signedInValue
    const done = { tool: !!s.tool, idea: !!s.idea || s.ideaSkipped, prize: !!prize, commit: s.pledged || held }
    const values = {
      tool: toolName,
      idea: s.idea ? capitalize(s.idea) : s.ideaSkipped ? "Not decided yet" : "",
      prize: prize?.full ?? "",
      commit: s.pledged && finish ? `Signed · done by ${shortDate(finish)}` : held ? "Inked · waiting on Hack Club" : ""
    }

    this.rowTargets.forEach((row, index) => {
      const step = index + 1
      const name = row.dataset.stepName
      const active = step === s.step
      const later = name === "idea" && s.ideaSkipped && !s.idea
      row.dataset.state = active ? "active" : done[name] ? "done" : "locked"
      this.summaryTargets[index].disabled = active || !done[name]
      this.valueTargets[index].textContent = values[name]
      this.valueTargets[index].classList.toggle("onboarding-row__value--later", later)
      const cell = this.#cell(step)
      this.numberTargets[index].textContent = cell.slice(1)
      this.cellTargets[index].textContent = cell
    })

    this.#renderTools()
    this.#renderIdea(toolName)
    this.#renderPrizes()
    this.#renderCommit(toolName, finish)
    this.#renderPortal()

    const slug = s.idea ? s.idea.replace(/^(a|an) /i, "").toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_|_$/g, "").slice(0, 36) : "untitled_game"
    this.fileNameTarget.textContent = tool ? slug + tool.extension : "untitled_wrong_game"
    const steps = this.rowTargets.filter(row => !row.hidden).length
    const at = this.#cell(s.step)
    this.progressTarget.textContent = s.pledged ? "Day 1" : `Step ${at.slice(1)} of ${steps}`
    this.nameBoxTarget.textContent = at
    this.formulaTarget.textContent = this.#formula(toolName, finish)
    this.element.toggleAttribute("data-saved", s.pledged)
    this.projectTabTarget.setAttribute("aria-disabled", !(s.pledged || this.hasProjectValue))
  }

  #formula(toolName, finish) {
    const s = this.state
    switch (this.#nameOf(s.step)) {
      case "tool": return s.otherOpen ? `=PICK("${s.custom || "…"}")` : s.tool ? `=PICK("${toolName}")` : "=PICK(platform)"
      case "idea":
        if (s.rolling) return `=IDEA(RAND(), "${toolName}")`
        if (s.ownOpen) return `="${s.own}"`
        return s.idea ? `="${s.idea}"` : `=IDEA(RAND(), "${toolName}")`
      case "prize": return `=PRIZE(${this.#prizeShown()?.name ? `"${this.#prizeShown().name}"` : "?"})`
      default: {
        const idea = this.#pledgeIdea().replace(/^(a|an) /i, "")
        const date = finish ? `DATE(${finish.getMonth() + 1},${finish.getDate()})` : "DATE(?,?)"
        const ship = `=SHIP("${idea}","${toolName || "?"}",${date})`
        return s.pledged ? `${ship} → TRUE` : s.signing ? `${ship} → #LOADING` : ship
      }
    }
  }

  #renderTools() {
    const s = this.state
    this.toolTargets.forEach(tile => {
      const id = tile.dataset.tool
      const selected = s.tool === id && !s.otherOpen
      tile.toggleAttribute("data-selected", selected)
      tile.toggleAttribute("data-editing", id === "other" && s.otherOpen)
      tile.querySelector("button").setAttribute("aria-pressed", selected)
    })
    this.otherNameTarget.textContent = s.tool === "other" && s.custom.trim() ? s.custom.trim() : "Other"
    if (this.otherInputTarget.value !== s.custom) this.otherInputTarget.value = s.custom
    const verdict = this.#verdict()
    this.otherVerdictTarget.textContent = verdict.text
    this.otherVerdictTarget.dataset.kind = verdict.kind
    this.otherMoodTarget.textContent = verdict.mood
    this.otherSubmitTarget.disabled = verdict.kind === "engine"
  }

  #renderIdea(toolName) {
    const s = this.state
    const tool = this.#tool()
    const [ genreReel, phraseReel, twistReel ] = this.reelTargets
    this.ideaTarget.dataset.mode = s.ownOpen ? "own" : "roll"
    this.articleTarget.textContent = s.genre ? article(s.genre) : "a"
    genreReel.textContent = s.genre || "…"
    genreReel.toggleAttribute("data-spinning", !s.stop1)
    phraseReel.textContent = s.phrase || "…"
    phraseReel.toggleAttribute("data-spinning", !s.stop2)
    twistReel.textContent = s.twist || "…"
    twistReel.toggleAttribute("data-spinning", !s.stop3)
    this.diceTarget.style.rotate = `${s.spin * 90}deg`
    this.rollLabelTarget.textContent = s.rolling ? "Rolling…" : "Roll again"
    this.useIdeaTarget.disabled = s.rolling || !s.idea

    if (this.ownInputTarget.value !== s.own) this.ownInputTarget.value = s.own
    this.ownInputTarget.placeholder = `a heist game ${tool && tool.id !== "other" ? tool.phrases[0] : `in ${toolName}`}`
    this.useOwnTarget.disabled = !s.own.trim()
  }

  #renderPrizes() {
    const s = this.state
    this.prizeTargets.forEach(card => {
      const claimed = card.dataset.prize === s.prize
      card.toggleAttribute("data-claimed", claimed)
      card.setAttribute("aria-pressed", claimed)
    })
    const shown = this.#prizeShown()?.id
    this.prizeTargetTargets.forEach(card => { card.hidden = card.dataset.prize !== shown })
    if (this.#nameOf(s.step) === "prize") this.formulaTarget.textContent = this.#formula()
  }

  // The prize whose card shows under the shelf: the one you're pointing at, else your pick, else the first.
  #prizeShown() {
    const id = this.previewed ?? this.state.prize
    return this.prizesValue.find(prize => prize.id === id) ?? this.prizesValue[0]
  }

  // The portal: which scene, the email field (or the one Hack Club knows) and the hold. A bad address only says so
  // once you've tried it.
  #renderPortal() {
    if (!this.hasPortalTarget) return
    const s = this.state
    this.portalTarget.hidden = !s.portal
    if (s.portal) this.portalTarget.dataset.scene = s.portal
    const email = this.hackClubEmail ?? s.email
    if (this.emailTarget.value !== email) this.emailTarget.value = email
    this.emailTarget.readOnly = s.signing || !!this.hackClubEmail // not disabled: it still goes along as login_hint
    const bad = s.emailTried && !this.hackClubEmail && !this.#emailOk()
    this.emailTarget.setAttribute("aria-invalid", bad)
    const ok = !!this.hackClubEmail || this.#emailOk()
    const fixed = this.hackClubEmail ? null : emailFix(s.email)
    this.emailTarget.toggleAttribute("data-ok", ok && !fixed)
    this.emailNoteTarget.toggleAttribute("data-bad", bad && !fixed)
    this.emailNoteTarget.textContent = fixed ? "Did you mean"
      : bad ? (s.email.trim() ? "That doesn't look like an email yet. It needs an @ and a dot, like you@example.com."
                              : "Type your email first. That's where your code goes.")
      : this.hackClubEmail ? "You're already in Hack Club, so this is the email you'll sign in with."
      : "Hack Club emails you a 6-digit code here."
    this.emailFixTarget.hidden = !fixed
    this.emailFixTarget.textContent = fixed ? `${fixed}?` : ""
    this.portalHoldTarget.toggleAttribute("data-waiting", !ok && !this.signedInValue)
    this.nextEmailTargets.forEach(target => { target.textContent = email.trim() || "your email" })

    const held = s.held && !this.signedInValue
    this.portalHoldTarget.disabled = !this.#commitReady() || s.signing
    this.portalHoldFillTarget.style.inlineSize = `${(s.signing || held ? 1 : s.holdP) * 100}%`
    this.portalHoldLabelTarget.textContent = s.signing ? "Off to Hack Club…"
      : s.autofill ? "Signing…"
      : s.holding ? "Keep holding…"
      : s.letGo ? "Hold until it fills"
      : "Hold to sign your pledge"
  }

  #renderCommit(toolName, finish) {
    const s = this.state
    const busy = s.pledged || s.signing || s.signTick >= 0 || s.holding
    this.paceTargets.forEach(input => { input.checked = Number(input.value) === s.pace; input.disabled = busy })
    this.buildTimeTargets.forEach(input => { input.checked = input.value === s.buildTime; input.disabled = busy })

    // "About 55 hrs at 45 min a day: you'd finish by May 2." (and a word if that's after wrong tool ends). The hours
    // are the prize card's estimate, so the date follows from a number you've seen.
    const end = localDate(this.programValue.end)
    const late = finish && finish > end
    this.finishLineTarget.replaceChildren(...(finish
      ? [ `About ${this.#hoursNeeded(s)} hrs at ${paceLabel(s.pace)} a day: you'd finish by `,
          Object.assign(document.createElement("b"), { textContent: shortDate(finish) }), ".",
          late ? ` That's after wrong tool ends on ${shortDate(end)}.` : "" ]
      : []))
    this.finishLineTarget.toggleAttribute("data-late", !!late)

    // The pledge
    const tool = this.#tool()
    fill(this.pledgeIdeaTarget, this.#pledgeIdea())
    this.pledgePrepositionTarget.textContent = tool?.preposition ?? "in"
    fill(this.pledgeToolTarget, toolName || "the wrong tool")
    fill(this.pledgeDateTarget, finish && shortDate(finish), "\u2003\u2003\u2003")
    fill(this.pledgePaceTarget, this.paceTargets.find(input => Number(input.value) === s.pace)?.dataset.label, "\u2003\u2003\u2003")
    this.pledgeEveryTarget.textContent = s.buildTime === "weekends" ? "every weekend day" : "every day"
    const checkIn = this.checkInsValue[s.buildTime]
    this.accountableTarget.textContent = `Clippy will check in${checkIn ? ` ${checkIn}` : ""} to keep you on track.`
    this.pledgeTrackerTarget.textContent = this.#tracker() === "hackatime"
      ? "Hours come from the Hackatime plugin in your editor."
      : "Hours come from Lapse recordings, or the Hackatime plugin for any code you write in an editor."

    // The signature goes on as you hold (your name, if Hack Club's told us it), and finishes in the ceremony.
    const name = this.#signerName()
    const ceremony = s.signTick >= 0
    const held = s.held && !this.signedInValue
    const ink = s.pledged || s.signing || ceremony || held ? 1 : s.holdP
    const written = ceremony ? Math.max(Math.ceil(s.holdP * name.length), s.signTick + 1) : Math.ceil(ink * name.length)
    this.signatureTarget.textContent = name.slice(0, written)
    this.inkTarget.style.inlineSize = `${ink * 100}%`
    this.commitTarget.toggleAttribute("data-inked", ink > 0)
    this.commitTarget.toggleAttribute("data-pledged", s.pledged)

    // The button fills as you hold it.
    const ready = this.#commitReady()
    this.signInTarget.disabled = !ready || (busy && !s.holding)
    this.signInTarget.toggleAttribute("data-holding", s.holding)
    this.signInTarget.toggleAttribute("data-signing", s.signing)
    this.signInTarget.setAttribute("aria-busy", s.signing)
    this.holdFillTarget.style.inlineSize = `${(s.signing || ceremony || held ? 1 : s.holdP) * 100}%`
    this.signInLabelTarget.textContent = s.signing ? "Signing in with Hack Club…"
      : held ? "Inked. Finish at Hack Club"
      : !this.signedInValue ? "Sign with Hack Club"
      : s.autofill ? "Signing…"
      : s.holding ? "Keep holding…"
      : s.taps ? "Press and hold to sign"
      : "Hold to sign with Hack Club"
    this.signHintTarget.textContent = s.signing ? "Your pledge is tied to your Hack Club account."
      : held ? "Your pledge is inked. Hack Club just needs your code."
      : !s.pace && !s.buildTime ? "Answer both to sign."
      : !s.pace ? "Pick a pace first."
      : !s.buildTime ? "Pick a time first."
      : s.autofill ? "No need to hold. Signing it for you."
      : s.letGo && s.taps ? "Keep it pressed until it fills, about a second. Or tap once more."
      : s.letGo ? "Almost. Hold until it's signed."
      : !this.signedInValue ? "It's free, and you're right back here after."
      : "Holding signs your name to this pledge."
  }
}

function any(list) {
  return list[Math.floor(Math.random() * list.length)]
}

function pickOther(list, current) {
  let pick = any(list)
  while (list.length > 1 && pick === current) pick = any(list)
  return pick
}

function article(word) {
  return /^[aeiou]/i.test(word) ? "an" : "a"
}

function escapeRegExp(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
}

// "a snake clone in Google Sheets, where the floor is lava": what the reels read together.
function ideaText(genre, phrase, twist) {
  return `${article(genre)} ${genre} ${phrase}, ${twist}`
}

// "a snake clone where the floor is lava": what the pledge stores (the tool follows "in"). Answers saved before
// there were twists have none.
function pledgeText(genre, twist) {
  return [ article(genre), genre, twist ].filter(Boolean).join(" ")
}

function capitalize(text) {
  return text.charAt(0).toUpperCase() + text.slice(1)
}

// A blank in the pledge: the answer, or what it's waiting on.
function fill(blank, answer, placeholder = "") {
  blank.textContent = answer || placeholder
  blank.toggleAttribute("data-empty", !answer)
}

// "2026-10-02" as that day in local time (new Date() would read it as UTC midnight).
function localDate(iso) {
  const [ year, month, day ] = iso.split("-").map(Number)
  return new Date(year, month - 1, day)
}

// "Oct 15"
function shortDate(date) {
  return date.toLocaleDateString("en-US", { month: "short", day: "numeric" })
}

// Today (or any day) as "2026-09-30", in local time.
function isoDate(date) {
  return [ date.getFullYear(), date.getMonth() + 1, date.getDate() ].map(part => String(part).padStart(2, "0")).join("-")
}


// Whether we just came back from signing the pledge at Hack Club Auth. Reading it clears it.
function takeSigningFlag() {
  try {
    const signing = sessionStorage.getItem(SIGNING_KEY) === "true"
    sessionStorage.removeItem(SIGNING_KEY)
    return signing
  } catch {
    return false
  }
}

function reducedMotion() {
  return matchMedia("(prefers-reduced-motion: reduce)").matches
}

// Common slips in an email's domain ("gmial.com", "gmail.con"), so the code doesn't go to an inbox that isn't there.
const EMAIL_SLIPS = {
  "gmial.com": "gmail.com", "gmai.com": "gmail.com", "gmal.com": "gmail.com", "gamil.com": "gmail.com",
  "gnail.com": "gmail.com", "gmail.co": "gmail.com", "gmail.con": "gmail.com", "gmail.cm": "gmail.com",
  "gmaill.com": "gmail.com", "hotmial.com": "hotmail.com", "hotmai.com": "hotmail.com", "hotmail.con": "hotmail.com",
  "outlok.com": "outlook.com", "outloook.com": "outlook.com", "outlook.con": "outlook.com",
  "yaho.com": "yahoo.com", "yahooo.com": "yahoo.com", "yahoo.con": "yahoo.com",
  "iclod.com": "icloud.com", "icloud.con": "icloud.com", "icould.com": "icloud.com",
}

// The address with its domain put right, or null when there's nothing to fix.
function emailFix(email) {
  const [ name, domain, ...rest ] = email.trim().split("@")
  const right = !rest.length && name && EMAIL_SLIPS[domain?.toLowerCase()]
  return right ? `${name}@${right}` : null
}
