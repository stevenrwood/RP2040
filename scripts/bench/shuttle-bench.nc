; shuttle-bench.nc - bench drive-exerciser for the RP23U5XBB (bare steppers, shafts in air).
;
; Purpose: run the drives hard at the configured rapids ($110=16510, $111=16510, $112=4570
; mm/min) and accelerations ($120/$121=500, $122=300 mm/sec^2) and watch the drive current
; and for any faults. This is NOT the machine's production shuttle-cycle.nc (that lives in the
; CNCBuild repo and references real work coordinates); it is a throwaway stress loop that stays
; inside the current soft-limit envelope (home 0,0,0; 0..-1000 X/Y, 0..-400 Z).
;
; Y is GANGED: every Y move drives both the Y motor and Y2 on the M3 output together. There is
; no A axis (N_AXIS=3), so unlike the old shuttle there are no A words.
;
; Requires the board homed (H:1,7) so soft limits bound the moves. Rapids (G0) run at the max
; rates above. 10 cycles; re-run for a longer soak. Ctrl-X / reset stops it at any time.

G21 G90                 ; mm, absolute

o1 repeat [10]
  G0 X-990 Y-990        ; diagonal out - both X and Y (and ganged Y2) at speed together
  G0 X-10 Y-10          ; diagonal back
  G0 X-990              ; X alone, full sweep
  G0 X-10
  G0 Y-990              ; Y alone (drives Y + Y2) full sweep
  G0 Y-10
  G0 Z-390             ; Z down, full sweep
  G0 Z-10
o1 endrepeat

G0 X0 Y0 Z0             ; back to home corner
M2
