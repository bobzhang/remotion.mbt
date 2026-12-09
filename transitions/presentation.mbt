///|
/// Whether a scene is coming in or going out through a transition.
#derive(Debug, Eq)
pub(all) enum PresentationDirection {
  Entering
  Exiting
}

///|
/// What a presentation needs to draw one side of a transition.
#derive(Debug)
pub(all) struct PresentationContext {
  /// Transition progress, usually from 0 to 1.
  progress : Double
  direction : PresentationDirection
  /// Length of the transition in frames.
  duration_in_frames : Double
  /// Size of the composition (or of the enclosing sized sequence).
  width : Int32
  height : Int32
}

///|
/// The look of a transition (Remotion's `TransitionPresentation`): wraps the
/// entering or exiting scene in whatever styling animates it.
pub struct TransitionPresentation {
  priv render : (PresentationContext, @ui.Node) -> @ui.Node raise
}

///|
/// A custom presentation.
pub fn TransitionPresentation::new(
  render : (PresentationContext, @ui.Node) -> @ui.Node raise?,
) -> TransitionPresentation {
  { render: fn(p, children) raise { render(p, children) }, }
}

///|
/// Renders `children` as one side of the transition.
pub fn TransitionPresentation::apply(
  self : TransitionPresentation,
  context : PresentationContext,
  children : @ui.Node,
) -> @ui.Node raise {
  (self.render)(context, children)
}

///|
fn n(x : Double) -> String {
  @core.js_number_to_string(@core.normalize_number(x))
}

///|
fn pick(
  direction : PresentationDirection,
  enter : Array[(String, String)],
  exit : Array[(String, String)],
) -> Array[(String, String)] {
  match direction {
    Entering => enter
    Exiting => exit
  }
}

///|
/// `<AbsoluteFill style={outer}><AbsoluteFill style={inner}>…`
fn two_fills(
  outer : Array[(String, String)],
  inner : Array[(String, String)],
  children : @ui.Node,
) -> @ui.Node {
  @ui.absolute_fill(style=outer, children=[
    @ui.absolute_fill(style=inner, children=[children]),
  ])
}

///|
/// Whether a scene that fills the composition faces away from the viewer
/// after `translate` (percent of its size) then a rotation of `rotation`
/// degrees about `origin` (a fraction of its size along the same axis),
/// seen from `perspective` pixels in front of the composition's center.
///
/// Such a scene is hidden by `backface-visibility: hidden` on screen, but
/// browsers ignore that property when drawing a frame as an image (as video
/// export does), so the 3D presentations also hide it explicitly.
fn faces_away(
  p : PresentationContext,
  vertical~ : Bool,
  origin~ : Double,
  translate~ : Double,
  rotation~ : Double,
  perspective~ : Double,
) -> Bool {
  let size = (if vertical { p.height } else { p.width }).to_double()
  // From the rotation axis to the point straight in front of the viewer.
  let to_viewer = size / 2.0 - (origin + translate / 100.0) * size
  let angle = rotation * 3.141592653589793 / 180.0
  // The rotated normal: rotateY turns +z towards +x, rotateX towards -y.
  let sideways = if vertical { -@math.sin(angle) } else { @math.sin(angle) }
  to_viewer * sideways + perspective * @math.cos(angle) < 0.0
}

///|
/// The style that hides a scene facing away (see `faces_away`).
fn backface(hidden : Bool) -> Array[(String, String)] {
  if hidden {
    [("visibility", "hidden")]
  } else {
    []
  }
}

///|
/// `none()`: no visual effect; animate the scenes yourself with
/// `transition_progress`.
pub fn none(
  enter_style~ : Array[(String, String)] = [],
  exit_style~ : Array[(String, String)] = [],
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    @ui.absolute_fill(style=pick(p.direction, enter_style, exit_style), children=[
      children,
    ])
  })
}

///|
/// `fade()`: the entering scene fades in over the exiting one.
pub fn fade(
  enter_style~ : Array[(String, String)] = [],
  exit_style~ : Array[(String, String)] = [],
  should_fade_out_exiting_scene~ : Bool = false,
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    let opacity = match p.direction {
      Entering => p.progress
      Exiting =>
        if should_fade_out_exiting_scene {
          1.0 - p.progress
        } else {
          1.0
        }
    }
    @ui.absolute_fill(
      style=@ui.merge_style(
        [("opacity", n(opacity))],
        pick(p.direction, enter_style, exit_style),
      ),
      children=[children],
    )
  })
}

///|
/// Direction of `slide`, `flip` and `cube`.
#derive(Debug, Eq)
pub(all) enum SlideDirection {
  FromLeft
  FromTop
  FromRight
  FromBottom
}

