///|
extern "js" fn js_now() -> Double =
  #|() => performance.now()

///|
extern "js" fn js_request_animation_frame(cb : (Double) -> Unit) -> Unit =
  #|(cb) => requestAnimationFrame(cb)

///|
extern "js" fn js_on(el : DomNode, event : String, cb : () -> Unit) -> Unit =
  #|(el, ev, cb) => el.addEventListener(ev, () => cb())

///|
extern "js" fn js_observe_resize(el : DomNode, cb : () -> Unit) -> () -> Unit =
  #|(el, cb) => {
  #|  if (typeof ResizeObserver === 'function') {
  #|    const ro = new ResizeObserver(() => cb());
  #|    ro.observe(el);
  #|    return () => ro.disconnect();
  #|  }
  #|  const h = () => cb();
  #|  window.addEventListener('resize', h);
  #|  return () => window.removeEventListener('resize', h);
  #|}

///|
extern "js" fn js_client_width(el : DomNode) -> Double =
  #|(el) => el.clientWidth

///|
extern "js" fn js_input_int(el : DomNode) -> Int32 =
  #|(el) => (Number(el.value) | 0)

///|
extern "js" fn js_set_input_value(el : DomNode, v : String) -> Unit =
  #|(el, v) => { el.value = v }

///|
extern "js" fn js_set_text(el : DomNode, v : String) -> Unit =
  #|(el, v) => { el.textContent = v }

///|
extern "js" fn js_console_error(msg : String) -> Unit =
  #|(m) => console.error(m)

///|
/// An interactive player for a composition, like `@remotion/player`.
pub struct Player {
  composition : Composition
  stage : DomNode
  renderer : DomRenderer
  mut frame : Int32
  mut playing : Bool
  mut loop_ : Bool
  playback_rate : Double
  mut anchor_time : Double
  mut anchor_frame : Int32
  priv listeners : Array[(Int32) -> Unit]
  priv mut seek_bar : DomNode?
  priv mut label : DomNode?
  priv mut button : DomNode?
  priv mut generation : Int32
  priv cleanup : Array[() -> Unit]
  priv container : DomNode
}

///|
fn format_time(frame : Int32, fps : Double) -> String {
  let secs = (frame.to_double() / fps).floor().to_int()
  let m = secs / 60
  let s = secs % 60
  let pad = if s < 10 { "0" } else { "" }
  "\{m}:\{pad}\{s}"
}

///|
/// Mounts a player into `container`. The composition is scaled to the
/// container width.
pub fn Player::mount(
  container : DomNode,
  composition : Composition,
  controls~ : Bool = true,
  loop_~ : Bool = true,
  autoplay~ : Bool = false,
  playback_rate~ : Double = 1.0,
  initial_frame~ : Int32 = 0,
) -> Player {
  js_clear(container)
  let cfg = composition.config
  let last = cfg.duration_in_frames - 1
  let initial_frame = if initial_frame < 0 {
    0
  } else if initial_frame > last {
    last
  } else {
    initial_frame
  }
  let playback_rate = if playback_rate > 0.0 { playback_rate } else { 1.0 }
  let outer = create_dom(
    h("div", attrs=[("class", "remotion-player")], style=[
      ("position", "relative"),
      ("width", "100%"),
      ("aspect-ratio", "\{cfg.width} / \{cfg.height}"),
      ("overflow", "hidden"),
      ("background", "#000"),
    ]),
    false,
  )
  js_append_child(container, outer)
  let stage = create_dom(
    h("div", style=[
      ("position", "absolute"),
      ("left", "0"),
      ("top", "0"),
      ("transform-origin", "0 0"),
    ]),
    false,
  )
  js_append_child(outer, stage)
  let player = {
    composition,
    stage,
    renderer: DomRenderer::new(stage),
    frame: initial_frame,
    playing: false,
    loop_,
    playback_rate,
    anchor_time: 0.0,
    anchor_frame: initial_frame,
    listeners: [],
    seek_bar: None,
    label: None,
    button: None,
    generation: 0,
    cleanup: [],
    container,
  }
  let rescale = fn() {
    let w = js_client_width(outer)
    if w > 0.0 {
      js_style_set(stage, "transform", "scale(\{w / cfg.width.to_double()})")
    }
  }
  rescale()
  player.cleanup.push(js_observe_resize(outer, rescale))
  if controls {
    player.build_controls(container)
  }
  player.draw()
  if autoplay {
    player.play()
  }
  player
}

