// SPDX-License-Identifier: MIT
// Ported from @remotion/transitions' cube presentation.
// See LICENSE.cube.md in this directory for attribution and license terms.

///|
/// `cube()`: the two scenes rotate as faces of a 3D cube.
pub fn cube(
  direction~ : SlideDirection,
  perspective~ : Double = 1000,
) -> TransitionPresentation {
  TransitionPresentation::new((p, children) => {
    let towards_negative = direction is (FromRight | FromTop)
    let start_rotation = if towards_negative { 90.0 } else { -90.0 }
    let end_rotation = if towards_negative { -90.0 } else { 90.0 }
    let from_far_side = direction is (FromRight | FromBottom)
    let start_entering = if from_far_side { 100.0 } else { -100.0 }
    let start_exiting = if from_far_side { -100.0 } else { 100.0 }
    let origin_entering = match direction {
      FromLeft => "right"
      FromBottom => "top"
      FromTop => "bottom"
      FromRight => "left"
    }
    let origin_exiting = match direction {
      FromLeft => "left"
      FromBottom => "bottom"
      FromTop => "top"
      FromRight => "right"
    }
    let (rotation, origin, translate) = match p.direction {
      Entering =>
        (
          @core.interpolate(p.progress, [0, 1], [start_rotation, 0]),
          origin_entering,
          @core.interpolate(p.progress, [0, 1], [start_entering, 0]),
        )
      Exiting =>
        (
          @core.interpolate(p.progress, [0, 1], [0, end_rotation]),
          origin_exiting,
          @core.interpolate(p.progress, [0, 1], [0, start_exiting]),
        )
    }
    let vertical = direction is (FromTop | FromBottom)
    let translate_property = if vertical { "translateY" } else { "translateX" }
    let rotate_property = if vertical { "rotateX" } else { "rotateY" }
    two_fills(
      [
        ("perspective", "\{n(perspective)}px"),
        ("transform-style", "preserve-3d"),
      ],
      [
        ("width", "100%"),
        ("height", "100%"),
        ("transform-origin", origin),
        (
          "transform",
          "\{translate_property}(\{n(translate)}%) \{rotate_property}(\{n(rotation)}deg)",
        ),
        ("backface-visibility", "hidden"),
        ("-webkit-backface-visibility", "hidden"),
        ..backface(
          faces_away(
            p,
            vertical~,
            origin=if origin is ("right" | "bottom") { 1 } else { 0 },
            translate~,
            rotation~,
            perspective~,
          ),
        ),
      ],
      children,
    )
  })
}