///|
const EPSILON : Double = 0.01

///|
/// `slide()`: the entering scene pushes the exiting one out.
pub fn slide(
  direction~ : SlideDirection = FromLeft,
  enter_style~ : Array[(String, String)] = [],
  exit_style~ : Array[(String, String)] = [],
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    let progress = p.progress
    // Overlap the two scenes slightly to avoid a hairline gap between them.
    let corrected = if progress == 1.0 {
      progress * 100.0
    } else {
      progress * 100.0 - EPSILON
    }
    let transform = match (p.direction, direction) {
      (Exiting, FromLeft) => "translateX(\{n(corrected)}%)"
      (Exiting, FromRight) => "translateX(\{n(-progress * 100.0)}%)"
      (Exiting, FromTop) => "translateY(\{n(corrected)}%)"
      (Exiting, FromBottom) => "translateY(\{n(-progress * 100.0)}%)"
      (Entering, FromLeft) => "translateX(\{n(-100.0 + progress * 100.0)}%)"
      (Entering, FromRight) => "translateX(\{n(100.0 - corrected)}%)"
      (Entering, FromTop) => "translateY(\{n(-100.0 + progress * 100.0)}%)"
      (Entering, FromBottom) => "translateY(\{n(100.0 - corrected)}%)"
    }
    @ui.absolute_fill(
      style=@ui.merge_style(
        [
          ("width", "100%"),
          ("height", "100%"),
          ("justify-content", "center"),
          ("align-items", "center"),
          ("transform", transform),
        ],
        pick(p.direction, enter_style, exit_style),
      ),
      children=[children],
    )
  })
}

///|
/// Direction of `wipe`.
#derive(Debug, Eq)
pub(all) enum WipeDirection {
  FromLeft
  FromTopLeft
  FromTop
  FromTopRight
  FromRight
  FromBottomRight
  FromBottom
  FromBottomLeft
}

///|
fn polygon_in(
  progress : Double,
  direction : WipeDirection,
) -> Array[(Double, Double)] {
  let p = progress * 100.0
  match direction {
    FromLeft => [(0, 0), (p, 0), (p, 100), (0, 100)]
    FromTopLeft => [(0, 0), (p * 2.0, 0), (0, p * 2.0)]
    FromTop => [(0, 0), (100, 0), (100, p), (0, p)]
    FromTopRight => [(100, 0), (100.0 - p * 2.0, 0), (100, p * 2.0)]
    FromRight => [(100, 0), (100, 100), (100.0 - p, 100), (100.0 - p, 0)]
    FromBottomRight =>
      [(100, 100), (100.0 - p * 2.0, 100), (100, 100.0 - p * 2.0)]
    FromBottom => [(0, 100), (100, 100), (100, 100.0 - p), (0, 100.0 - p)]
    FromBottomLeft => [(0, 100), (0, 100.0 - p * 2.0), (p * 2.0, 100)]
  }
}

///|
fn polygon_out(
  progress : Double,
  direction : WipeDirection,
) -> Array[(Double, Double)] {
  let p = progress * 100.0
  match direction {
    FromLeft => [(100, 100), (100.0 - p, 100), (100.0 - p, 0), (100, 0)]
    FromTopLeft => [(100, 100), (100.0 - p * 2.0, 100), (100, 100.0 - p * 2.0)]
    FromTop => [(100, 100), (0, 100), (0, 100.0 - p), (100, 100.0 - p)]
    FromTopRight => [(0, 100), (p * 2.0, 100), (0, 100.0 - p * 2.0)]
    FromRight => [(0, 0), (p, 0), (p, 100), (0, 100)]
    FromBottomRight => [(0, 0), (p * 2.0, 0), (0, p * 2.0)]
    FromBottom => [(100, 0), (0, 0), (0, p), (100, p)]
    FromBottomLeft => [(100, 0), (100.0 - p * 2.0, 0), (100, p * 2.0)]
  }
}

///|
/// `wipe()`: the entering scene is revealed over the exiting one behind a
/// moving straight edge.
pub fn wipe(
  direction~ : WipeDirection = FromLeft,
  outer_enter_style~ : Array[(String, String)] = [],
  outer_exit_style~ : Array[(String, String)] = [],
  inner_enter_style~ : Array[(String, String)] = [],
  inner_exit_style~ : Array[(String, String)] = [],
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    let polygon = match p.direction {
      Entering => polygon_in(p.progress, direction)
      Exiting => polygon_out(1.0 - p.progress, direction)
    }
    let points = polygon.map(pt => "\{n(pt.0)}% \{n(pt.1)}%")
    let clip_path = "polygon(\{points.join(", ")})"
    two_fills(
      pick(p.direction, outer_enter_style, outer_exit_style),
      @ui.merge_style(
        [
          ("width", "100%"),
          ("height", "100%"),
          ("justify-content", "center"),
          ("align-items", "center"),
          ("clip-path", clip_path),
        ],
        pick(p.direction, inner_enter_style, inner_exit_style),
      ),
      children,
    )
  })
}

