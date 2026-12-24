'use strict'

// Clips come directly from the Mac app. Each H.264 frame packs the
// premultiplied colour above its matte for consistent transparency.
function makeFilm(canvas) {
  if (location.protocol === 'file:') return null
  const gl = canvas.getContext('webgl', {
    alpha: true,
    premultipliedAlpha: true,
    antialias: false,
    depth: false,
    preserveDrawingBuffer: true,
  })
  if (!gl) return null
  const program = gl.createProgram()
  function compile(kind, source) {
    const shader = gl.createShader(kind)
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(shader))
    gl.attachShader(program, shader)
    gl.deleteShader(shader)
  }
  compile(
    gl.VERTEX_SHADER,
    'attribute vec2 point; varying vec2 pos; void main(){ gl_Position=vec4(point,0.,1.); pos=vec2(.5+point.x*.5,.25-point.y*.25); }'
  )
  compile(
    gl.FRAGMENT_SHADER,
    [
      'precision highp float;',
      'varying vec2 pos; uniform sampler2D frame;',
      'void main(){',
      'vec3 rgb=texture2D(frame,pos).rgb;',
      'float a=texture2D(frame,pos+vec2(0.,.5)).r;',
      'a = a < 0.011 ? 0. : (a > .986 ? 1. : a);',
      'gl_FragColor=vec4(min(rgb,vec3(a)),a);',
      '}',
    ].join('\n')
  )
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return null
  gl.useProgram(program)
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
  const point = gl.getAttribLocation(program, 'point')
  gl.enableVertexAttribArray(point)
  gl.vertexAttribPointer(point, 2, gl.FLOAT, false, 0, 0)
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture())
  for (const prop of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER])
    gl.texParameteri(gl.TEXTURE_2D, prop, gl.LINEAR)
  for (const prop of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T])
    gl.texParameteri(gl.TEXTURE_2D, prop, gl.CLAMP_TO_EDGE)
  return (video) => {
    if (gl.isContextLost()) throw Error('Playback interrupted')
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, video)
    gl.drawArrays(gl.TRIANGLES, 0, 3)
  }
}

