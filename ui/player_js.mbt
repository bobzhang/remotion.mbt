///|
extern "js" fn js_now() -> Double =
  #|() => performance.now()

///|
extern "js" fn js_request_animation_frame(cb : (Double) -> Unit) -> Unit =
  #|(cb) => requestAnimationFrame(cb)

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
extern "js" fn js_input_value(el : DomNode) -> String =
  #|(el) => el.value

///|
extern "js" fn js_set_input_value(el : DomNode, v : String) -> Unit =
  #|(el, v) => { el.value = v }

///|
/// Keeps the `<audio>` and `<video>` elements made by `audio` and `video` in
/// step with the player: playing from where the frame says, at its speed
/// and volume, or paused (a paused video shows the frame's picture).
/// Elements that left the tree since the last call are paused, since a
/// detached element keeps playing.
extern "js" fn js_sync_media(
  stage : DomNode,
  playing : Bool,
  fps : Double,
  rate : Double,
) -> Unit =
  #|(stage, playing, fps, rate) => {
  #|  const current = [...stage.querySelectorAll('[data-remotion-media]')];
  #|  for (const el of stage.__remotionMedia ?? []) {
  #|    if (!current.includes(el)) el.pause();
  #|  }
  #|  stage.__remotionMedia = current;
  #|  for (const el of current) {
  #|    const isVideo = el.tagName === 'VIDEO';
  #|    const num = (name, fallback) => el.hasAttribute(name) ? Number(el.getAttribute(name)) : fallback;
  #|    const trimBefore = num('data-trim-before', 0) / fps;
  #|    const trimAfter = num('data-trim-after', Infinity) / fps;
  #|    const end = Math.min(trimAfter, Number.isFinite(el.duration) ? el.duration : Infinity);
  #|    let target = num('data-media-frame', 0) / fps;
  #|    if (el.hasAttribute('data-loop') && Number.isFinite(end) && end > trimBefore && target >= end) {
  #|      target = trimBefore + (target - trimBefore) % (end - trimBefore);
  #|    }
  #|    el.muted = el.hasAttribute('muted');
  #|    // A loop of the whole file can loop natively, without a gap.
  #|    el.loop = el.hasAttribute('data-loop') && trimBefore === 0 && trimAfter === Infinity;
  #|    el.volume = Math.min(1, num('data-volume', 1));
  #|    const speed = Math.min(16, Math.max(0.0625, num('data-playback-rate', 1) * rate));
  #|    if (el.playbackRate !== speed) el.playbackRate = speed;
  #|    if (target >= end) {
  #|      // An ended video keeps showing its last frame.
  #|      el.pause();
  #|      if (isVideo && Number.isFinite(end) && Math.abs(el.currentTime - end) > 0.05) el.currentTime = Math.max(0, end - 0.001);
  #|      continue;
  #|    }
  #|    if (!playing) {
  #|      el.pause();
  #|      if (isVideo && Math.abs(el.currentTime - target) > 0.001) el.currentTime = target;
  #|      continue;
  #|    }
  #|    // Seek only when it has drifted: seeking interrupts the sound.
  #|    if (Math.abs(el.currentTime - target) > (isVideo ? 0.15 : 0.25)) el.currentTime = target;
  #|    if (el.paused) el.play().catch(() => {});
  #|  }
  #|}

///|
/// An interactive player for a composition, like `@remotion/player`.
pub struct Player {
  composition : Composition
  stage : DomNode
  renderer : DomRenderer[DomNode]
  mut frame : Int32
  mut playing : Bool
  mut loop_ : Bool
  playback_rate : Double
  mut anchor_time : Double
  mut anchor_frame : Int32
  priv listeners : Array[(Int32) -> Unit]
  priv mut controls : DomRenderer[DomNode]?
  priv mut seek_bar : DomNode?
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
  remove_all_children(container)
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
  let outer : DomNode = create_host(
    h("div", attrs=[("class", "remotion-player")], style=[
      ("position", "relative"),
      ("width", "100%"),
      ("aspect-ratio", "\{cfg.width} / \{cfg.height}"),
      ("overflow", "hidden"),
      ("background", "#000"),
    ]),
    false,
  )
  HostNode::append_child(container, outer)
  let stage_style = [
    ("position", "absolute"),
    ("left", "0"),
    ("top", "0"),
    ("transform-origin", "0 0"),
  ]
  let stage : DomNode = create_host(h("div", style=stage_style), false)
  HostNode::append_child(outer, stage)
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
    controls: None,
    seek_bar: None,
    generation: 0,
    cleanup: [],
    container,
  }
  let rescale = fn() {
    let w = js_client_width(outer)
    if w > 0.0 {
      HostNode::set_attribute(
        stage,
        "style",
        style_to_string(
          [..stage_style, ("transform", "scale(\{w / cfg.width.to_double()})")],
        ),
      )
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
  let bar : DomNode = create_host(
    h("div", attrs=[("class", "remotion-player-controls")], style=[
      ("display", "flex"),
      ("gap", "8px"),
      ("align-items", "center"),
      ("padding", "6px 0"),
      ("font", "13px system-ui, sans-serif"),
    ]),
    false,
  )
  HostNode::append_child(container, bar)
  let controls = DomRenderer::new(bar)
  controls.render(self.controls_view())
  let button = HostNode::child_at(bar, 0)
  let seek = HostNode::child_at(bar, 1)
  button.on("click", () => self.toggle())
  seek.on("input", () => {
    let frame = @core.js_number_of_string(js_input_value(seek))
    self.seek_to(@core.to_int32(frame))
  })
  self.controls = Some(controls)
  self.seek_bar = Some(seek)
}

///|
/// The play button, seek bar and time label.
fn Player::controls_view(self : Player) -> Node {
  let cfg = self.composition.config
  let time = "\{format_time(self.frame, cfg.fps)} / \{format_time(cfg.duration_in_frames, cfg.fps)}  (frame \{self.frame})"
  fragment([
    h("button", attrs=[("type", "button")], children=[
      text(if self.playing { "Pause" } else { "Play" }),
    ]),
    h(
      "input",
      attrs=[
        ("type", "range"),
        ("min", "0"),
        ("max", (cfg.duration_in_frames - 1).to_string()),
        ("step", "1"),
      ],
      style=[("flex", "1")],
    ),
    h("span", style=[("min-width", "9em")], children=[text(time)]),
  ])
}

///|
fn Player::draw(self : Player) -> Unit {
  let node = self.composition.render_frame(self.frame) catch {
    e => {
      println("Error rendering frame \{self.frame}: \{e}")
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
  js_sync_media(
    self.stage,
    self.playing,
    self.composition.config.fps,
    self.playback_rate,
  )
  if self.controls is Some(controls) {
    controls.render(self.controls_view())
  }
  if self.seek_bar is Some(seek) {
    // The `value` property, not the attribute: it moves the thumb even
    // after the user has dragged it.
    js_set_input_value(seek, self.frame.to_string())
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
  js_sync_media(self.stage, false, 1.0, 1.0)
  for f in self.cleanup {
    f()
  }
  self.cleanup.clear()
  self.listeners.clear()
  remove_all_children(self.container)
}

///|
/// Enables or disables looping at the end of the composition.
pub fn Player::set_loop(self : Player, loop_ : Bool) -> Unit {
  self.loop_ = loop_
}