///|
/// `flip()`: the exiting scene turns over by 180 degrees, revealing the
/// entering one on its back.
pub fn flip(
  direction~ : SlideDirection = FromLeft,
  perspective~ : Double = 1000,
  outer_enter_style~ : Array[(String, String)] = [],
  outer_exit_style~ : Array[(String, String)] = [],
  inner_enter_style~ : Array[(String, String)] = [],
  inner_exit_style~ : Array[(String, String)] = [],
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    let towards_negative = direction is (FromRight | FromTop)
    let start_entering = if towards_negative { 180.0 } else { -180.0 }
    let end_entering = if towards_negative { -180.0 } else { 180.0 }
    let rotation = match p.direction {
      Entering => @core.interpolate(p.progress, [0, 1], [start_entering, 0])
      Exiting => @core.interpolate(p.progress, [0, 1], [0, end_entering])
    }
    let rotate = if direction is (FromTop | FromBottom) {
      "rotateX"
    } else {
      "rotateY"
    }
    two_fills(
      @ui.merge_style(
        [
          ("perspective", "\{n(perspective)}px"),
          ("transform-style", "preserve-3d"),
        ],
        pick(p.direction, outer_enter_style, outer_exit_style),
      ),
      @ui.merge_style(
        [
          ("width", "100%"),
          ("height", "100%"),
          ("transform", "\{rotate}(\{n(rotation)}deg)"),
          ("backface-visibility", "hidden"),
          ("-webkit-backface-visibility", "hidden"),
        ],
        [
          ..pick(p.direction, inner_enter_style, inner_exit_style),
          ..backface(
            faces_away(
              p,
              vertical=rotate == "rotateX",
              origin=0.5,
              translate=0,
              rotation~,
              perspective~,
            ),
          ),
        ],
      ),
      children,
    )
  })
}

///|
/// `clockWipe()`: the entering scene is revealed by a sweeping clock hand.
/// `width` and `height` are the size of the composition.
pub fn clock_wipe(
  width~ : Double,
  height~ : Double,
  outer_enter_style~ : Array[(String, String)] = [],
  outer_exit_style~ : Array[(String, String)] = [],
  inner_enter_style~ : Array[(String, String)] = [],
  inner_exit_style~ : Array[(String, String)] = [],
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    let radius = (width * width + height * height).sqrt() / 2.0
    let pie = @shapes.make_pie(radius~, progress=p.progress)
    let path = @paths.translate_path(
      pie.path,
      -(radius * 2.0 - width) / 2.0,
      -(radius * 2.0 - height) / 2.0,
    )
    let clip = match p.direction {
      Exiting => []
      Entering => [("clip-path", "path(\"\{path}\")")]
    }
    two_fills(
      pick(p.direction, outer_enter_style, outer_exit_style),
      @ui.merge_style(
        [("width", "100%"), ("height", "100%"), ..clip],
        pick(p.direction, inner_enter_style, inner_exit_style),
      ),
      children,
    )
  })
}

///|
/// `iris()`: the entering scene is revealed by a circle growing from the
/// center. `width` and `height` are the size of the composition.
pub fn iris(
  width~ : Double,
  height~ : Double,
  outer_enter_style~ : Array[(String, String)] = [],
  outer_exit_style~ : Array[(String, String)] = [],
  inner_enter_style~ : Array[(String, String)] = [],
  inner_exit_style~ : Array[(String, String)] = [],
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    let max_radius = (width * width + height * height).sqrt() / 2.0
    let radius = match p.direction {
      Entering => max_radius * p.progress
      Exiting => max_radius - max_radius * p.progress
    }
    let circle = @shapes.make_circle(radius~)
    let path = @paths.translate_path(
      circle.path,
      width / 2.0 - radius,
      height / 2.0 - radius,
    )
    let clip = match p.direction {
      Exiting => []
      Entering => [("clip-path", "path(\"\{path}\")")]
    }
    two_fills(
      pick(p.direction, outer_enter_style, outer_exit_style),
      @ui.merge_style(
        [("width", "100%"), ("height", "100%"), ..clip],
        pick(p.direction, inner_enter_style, inner_exit_style),
      ),
      children,
    )
  })
}