///|
fn Player::build_controls(self : Player, container : DomNode) -> Unit {
  let last = self.composition.config.duration_in_frames - 1
  let bar = create_dom(
    h("div", attrs=[("class", "remotion-player-controls")], style=[
      ("display", "flex"),
      ("gap", "8px"),
      ("align-items", "center"),
      ("padding", "6px 0"),
      ("font", "13px system-ui, sans-serif"),
    ]),
    false,
  )
  let button = create_dom(
    h("button", attrs=[("type", "button")], children=[text("Play")]),
    false,
  )
  let seek = create_dom(
    h(
      "input",
      attrs=[
        ("type", "range"),
        ("min", "0"),
        ("max", last.to_string()),
        ("step", "1"),
        ("value", "0"),
      ],
      style=[("flex", "1")],
    ),
    false,
  )
  let label = create_dom(h("span", style=[("min-width", "9em")]), false)
  js_append_child(bar, button)
  js_append_child(bar, seek)
  js_append_child(bar, label)
  js_append_child(container, bar)
  js_on(button, "click", fn() { self.toggle() })
  js_on(seek, "input", fn() { self.seek_to(js_input_int(seek)) })
  self.seek_bar = Some(seek)
  self.label = Some(label)
  self.button = Some(button)
}

///|
fn Player::draw(self : Player) -> Unit {
  let node = self.composition.render_frame(self.frame) catch {
    e => {
      js_console_error("Error rendering frame \{self.frame}: \{e}")
      h(
        "pre",
        style=[
          ("color", "#ff6b6b"),
          ("background", "#1b1b1b"),
          ("padding", "16px"),
          ("margin", "0"),
          ("white-space", "pre-wrap"),
          ("font", "24px monospace"),
        ],
        children=[text("\{e}")],
      )
    }
  }
  self.renderer.render(node)
  let cfg = self.composition.config
  if self.seek_bar is Some(s) {
    js_set_input_value(s, self.frame.to_string())
  }
  if self.label is Some(l) {
    js_set_text(
      l,
      "\{format_time(self.frame, cfg.fps)} / \{format_time(cfg.duration_in_frames, cfg.fps)}  (frame \{self.frame})",
    )
  }
  if self.button is Some(b) {
    js_set_text(b, if self.playing { "Pause" } else { "Play" })
  }
  for l in self.listeners {
    l(self.frame)
  }
}

///|
/// The frame currently shown.
pub fn Player::current_frame(self : Player) -> Int32 {
  self.frame
}

///|
/// Whether the player is playing.
pub fn Player::is_playing(self : Player) -> Bool {
  self.playing
}

///|
/// Registers a callback fired every time a frame is drawn.
pub fn Player::on_frame(self : Player, f : (Int32) -> Unit) -> Unit {
  self.listeners.push(f)
}

///|
/// Jumps to `frame` (clamped to the composition).
pub fn Player::seek_to(self : Player, frame : Int32) -> Unit {
  let last = self.composition.config.duration_in_frames - 1
  self.frame = if frame < 0 { 0 } else if frame > last { last } else { frame }
  self.anchor_time = js_now()
  self.anchor_frame = self.frame
  self.draw()
}

///|
fn Player::tick(self : Player, generation : Int32, now : Double) -> Unit {
  // A pause (or a newer play) invalidates this animation-frame loop.
  if !self.playing || generation != self.generation {
    return
  }
  let cfg = self.composition.config
  // The rAF timestamp may precede the performance.now() anchor.
  let elapsed = (now - self.anchor_time) / 1000.0
  let elapsed = if elapsed > 0.0 { elapsed } else { 0.0 }
  let advanced = self.anchor_frame +
    (elapsed * cfg.fps * self.playback_rate).floor().to_int()
  let f = if advanced < cfg.duration_in_frames {
    advanced
  } else if self.loop_ {
    // Modulo on the original anchor: no drift across iterations.
    advanced % cfg.duration_in_frames
  } else {
    self.playing = false
    cfg.duration_in_frames - 1
  }
  if f != self.frame || !self.playing {
    self.frame = f
    self.draw()
  }
  if self.playing {
    js_request_animation_frame(fn(t) { self.tick(generation, t) })
  }
}

///|
/// Starts playback from the current frame.
pub fn Player::play(self : Player) -> Unit {
  if self.playing {
    return
  }
  if self.frame >= self.composition.config.duration_in_frames - 1 {
    self.frame = 0
  }
  self.playing = true
  self.generation += 1
  self.anchor_time = js_now()
  self.anchor_frame = self.frame
  self.draw()
  let generation = self.generation
  js_request_animation_frame(fn(t) { self.tick(generation, t) })
}

///|
/// Pauses playback.
pub fn Player::pause(self : Player) -> Unit {
  if !self.playing {
    return
  }
  self.playing = false
  self.generation += 1
  self.draw()
}

///|
/// Toggles between playing and paused.
pub fn Player::toggle(self : Player) -> Unit {
  if self.playing {
    self.pause()
  } else {
    self.play()
  }
}

///|
/// Stops playback, disconnects observers and empties the container.
pub fn Player::destroy(self : Player) -> Unit {
  self.playing = false
  self.generation += 1
  for f in self.cleanup {
    f()
  }
  self.cleanup.clear()
  self.listeners.clear()
  js_clear(self.container)
}

///|
/// Enables or disables looping at the end of the composition.
pub fn Player::set_loop(self : Player, loop_ : Bool) -> Unit {
  self.loop_ = loop_
}