function petPlayer() {
  const base = document.querySelector('#base')
  // Keep atlas geometry, frames, videos, and the resting pose on the same release.
  const revision = new URL(base.src).search
  const media = (name) => 'media/' + name + revision
  const film = document.querySelector('#film')
  const hands = document.querySelector('#hands')
  const ctx = hands.getContext('2d')
  const cache = new Map()
  const atlasCount = 12
  let paint = null
  let playback = null
  let timer = 0
  let tick = 0
  let sequence = 0
  let paused = false
  let demo = false
  let strikes = -Infinity
  let liftPose = -1,
    liftReady = false,
    prepared = false
  const liftSheet = new Image()
  function prepareLift() {
    if (prepared || paused || navigator.connection?.saveData) return
    prepared = true
    liftSheet.src = media('lift.webp')
    liftSheet
      .decode()
      .then(() => {
        liftReady = true
        if (liftPose >= 0) drawLift()
        else if (!quiet() && hands.classList.contains('off')) {
          // Prime the atlas on the hidden layer before a scroll needs it.
          ctx.drawImage(liftSheet, 0, 0, 960, 720, 0, 0, 960, 720)
        }
      })
      .catch(() => {
        prepared = false
      })
  }
  function drawLift() {
    if (!liftReady || liftPose < 0 || quiet()) return
    ctx.clearRect(0, 0, 960, 720)
    ctx.drawImage(
      liftSheet,
      (liftPose % 4) * 960,
      Math.floor(liftPose / 4) * 720,
      960,
      720,
      0,
      0,
      960,
      720
    )
    show(hands)
  }
  function lift(t) {
    const phase = paused || t <= 0 ? -1 : Math.min(15, Math.floor(t * 16))
    if (phase === liftPose) return
    if (liftPose === -1) {
      stop()
      primeDrum()
    }
    liftPose = phase
    if (phase >= 0) {
      prepareLift()
      drawLift()
    } else {
      show(base)
      idle(1900)
    }
  }
  const quiet = () => paused || document.hidden || document.querySelector('dialog[open]')
  function show(layer) {
    for (const image of [base, film, hands]) image.classList.toggle('off', image !== layer)
  }
  function stop() {
    taps.length = 0
    strikes = -Infinity
    clearPlayback()
  }
  function clearPlayback() {
    sequence++
    liftPose = -1
    clearTimeout(timer)
    cancelAnimationFrame(tick)
    if (playback) {
      const v = playback
      playback = null
      v.onended = v.onerror = v.onprogress = v.ontimeupdate = null
      if (!drumming && !demo && !quiet() && v.ended && !v.error) {
        v.currentTime = 0
        intro = v
      } else discard(v)
    }
    drumming = false
    show(base)
  }
  function discard(video) {
    video.pause()
    video.removeAttribute('src')
    video.load()
  }
  function idle(delay = 3800) {
    clearTimeout(timer)
    if (quiet() || demo || navigator.connection?.saveData) return
    timer = setTimeout(() => {
      if (quiet() || demo || liftPose >= 0) return
      if (!intro && renderer()) {
        intro = newClip('hero')
        introStarted = performance.now()
        idle(180)
        return
      }
      // Keep WebKit's in-flight range request alive. A slow first visit
      // still gets alternating native taps instead of a frozen poster.
      if (
        intro && !intro.error && intro.readyState < 3 &&
        intro.networkState === HTMLMediaElement.NETWORK_LOADING &&
        performance.now() - introStarted < 90000
      ) {
        if (quickReady()) {
          strike(waitingHand)
          waitingHand = 3 - waitingHand
        } else idle(420)
        return
      }
      play()
    }, delay)
  }
  function finish() {
    // Only the taps shown during loading need a shorter pause.
    const waiting = Boolean(intro)
    if (drumming) stop()
    else clearPlayback()
    idle(waiting ? 1050 : 3800)
  }
  // Timing alone drives the reaction. Keep no key names or text.
  const taps = []
  let drumming = false
  let readyDrum = null
  let intro = null
  let introStarted = 0
  let waitingHand = 0
  let sheet = null
  let loadingSheet = false
  const quick = new Image()
  const quickReady = () => quick.complete && quick.naturalWidth > 0
  // Both ends of the loop land on the clenched pose in the 0.6.0 performance.
  const loopStart = 46 / 60
  const loopLength = 52 / 60
  const loopEnd = loopStart + loopLength

  // Q/P contacts and a short native performance fit in one small sheet.
  // Keep it ready for the first interaction on a cold or slow connection.
  function prepareQuick() {
    if (quick.src || quiet() || navigator.connection?.saveData) return
    quick.fetchPriority = 'high'
    quick.src = media('quick.webp')
  }
  function drawCell(image, columns, i) {
    const w = image.naturalWidth / columns
    const h = (w * 3) / 4
    ctx.clearRect(0, 0, 960, 720)
    ctx.drawImage(image, (i % columns) * w, Math.floor(i / columns) * h, w, h, 0, 0, 960, 720)
    show(hands)
  }
  async function loadSheet() {
    if (sheet || loadingSheet) return
    loadingSheet = true
    const image = new Image()
    image.src = media('drum.webp')
    try {
      await image.decode()
      sheet = image
    } catch {
      // The compact animation still works. Retry the full sheet on the next interaction.
    } finally {
      loadingSheet = false
    }
  }

  function newClip(name) {
    const video = document.createElement('video')
    video.muted = true
    video.playsInline = true
    video.disablePictureInPicture = true
    video.disableRemotePlayback = true
    video.preload = 'auto'
    video.src = media(name + '.mp4')
    return video
  }

  function renderer() {
    if (paint === null) {
      try {
        paint = makeFilm(film) || false
      } catch {
        paint = false
      }
    }
    return paint
  }
  function primeDrum() {
    if (quiet() || navigator.connection?.saveData || readyDrum || loadingSheet || sheet) return
    if (renderer()) readyDrum = newClip('drum')
    else loadSheet()
  }
  function vigorous(now) {
    if (taps.length && now - taps.at(-1) > 950) taps.length = 0
    while (taps.length && (taps.length >= 12 || now - taps[0] > 5200)) taps.shift()
    taps.push(now)
    if (!drumming && taps.length === 3) primeDrum()
    return (taps.length >= 6 && now - taps.at(-6) <= 1350) || taps.length >= 12
  }
  function sustain() {
    const now = performance.now()
    return taps.length >= 3 && now - taps.at(-1) < 490 && now - taps.at(-3) < 1360
  }
  // The native drummer's middle ten strikes repeat every 870 ms. Loop
  // only this part, leaving its opening frown and release intact.
  function playSheet() {
    const current = sequence
    drumming = true
    if (!readyDrum) loadSheet()
    let start = performance.now()
    let releasing = false
    let last = -1
    function frame(now) {
      if (current !== sequence || quiet()) return
      let elapsed = now - start
      if (!releasing && elapsed >= 28 * 58) {
        if (sustain()) {
          start += 15 * 58
          elapsed -= 15 * 58
        } else releasing = true
      }
      const i = Math.floor(elapsed / 58)
      if (i >= 42) {
        finish()
        return
      }
      if (sheet && i !== last) {
        last = i
        drawCell(sheet, 7, i)
      } else if (!sheet && quickReady()) {
        // The short sheet has ten strikes over the same 870 ms loop.
        let cell = 2
        if (i >= 28) cell = i < 36 ? 14 : 15
        else if (i >= 13) cell = 4 + Math.floor((elapsed - 13 * 58) / 87)
        else if (i >= 4) cell = 3
        if (last !== -cell) {
          last = -cell
          drawCell(quick, 4, cell)
        }
      }
      tick = requestAnimationFrame(frame)
    }
    frame(start)
  }

  function play(drum = false) {
    if (liftPose >= 0 || demo !== drum || quiet()) return
    clearPlayback()
    const current = sequence
    drumming = drum
    function fallback() {
      if (current !== sequence) return
      clearPlayback()
      if (drum) playSheet()
      else strike(0)
    }
    if (!renderer()) {
      fallback()
      return
    }
    // Let a late video finish buffering for the next burst. Do not start
    // the same reaction again several seconds after the user has stopped.
    if (drum && readyDrum && !readyDrum.error && readyDrum.readyState < 3 && quickReady()) {
      playSheet()
      return
    }
    const video = drum ? readyDrum || newClip('drum') : intro || newClip('hero')
    if (drum) readyDrum = null
    else intro = null
    playback = video
    video.onended = () => {
      if (current === sequence) finish()
    }
    video.onerror = fallback
    let releasing = false
    function watchdog(delay) {
      clearTimeout(timer)
      timer = setTimeout(fallback, delay)
    }
    function frame() {
      if (video !== playback || current !== sequence || quiet()) return
      if (!video.seeking && video.readyState >= 2) {
        try {
          paint(video)
          show(film)
          if (drum && !releasing && video.currentTime >= loopEnd) {
            if (sustain() && video.currentTime < loopEnd + 0.16) {
              video.currentTime = loopStart
              watchdog(4200)
            } else releasing = true
          }
        } catch {
          fallback()
          return
        }
      }
      if ('requestVideoFrameCallback' in video) video.requestVideoFrameCallback(frame)
      else tick = requestAnimationFrame(frame)
    }
    if (video.error) {
      fallback()
      return
    }
    // WebKit may spend several seconds fetching ranges before the first
    // frame. Measure a stall, not the combined download and playing time.
    if (!drum) {
      let lastTime = 0
      video.onprogress = () => {
        if (video === playback && video.readyState < 3) watchdog(20000)
      }
      video.ontimeupdate = () => {
        if (video !== playback || video.currentTime <= lastTime) return
        lastTime = video.currentTime
        watchdog(12000)
      }
    }
    watchdog(drum ? 1150 : 20000)
    video
      .play()
      .then(() => {
        if (current === sequence) {
          watchdog(drum ? 4500 : 12000)
          frame()
        }
      })
      .catch(fallback)
  }
  function loadKey(zone) {
    if (cache.has(zone)) return cache.get(zone)
    const image = new Image()
    image.decoding = 'async'
    image.src = media('key-' + zone + '.webp')
    const loaded = image
      .decode()
      .then(() => image)
      .catch(() => {
        cache.delete(zone)
        return null
      })
    cache.set(zone, loaded)
    // Each atlas now includes the head and eyes. Keep Q and P hot and
    // bound decoded memory when a visitor tries the other keyboard zones.
    if (cache.size > 4) {
      const first = [...cache.keys()].find((key) => key !== 0 && key !== 3)
      cache.delete(first)
    }
    return loaded
  }
  async function strike(zone) {
    if (document.hidden || document.querySelector('dialog[open]')) return
    const now = performance.now()
    if (demo && !paused) {
      if (drumming && now - strikes > 1100) stop()
      const trigger = vigorous(now)
      if (drumming || trigger) {
        strikes = now
        if (!drumming) play(true)
        return
      }
    }
    clearPlayback()
    const current = sequence
    const fast = now - strikes < 195
    strikes = now
    let tapped = false
    if (!paused && quickReady() && (zone === 0 || zone === 3)) {
      timer = setTimeout(() => {
        if (current !== sequence || quiet()) return
        tapped = true
        drawCell(quick, 4, zone === 0 ? 0 : 1)
        timer = setTimeout(finish, 185)
      }, 90)
    }
    const sprite = await loadKey(zone)
    if (current !== sequence || tapped || !sprite) return
    clearTimeout(timer)
    if (!base.complete || !base.naturalWidth) {
      try {
        await base.decode()
      } catch {
        return
      }
    }
    if (current !== sequence) return
    const [x, y, w, h] = zoneFrames[zone]
    ctx.clearRect(0, 0, 960, 720)
    ctx.drawImage(base, 0, 0, 960, 720)
    const start = performance.now()
    let previous = -1
    function render(t) {
      if (sequence !== current) return
      const elapsed = Math.max(0, t - start)
      const duration = paused ? 260 : fast ? 220 : 430
      if (elapsed >= duration && previous >= 6) {
        finish()
        return
      }
      // A cold image upload can skip a few frames. Show the fingertip
      // touching the key once before the hand starts its return.
      const limit = paused || previous < 6 ? 6 : atlasCount - 1
      const i = paused ? 6 : Math.min(limit, Math.floor((atlasCount * elapsed) / duration))
      if (i !== previous) {
        previous = i
        ctx.clearRect(x, y, w, h)
        ctx.drawImage(sprite, (i % 3) * w, Math.floor(i / 3) * h, w, h, x, y, w, h)
        show(hands)
      }
      tick = requestAnimationFrame(render)
    }
    render(start)
  }
  return {
    strike,
    stop,
    lift,
    prepareLift,
    releaseKeys() {
      if (demo) stop()
    },
    warm() {
      if (!navigator.connection?.saveData) {
        loadKey(0)
        loadKey(3)
      }
    },
    state(isPaused, isDemo) {
      const changed = paused !== isPaused || demo !== isDemo
      paused = isPaused
      demo = isDemo
      if (changed || quiet()) stop()
      if (intro && (quiet() || demo)) {
        discard(intro)
        intro = null
      }
      if (!quiet()) {
        prepareQuick()
        if (demo) primeDrum()
        else if (!playback) idle(700)
      }
    },
  }
}
