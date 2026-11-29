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
; The cycles are UNROLLED on purpose: grblHAL O-word loops (o.. repeat/endrepeat) run only when
; the firmware executes a file from its own filesystem, not when a sender STREAMS the lines - a
; streamed 'o1 repeat' returns error:80 (FlowControlNotExecutingMacro). Verified on the board
; 2026-11-28. Plain G0 lines stream fine, so the loop is written out as 8 identical blocks.
;
; Requires the board homed (H:1,7) so soft limits bound the moves. Rapids (G0) run at the max
; rates above. Re-send the file for a longer soak. Ctrl-X / reset stops it at any time.

G21 G90                 ; mm, absolute

; --- cycle 1 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10
; --- cycle 2 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10
; --- cycle 3 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10
; --- cycle 4 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10
; --- cycle 5 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10
; --- cycle 6 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10
; --- cycle 7 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10
; --- cycle 8 ---
G0 X-990 Y-990
G0 X-10 Y-10
G0 X-990
G0 X-10
G0 Y-990
G0 Y-10
G0 Z-390
G0 Z-10

G0 X0 Y0 Z0             ; back to home corner
M2
