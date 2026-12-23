'use strict'
;(() => {
  const $ = (id) => document.querySelector(id)
  const root = document.documentElement
  const main = $('main')
  const home = $('#home')
  const second = $('#try')
  const actor = $('#theatre')
  const machine = $('.machine')
  const intro = $('.intro')
  const demo = $('.demo')
  const background = $('.field')
  const motion = $('.motion')
  const dialog = $('#install')
  const trialLink = $('.nav-try')
  const entryHash = location.hash
  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)')
  const player = petPlayer()
  let quiet = reduced.matches,
    progress = 0,
    end = false,
    compact = false,
    layout,
    scrollFrame = 0
  let activeDemo = false
  const clamp = (v) => Math.max(0, Math.min(1, v))
  const lerp = (a, b, f) => a + (b - a) * f
  const smooth = (a, b, p) => {
    const x = clamp((p - a) / (b - a))
    return x * x * (3 - 2 * x)
  }
  const bell = (p, a, b, c) => smooth(a, b, p) * (1 - smooth(b, c, p))
  const mix = (a, b, t) => a.map((v, i) => lerp(v, b[i], t))
  const transform = (node, value) => {
    node.style.transform = value
  }
  const geometry = (node) => {
    const box = node.getBoundingClientRect()
    return { x: box.x + box.width / 2, y: box.y + scrollY + box.height / 2, w: box.width, h: box.height }
  }
  const modes = [
    ['KeyQ', 'KeyW', 'KeyE', 'Digit1', 'Digit2', 'Digit3', 'Backquote'],
    ['KeyR', 'KeyT', 'Digit4', 'Digit5'],
    ['KeyY', 'KeyU', 'KeyI', 'Digit6', 'Digit7', 'Digit8'],
    ['KeyO', 'KeyP', 'BracketLeft', 'BracketRight', 'Digit9', 'Digit0', 'Minus', 'Equal', 'Backslash'],
    ['KeyA', 'KeyS', 'KeyD'],
    ['KeyF', 'KeyG'],
    ['KeyH', 'KeyJ', 'KeyK'],
    ['KeyL', 'Semicolon', 'Quote'],
    ['KeyZ', 'KeyX', 'KeyC'],
    ['KeyV', 'KeyB'],
    ['KeyN', 'KeyM'],
    ['Comma', 'Period', 'Slash'],
    ['Space'],
    ['Enter', 'NumpadEnter'],
    ['Backspace', 'Delete'],
    ['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown'],
  ]
  // Stagger a short arc of letter keycaps. They exist only in the
  // crossover and fold into the two actual controls at the end.
  function cap(letter, kind) {
    const key = document.createElement('div')
    key.className = 'prop ' + kind
    key.setAttribute('aria-hidden', 'true')
    key.innerHTML =
      '<div class="float-key"><div class="key-side"></div><div class="key-top">' +
      letter +
      '</div></div>'
    main.appendChild(key)
    return key
  }
  const nameKeys = [...'NAIWA'].map((letter) => cap(letter, 'letter'))
  const arcs = document.createElement('div')
  arcs.className = 'arcs'
  arcs.setAttribute('aria-hidden', 'true')
  arcs.innerHTML =
    '<svg width="100%" height="100%" viewBox="-520 -400 1040 800" preserveAspectRatio="none" fill="none"><g stroke="white" stroke-width=".85"><ellipse cx="0" cy="5" rx="494" ry="354" opacity=".55"/><ellipse cx="0" cy="5" rx="511" ry="361" opacity=".28"/><ellipse cx="0" cy="5" rx="474" ry="345" opacity=".2"/></g></svg>'
  main.appendChild(arcs)
  function placeKey(key, cx, cy, size, turn, yaw, tilt, depth, shadow) {
    const cap = key.firstElementChild
    transform(
      key,
      'translate3d(' + (cx - size / 2) + 'px,' + (cy - size / 2) + 'px,0) scale(' + size / 100 + ')'
    )
    transform(
      cap,
      'perspective(520px) rotate(' + turn + 'deg) rotateY(' + yaw + 'deg) rotateX(' + tilt + 'deg)'
    )
    key.style.zIndex = depth
    key.style.setProperty('--key-shadow', shadow)
    key.classList.add('ready')
  }
  function flyKeys({ w, h, a, keys, distance, start }, p, shade, t, simple, screenY) {
    const flight = simple ? 0 : bell(p, 0.09, 0.49, 0.89)
    const accent = simple ? 0 : bell(p, 0.263, 0.485, 0.709)
    const rx = compact ? Math.min(0.42 * w, h * 0.37) : Math.min(w * 0.376, h * 0.709)
    const ry = compact ? Math.min(h * 0.315, w * 0.61) : Math.min(h * 0.38, w * 0.37)
    const center = screenY + h * (compact ? 0.5 : 0.486)
    const shadow = 'rgba(' + shade + ',.24)'
    arcs.style.opacity = accent * 0.83
    if (accent > 0) {
      const aw = 2.105 * rx,
        ah = 2.24 * ry
      arcs.style.width = aw + 'px'
      arcs.style.height = ah + 'px'
      transform(
        arcs,
        'translate3d(' +
          (w - aw) * 0.5 +
          'px,' +
          (center - ah / 2) +
          'px,0) rotate(' +
          ((p - 0.5) * -48 - 5.7) +
          'deg)'
      )
    }
    nameKeys.forEach((item, i) => {
      if (accent <= 0) {
        item.classList.remove('ready')
        return
      }
      const angle = (i - 2) * (compact ? 0.373 : 0.39) + (p - 0.5) * (compact ? 0.87 : 1.71) + 0.07
      const stagger = (i - 2) * 0.012
      const release = smooth(0.281 + stagger, 0.438 + stagger, p)
      const collect = smooth(0.537 + stagger, 0.71 + stagger, p)
      const enter = release * (1 - collect)
      const radius = 0.52 + 0.48 * release + 0.88 * collect
      const cx = w / 2 + Math.sin(angle) * rx * radius
      const cy = center + (Math.cos(angle) * ry - Math.sin(angle) * rx * 0.09) * radius
      const size =
        Math.min(compact ? w * 0.124 : w * 0.074, h * 0.118) *
        (0.76 + 0.24 * Math.cos(angle * 2)) *
        (0.23 + 0.77 * release + 0.5 * collect)
      item.style.opacity = Math.min(1, enter * 1.48)
      placeKey(
        item,
        cx,
        cy,
        size,
        -angle * 31 - 4 - 66 * (1 - release) + 42 * collect,
        12 * Math.sin(angle) + 44 * (1 - release),
        9 + 19 * (1 - enter),
        release < 0.82 ? 1 : 4,
        shadow
      )
    })
    props.forEach(({ key }, i) => {
      const k = keys[i],
        sign = i ? 1 : -1
      const startX = a.x + (i ? 0.414 : -0.333) * a.w
      const startY = a.y + (i ? -0.211 : -0.331) * a.w
      const startWidth = (i ? 0.103 : 0.117) * a.w
      const away = smooth(0.088 + i * 0.02, 0.472, p)
      const homeward = smooth(i ? 0.518 : 0.52, i ? 0.831 : 0.847, p)
      const fromY = startY - Math.min(screenY, start) - p * h * 0.099
      const peakX = w * 0.5 + sign * rx * (compact ? 0.9 : 0.964)
      const peakY = h * (compact ? 0.5 : 0.486) + (i ? -1 : 1) * ry * (compact ? 0.525 : 0.175)
      const cx =
        lerp(lerp(startX, peakX, away), k.x, homeward) +
        (compact && i ? 0.084 * w * Math.sin(homeward * Math.PI) : 0)
      const cy =
        screenY +
        lerp(lerp(fromY, peakY, away), k.y - Math.max(screenY, distance), homeward) +
        Math.sin(homeward * Math.PI) * (i ? (compact ? 0.13 : 0.128) : compact ? 0.094 : 0.274) * h -
        Math.sin(away * Math.PI) * (i ? -0.022 : compact ? 0.015 : 0.108) * h
      const keySize = simple
        ? t
          ? k.w
          : startWidth
        : lerp(startWidth, k.w, t) *
          (1 +
            flight * (compact ? 0.024 : 0.27) +
            Math.sin(homeward * Math.PI) * (i ? 0.06 : compact ? 0.06 : 0.31))
      const turn = sign * ((i ? 14 : 17) * (1 - t) + flight * 22 - 38 * Math.sin(Math.PI * homeward))
      const left = simple ? (t ? k.x : startX) : cx
      const top = simple ? (t ? k.y : startY) : cy
      placeKey(
        key,
        left,
        top,
        keySize,
        turn,
        -sign * 15 * (1 - t),
        11 * (1 - t),
        (!i && p < 0.54) || (i && compact && p > 0.53 && p < 0.705) ? 1 : 5,
        shadow
      )
      key.style.pointerEvents = p < 0.18 ? 'auto' : 'none'
    })
  }
  const props = Array.from(document.querySelectorAll('.seat button'), (button, i) => {
    const label = button.dataset.key
    const key = cap(label, 'movable')
    for (const target of [button, key]) {
      target.addEventListener('pointerenter', () => key.classList.add('hover'))
      target.addEventListener('pointerleave', () => key.classList.remove('hover'))
      target.addEventListener('click', () => hit(i === 0 ? 0 : 3))
    }
    return { key, button, timer: 0 }
  })
  const lights = [$('.near'), $('.far')]
  let lastCap = -Infinity
  function releaseKeys() {
    lastCap = -Infinity
    for (const prop of props) {
      clearTimeout(prop.timer)
      prop.key.classList.remove('pushed', 'hover')
    }
    for (const light of lights) for (const animation of light.getAnimations()) animation.cancel()
    player.releaseKeys()
  }
  function hit(zone, showKey = true) {
    if (zone < 0 || dialog.open || (progress > 0.18 && !activeDemo && !quiet)) return
    const index = !showKey ? -1 : zone === 0 ? 0 : zone === 3 ? 1 : -1
    if (!quiet && activeDemo) {
      const light = lights[[0, 1, 4, 5, 8, 9, 12].includes(zone) ? 0 : 1]
      for (const current of light.getAnimations()) current.cancel()
      light.animate([{ opacity: 0 }, { opacity: 0.78, offset: 0.29 }, { opacity: 0 }], {
        duration: 465,
        easing: 'ease-out',
      })
    }
    if (index >= 0) {
      const obj = props[index]
      const now = performance.now()
      const gap = now - lastCap
      const quick = activeDemo && !quiet && gap < 310
      lastCap = now
      // Let the previous cap spring up before the next alternating tap.
      if (quick) {
        const other = props[1 - index]
        clearTimeout(other.timer)
        other.key.classList.remove('pushed')
      }
      const downTime = quick ? Math.min(176, Math.max(88, gap * 0.82)) : 310
      obj.key.classList.add('pushed')
      clearTimeout(obj.timer)
      obj.timer = setTimeout(() => obj.key.classList.remove('pushed'), downTime)
    }
    player.strike(zone)
  }
  function keydown(event) {
    if (
      event.repeat &&
      ['Enter', 'NumpadEnter', 'Space'].includes(event.code) &&
      event.target.closest?.('.seat button')
    ) {
      event.preventDefault()
      return
    }
    if (
      event.metaKey ||
      event.altKey ||
      event.ctrlKey ||
      event.isComposing ||
      event.repeat ||
      event.defaultPrevented ||
      dialog.open
    )
      return
    const target = event.target
    if (!(target instanceof Element)) return
    if (
      target.matches('input,textarea,select,[contenteditable]') ||
      (target.closest('a,button') && ['Enter', 'Space', 'NumpadEnter'].includes(event.code))
    )
      return
    const zone = modes.findIndex((row) => row.includes(event.code))
    if (zone < 0 || (!activeDemo && !['KeyQ', 'KeyP'].includes(event.code))) return
    if (zone === 15 && ['ArrowUp', 'ArrowDown'].includes(event.code)) return
    hit(zone, event.code === 'KeyQ' || event.code === 'KeyP')
  }

  let scrolling = 0,
    lastFrame = 0,
    phase = 0
  const footer = $('footer')
  const explore = $('.explore')
  const cs = actor.querySelector('.floor-shadow')
  const pet = actor.querySelector('.pet')
  const podium = actor.querySelector('.platform-blue')
  const theme = $('meta[name="theme-color"]')
  function measure() {
    demo.style.transform = 'none'
    const first = !layout
    const h = innerHeight
    // A collapsing address bar may make the last part of 100svh
    // unreachable. Match the actual travel available to the browser.
    const reachable = Math.min(second.offsetTop, Math.max(1, root.scrollHeight - h))
    layout = {
      a: geometry($('.hero-space')),
      b: geometry($('.demo-space')),
      keys: props.map((p) => geometry(p.button.parentElement)),
      start: Math.max(0, second.offsetTop - h),
      distance: reachable,
      w: root.clientWidth,
      h,
    }
    compact = layout.a.x < layout.w * 0.53
    layout.bound = layout.a.w / 740
    actor.style.width = layout.a.w + 'px'
    actor.style.height = 620 * layout.bound + 'px'
    actor.style.setProperty('--unit', layout.bound + 'px')
    if (first || quiet || h < 395) phase = position()
    renderPhase()
    if (!first && phase !== position()) drawSoon()
  }
  function position() {
    return clamp((scrollY - layout.start) / Math.max(1, layout.distance - layout.start))
  }
  function draw() {
    const { a, b, distance, start, w, h, bound } = layout
    const p = progress
    const simple = quiet || h < 395
    root.classList.toggle('static', simple)
    const onBlue = p > (simple ? 0.5 : 0.58)
    const screenY = scrollY
    const settled = simple ? p > 0.5 : p > 0.788
    root.classList.toggle('sweeping', !simple && p > 0.32 && p < 0.764)
    if (end !== onBlue) {
      end = onBlue
      root.classList.toggle('in-blue', end)
      theme.content = end ? '#103cda' : '#ffdf42'
    }
    if (activeDemo !== settled) {
      if (!settled) releaseKeys()
      activeDemo = settled
      if (activeDemo) trialLink.setAttribute('aria-current', 'location')
      else trialLink.removeAttribute('aria-current')
      player.state(quiet, activeDemo)
    }
    const t = simple ? Number(p > 0.5) : smooth(0.071, 0.91, p)
    const focus = simple ? 0 : bell(p, 0.132, 0.483, compact ? 0.82 : 0.895)
    const press = simple ? 0 : bell(p, 0.024, 0.211, 0.333)
    const spring = simple ? 0 : bell(p, 0.226, 0.38, 0.54)
    const held = simple ? 0 : bell(p, 0.14, 0.5, 0.85)
    const x = lerp(lerp(a.x, b.x, t), w * 0.5, held)
    const liftEnd = compact ? smooth(0.48, 0.83, p) : p
    const baseY = lerp(a.y - Math.min(start, screenY), b.y - Math.max(distance, screenY), liftEnd)
    const y = simple
      ? lerp(a.y, b.y, t)
      : screenY +
        lerp(baseY, h * (compact ? 0.444 : 0.461), focus) +
        (press * 0.046 - spring * 0.017) * a.w
    const width = lerp(a.w, b.w, t)
    const size = (width / 740) * (1 + focus * (compact ? -0.096 : 0.041))
    const centerX = w * 0.5
    const origin = lerp(a.x, centerX, smooth(0.118, 0.689, p))
    const originY = lerp(
      Math.min(h * 0.78, a.y - start + a.w * 0.214),
      h * 0.48,
      smooth(0.094, 0.631, p)
    )
    const radius = simple ? Number(onBlue) : smooth(0.165, 0.83, p)
    const vars = background.style
    vars.setProperty('--origin-x', origin + 'px')
    vars.setProperty('--origin-y', originY + 'px')
    vars.setProperty('--radius', radius)
    vars.setProperty('--wave1', radius * 1.053)
    vars.setProperty('--wave2', radius * 1.155)
    vars.setProperty('--ripple', simple ? 0 : bell(p, 0.198, 0.401, 0.696) * 0.86)
    const fadeStart = simple ? 0 : smooth(0.107, 0.292, p)
    const fadeEnd = simple ? 1 : smooth(0.768, 0.925, p)
    explore.style.opacity = 1 - smooth(0.015, 0.12, p)
    explore.style.visibility = p > 0.12 ? 'hidden' : ''
    intro.style.opacity = 1 - fadeStart
    demo.style.opacity = fadeEnd
    intro.style.visibility = fadeStart === 1 ? 'hidden' : ''
    demo.style.visibility = fadeEnd === 0 ? 'hidden' : ''
    footer.style.opacity = simple ? 1 : smooth(0.899, 1, p)
    footer.style.visibility = !simple && p < 0.9 ? 'hidden' : ''
    const introY = simple ? 0 : Math.max(0, screenY - start) - p * h * (compact ? 0.115 : 0.218)
    const demoY = simple ? 0 : Math.min(0, screenY - distance)
    transform(intro, 'translate3d(0,' + introY + 'px,0)')
    transform(demo, 'translate3d(0,' + demoY + 'px,0)')
    const shade = mix([145, 73, 1], [0, 6, 85], smooth(0.236, 0.436, p))
      .map(Math.round)
      .join(',')
    actor.style.setProperty('--shade', 'rgba(' + shade + ',.4)')
    actor.style.setProperty('--contact', 'rgb(' + shade + ')')
    const finish = simple ? t : smooth(0.57, 0.856, p)
    podium.style.opacity = finish
    const tilt = simple ? 0 : Math.sin(2 * Math.PI * t) * -3.25
    transform(
      actor,
      'translate3d(' + (x - 370 * size) + 'px,' + (y - 310 * size) + 'px,0) scale(' + size / bound + ')'
    )
    transform(
      machine,
      'translate3d(0,' +
        (press * 14 - focus * 20 + finish * (compact ? 6 : 17)) * bound +
        'px,0) rotate(' +
        tilt +
        'deg)'
    )
    transform(pet, 'scale(' + (1 + finish * (compact ? 0.074 : 0.099)) + ')')
    transform(
      cs,
      'translateY(' +
        (2 + press * 3 + finish * (compact ? 4 : 14)) * bound +
        'px) rotate(5deg) skewX(-27deg) scale(' +
        (1 - 0.14 * focus) +
        ')'
    )
    cs.style.opacity = 1 - 0.4 * focus
    actor.classList.add('ready')
    player.lift(simple ? 0 : bell(p, 0.218, 0.48, 0.716))
    flyKeys(layout, p, shade, t, simple, screenY)
  }

  // Use the same timing in both directions. Ease the *scene* through the
  // NAIWA arc without intercepting the wheel or changing the page height.
  function sceneAt(phase) {
    const angle = phase * 2 * Math.PI
    return phase + (0.68 * Math.sin(angle) - 0.11 * Math.sin(2 * angle)) / (2 * Math.PI)
  }
  function renderPhase() {
    progress = quiet || layout.h < 395 ? phase : sceneAt(phase)
    draw()
  }
  function drawSoon() {
    if (!scrollFrame && !scrolling) scrollFrame = requestAnimationFrame(paint)
  }
  function paint(now) {
    scrollFrame = 0
    if (scrolling) return
    const target = position()
    const dt = lastFrame ? Math.min(40, Math.max(1, now - lastFrame)) : 16
    const gap = target - phase
    const amount = Math.min(dt / 1620, Math.abs(gap) * (1 - Math.exp(-dt / 43)))
    if (quiet || document.hidden || layout.h < 395 || Math.abs(gap) < 0.0008) phase = target
    else phase += Math.sign(gap) * amount
    lastFrame = phase === target ? 0 : now
    renderPhase()
    if (phase !== target) drawSoon()
    else if (location.hash && (phase === 0 || phase === 1)) {
      const id = phase === 0 ? '#home' : '#try'
      if ((location.hash === '#home' || location.hash === '#try') && location.hash !== id)
        history.replaceState(null, '', id)
    }
  }
  function motionMode(next) {
    cancelTravel()
    if (next) releaseKeys()
    quiet = next
    root.classList.toggle('reduced', quiet)
    motion.setAttribute('aria-pressed', String(quiet))
    motion.title = quiet ? '开启动效' : '暂停动效'
    motion.setAttribute('aria-label', motion.title)
    motion.querySelector('use').setAttribute('href', quiet ? '#play' : '#pause')
    player.state(quiet, activeDemo)
    drawSoon()
  }
  function cancelTravel() {
    if (!scrolling) return
    cancelAnimationFrame(scrolling)
    scrolling = 0
    lastFrame = 0
    root.classList.remove('travelling')
    drawSoon()
  }
  function travel(dest, focusAfter) {
    cancelTravel()
    const start = scrollY
    const endPhase = Number(dest === second)
    const initialPhase = phase
    const span = Math.max(
      Math.abs(endPhase - initialPhase),
      Math.min(1, Math.abs(dest.offsetTop - start) / innerHeight)
    )
    const duration = quiet || layout.h < 395 || span < 0.018 ? 0 : Math.max(440, 2110 * span)
    const from = performance.now()
    function advance(now) {
      const f = duration ? clamp((now - from) / duration) : 1
      const angle = f * 2 * Math.PI
      const eased = f - (0.45 * Math.sin(angle) + 0.18 * Math.sin(2 * angle)) / (2 * Math.PI)
      scrollTo({ top: lerp(start, endPhase * layout.distance, eased), behavior: 'instant' })
      phase = lerp(initialPhase, endPhase, eased)
      renderPhase()
      if (f < 1) scrolling = requestAnimationFrame(advance)
      else {
        cancelTravel()
        if (focusAfter) dest.focus({ preventScroll: true })
        if (location.hash !== '#' + dest.id) history.replaceState(null, '', '#' + dest.id)
      }
    }
    root.classList.add('travelling')
    scrolling = requestAnimationFrame(advance)
  }
  for (const link of document.querySelectorAll('a[href^="#"]')) {
    link.addEventListener('click', (event) => {
      if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return
      event.preventDefault()
      if (link === trialLink && progress > 0.975) {
        props[0].button.focus({ preventScroll: true })
        hit(0)
      } else travel($(link.hash), event.detail === 0)
    })
  }
  for (const type of ['wheel', 'touchstart', 'pointerdown'])
    window.addEventListener(type, cancelTravel, { passive: true })
  window.addEventListener('keydown', (e) => {
    if (
      ['ArrowUp', 'ArrowDown', 'Space', 'Home', 'End', 'PageUp', 'PageDown', 'Escape', 'Tab'].includes(
        e.code
      )
    )
      cancelTravel()
  })
  $('.install').addEventListener('click', () => {
    releaseKeys()
    dialog.showModal()
    player.stop()
  })
  $('.close').addEventListener('click', () => dialog.close())
  dialog.addEventListener('click', (e) => {
    if (e.target === dialog) dialog.close()
  })
  function resume() {
    player.state(quiet, activeDemo)
    drawSoon()
  }
  dialog.addEventListener('close', resume)
  motion.addEventListener('click', () => motionMode(!quiet))
  reduced.addEventListener('change', (event) => motionMode(event.matches))
  window.addEventListener('keydown', keydown)
  window.addEventListener('blur', releaseKeys)
  window.addEventListener('scroll', drawSoon, { passive: true })
  window.addEventListener('resize', measure, { passive: true })
  // Explicit links land on the requested panel even if a refresh captured
  // a scroll position halfway through the previous visual transition.
  window.addEventListener('pageshow', (event) => {
    measure()
    if (event.persisted || (entryHash !== '#home' && entryHash !== '#try')) return
    const landing = entryHash === '#try' ? 1 : 0
    requestAnimationFrame(() => {
      if (scrolling) return
      scrollTo({ top: landing * layout.distance, behavior: 'instant' })
      lastFrame = 0
      phase = landing
      renderPhase()
    })
  })
  document.addEventListener('visibilitychange', resume)
  root.classList.add('active')
  measure()
  document.fonts.ready.then(measure)
  const observer = new ResizeObserver(measure)
  for (const node of [home, second, $('.demo-space'), $('.hero-space')]) observer.observe(node)
  motionMode(quiet)
  function warm() {
    player.warm()
    player.prepareLift()
  }
  if ('requestIdleCallback' in window) requestIdleCallback(warm, { timeout: 1400 })
  else setTimeout(warm, 800)
})()
