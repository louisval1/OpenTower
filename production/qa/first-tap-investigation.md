# First tap after input-mode flip: investigation (QA-PLAYTEST4 bug 2)

Outcome: cause not proven in code within the bounded look; no fix committed.

## Checked (no defect found)
- `src/input/input_mode_service.gd`: `notify_event` only records the mode and emits `input_mode_changed`;
  it never returns or consumes the event. Emulated mouse is ignored for mode detection.
- `src/tower/camera_rig.gd` `_input`: calls `input_mode.notify_event(event)` then
  `touch_router.handle_event(...)`; neither calls `set_input_as_handled`, so the event still reaches the GUI.
- `RichTextLabel` report (`hud.gd` ~1688): `mouse_filter = STOP`, `meta_clicked` -> `_on_report_meta`; no hover needed in the code.

## Likely cause (hypotheses, unverified)
1. Mode flip runs in `_input` BEFORE GUI dispatch. `Hud.set_touch_mode` (hud.gd:382) re-sizes buttons, calls
   `_fit_top_bar`, `_layout_touch`, `_layout_tray/_rail/_attention`. If the tower report's position or the label's
   layout moves between press and release, the release lands off the link. Check whether `_report` (PRESET_CENTER_TOP,
   offset_top 52) shifts when the top bar height changes (`_top_bar_height`).
2. `_refresh_sim` (hud.gd:1319) calls `_refresh_report` every refresh, which assigns `_report_label.text`. Re-parsing
   the text mid-click can drop the press state that `meta_clicked` relies on. Fix candidate: skip the assignment when
   the BBCode string is unchanged (cache last text) and keep scroll/press state.

## Not done
A headless probe of RichTextLabel press/release was started but hung (await in `_init` of a SceneTree script);
no reproducing test was written. Next step: unit test that sets identical text during a press and asserts
meta_clicked, plus a layout-shift check around `set_touch_mode` with the report open.