///|
/// `pushCut()`: a hard editorial cut with a short punch-in on both scenes
/// and a brief flash at the edit point.
pub fn push_cut(
  cut_progress~ : Double = 5.0 / 11.0,
  outgoing_scale~ : Double = 1.04,
  incoming_start_scale~ : Double = 1.04,
  incoming_end_scale~ : Double = 1.07,
  transform_origin~ : String = "50% 50%",
  flash_color~ : String = "#f5f2ed",
  flash_opacity~ : Double = 0.2,
  flash_frames~ : Double = 2,
  outer_enter_style~ : Array[(String, String)] = [],
  outer_exit_style~ : Array[(String, String)] = [],
  inner_enter_style~ : Array[(String, String)] = [],
  inner_exit_style~ : Array[(String, String)] = [],
) -> TransitionPresentation raise @core.RemotionError {
  fn finite(name : String, value : Double) raise @core.RemotionError {
    if value.is_nan() || value.is_inf() {
      raise TypeError(
        "\{name} passed to pushCut() must be finite, received \{n(value)}",
      )
    }
  }

  finite("cutProgress", cut_progress)
  if cut_progress <= 0.0 || cut_progress >= 1.0 {
    raise TypeError(
      "cutProgress passed to pushCut() must be greater than 0 and less than 1, received \{n(cut_progress)}",
    )
  }
  for
    pair in [
      ("outgoingScale", outgoing_scale),
      ("incomingStartScale", incoming_start_scale),
      ("incomingEndScale", incoming_end_scale),
    ] {
    let (name, value) = pair
    finite(name, value)
    if value <= 0.0 {
      raise TypeError(
        "\{name} passed to pushCut() must be greater than 0, received \{n(value)}",
      )
    }
  }
  finite("flashOpacity", flash_opacity)
  if flash_opacity < 0.0 || flash_opacity > 1.0 {
    raise TypeError(
      "flashOpacity passed to pushCut() must be between 0 and 1, received \{n(flash_opacity)}",
    )
  }
  finite("flashFrames", flash_frames)
  if flash_frames < 0.0 {
    raise TypeError(
      "flashFrames passed to pushCut() must be greater than or equal to 0, received \{n(flash_frames)}",
    )
  }
  TransitionPresentation::new((p, children) => {
    let entering = p.direction is Entering
    let progress = p.progress
    let outgoing = @core.interpolate(
      progress,
      [0, cut_progress],
      [0, 1],
      easing=@core.Easing::in_(@core.Easing::quad()),
      extrapolate=Clamp,
    )
    let incoming = @core.interpolate(
      progress,
      [cut_progress, 1],
      [0, 1],
      easing=@core.Easing::out(@core.Easing::quad()),
      extrapolate=Clamp,
    )
    let scale = if entering {
      @core.interpolate(incoming, [0, 1], [
        incoming_start_scale, incoming_end_scale,
      ])
    } else {
      @core.interpolate(outgoing, [0, 1], [1, outgoing_scale])
    }
    let frames = if p.duration_in_frames > 1.0 {
      p.duration_in_frames
    } else {
      1.0
    }
    let one_frame = 1.0 / frames
    let flash_tail = flash_frames / frames
    let flash = if entering {
      if flash_frames == 0.0 {
        0.0
      } else {
        @core.interpolate(
          progress,
          [cut_progress, cut_progress + flash_tail],
          [flash_opacity, 0],
          extrapolate=Clamp,
        )
      }
    } else {
      @core.interpolate(
        progress,
        [cut_progress - one_frame, cut_progress],
        [0, flash_opacity],
        extrapolate=Clamp,
      )
    }
    let outer = @ui.merge_style(
      [
        ("opacity", if entering && progress < cut_progress { "0" } else { "1" }),
        ("overflow", "hidden"),
      ],
      pick(p.direction, outer_enter_style, outer_exit_style),
    )
    let inner = @ui.merge_style(
      [
        ("transform", "scale(\{n(scale)})"),
        ("transform-origin", transform_origin),
        ("will-change", "transform"),
      ],
      pick(p.direction, inner_enter_style, inner_exit_style),
    )
    let layers = [@ui.absolute_fill(style=inner, children=[children])]
    if flash > 0.0 {
      layers.push(
        @ui.absolute_fill(style=[
          ("background-color", flash_color),
          ("opacity", n(flash)),
          ("pointer-events", "none"),
        ]),
      )
    }
    @ui.absolute_fill(style=outer, children=layers)
  })
}
