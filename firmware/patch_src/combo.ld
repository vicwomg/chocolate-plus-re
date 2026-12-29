SECTIONS {
  .combo     0x1e11f34 : { *(.combo) }
  .pend_site 0x1e12038 : { *(.pend_site) }
  .combo2    0x1e121dc : { *(.combo2) }
  .greet_end 0x1e00444 : { *(.greet_end) }
}
loop      = 0x1e11fe0;   /* per-switch loop setup */
press_now = 0x1e12094;   /* state = 1, counter = 0, handler(i, 1) */
clr_cnt   = 0x1e12060;   /* counter = 0, next switch */
show      = 0x1e260a0;   /* greet.s cave C: disp3(r0, r1, r2), sleep r5 ticks */
bank_now  = 0x1e1337c;   /* greet.s: mode 3 bank/switch screen */
orig_call = 0x1e1286a;   /* greet's original tail call */
