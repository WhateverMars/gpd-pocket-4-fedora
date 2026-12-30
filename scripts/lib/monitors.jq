# connector -> its current mode {id, w, h}
def current_modes:
  .data[1] | map({
    key: .[0][0],
    value: (.[1][] | select(.[6]["is-current"].data) | {id: .[0], w: .[1], h: .[2]})
  }) | from_entries;

# size in layout pixels: divide by scale, swap axes if rotated sideways
# (in physical layout mode, 2, the layout is unscaled, so callers pass scale 1)
def logical_size($mode; $scale; $transform):
  if $transform % 2 == 1
  then {w: ($mode.h / $scale | round), h: ($mode.w / $scale | round)}
  else {w: ($mode.w / $scale | round), h: ($mode.h / $scale | round)}
  end;

# connector name of the built-in panel
def builtin_conn:
  .data[1][] | select(.[2]["is-builtin"].data) | .[0][0];

# readable model of the current layout
def layout($layout_mode):
  current_modes as $modes
  | .data[2] | map(
      (.[5] | map(.[0])) as $conns
      | {conn: $conns[0], x: .[0], y: .[1], scale: .[2], transform: .[3],
         primary: .[4], mode: $modes[$conns[0]],
         monitors: ($conns | map({conn: ., mode: $modes[.]}))}
      + logical_size($modes[$conns[0]]; (if $layout_mode == 2 then 1 else .[2] end); .[3])
    );

# flatten layout into busctl's argument list for ApplyMonitorsConfig
def to_args($serial; $method; $layout_mode):
  [$serial, $method, length]
  + (map(
      [.x, .y, .scale, .transform, .primary, (.monitors | length)]
      + (.monitors | map([.conn, .mode.id, 0]) | add)
    ) | add)
  + [1, "layout-mode", "u", $layout_mode]
  | .[];

# --- main: rotate the built-in panel to $target, make room for neighbours ---
.data[0] as $serial
| .data[3]["layout-mode"].data as $layout_mode
| builtin_conn as $b
| layout($layout_mode) as $layout
| ($layout[] | select(.conn == $b)) as $old       # panel not active → no output
| select($old.transform != $target)               # already correct → no output
| logical_size($old.mode; (if $layout_mode == 2 then 1 else $old.scale end); $target) as $new
| ($new.w - $old.w) as $dw
| ($new.h - $old.h) as $dh
| $layout | map(
    if .conn == $b then
      . + {transform: $target} + $new
    else
      (if .x >= $old.x + $old.w then .x += $dw else . end)
      | (if .y >= $old.y + $old.h then .y += $dh else . end)
    end
  )
# 1 = temporary to apply immediately without confirmation dialog.
| to_args($serial; 1; $layout_mode)
