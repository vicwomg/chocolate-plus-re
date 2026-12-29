// FootCtrlPlus: switch combos on/off at run time (pi32v2).
//
// Stock 5 ms switch poll 0x1e11cf2: per switch a byte pair [counter, state] at 0x193a0+0x1ee (A),
// +0x1f0 (B), +0x1f2 (C), +0x1f4 (D); state 0 idle, 0x64 pending, 1 pressed, 2 long, 4/5 used by a combo.
// Before the per-switch loop (0x1e11fe0) the stock code checks four combos:
//   A+B both pending        -> handler(4, 0)  virtual switch E (mode 3: bank down)
//   C+D both pending        -> handler(5, 0)  virtual switch F (mode 3: bank up)
//   A+D both held 1000 ticks (5 s) -> h[0x193a0+0x4e] = 1000 -> 20 ms timer 0x1e129fe: factory reset (usrdata)
//   B+C both held  400 ticks (2 s) -> h[0x193a0+0x4c] =  400 -> 20 ms timer 0x1e12a30: Bluetooth off/on
// That code (0x1e11f34..0x1e11fe0 and its overflow 0x1e121dc..0x1e12230) is rewritten here with the same
// behaviour, only shorter (r4-relative loads instead of r14 + 16-bit offsets), plus a check of the flag:
//
//   flag = settings byte 0x5c60 (RAM 0x13490 + 0x5c60 = 0x190f0). Never used by the stock firmware (between the
//   per-mode bank slots 0x5c5f and 0x5c61), outside the 0x5c5e bytes CubeSuite reads/writes, saved with the
//   rest of the settings (0x5c64 bytes) and zeroed by a factory reset.
//     0        = combos on (stock behaviour, pending window F)
//     not 0    = combos off: no E/F, no A+D reset, no B+C Bluetooth toggle, and a debounced press fires at once
//                (no pending window): ~15 ms instead of ~45 ms.
//   Toggle on the pedal: hold D while powering on until the greeting ends; it shows cOF (combos off) or cOn and
//   saves the setting 5 s later (same save request as a Bluetooth write).
//   Set it with the Sinco protocol: cmd 0x22 (write), type 4 (DEV), addr 0x5c60, 1 byte. A DEV write is a
//   memcpy into 0x13490 and schedules the settings save 5 s later (h[0x193a0+0x52] = 250 x 20 ms).

    .section .combo,"ax"         // 0x1e11f34, up to 0x1e11fe0. Entry: r2 = state A, r9 = mode handler.
    .globl combo                 // Before the loop r5, r7, r10-r13 are free (the loop sets them).
combo:
    r0 = 0x190f0
    r0 = b[r0+0x0] (u)
    if (r0 != 0x0) goto loop     // combos off
    r4 = r14 + 0x1ee             // +1 A, +3 B, +5 C, +7 D state
    r0 = r4 + 0x1                // A+B pending -> E
    r1 = r4 + 0x3
    r2 = 0x4
    call pair_pend
    r0 = r4 + 0x5                // C+D pending -> F
    r1 = r4 + 0x7
    r2 = 0x5
    call pair_pend
    r0 = r4 + 0x1                // A+D held 5 s -> factory reset (20 ms timer)
    r1 = r4 + 0x7
    r2 = r14 + 0x4e
    r3 = 0x3e8
    call pair_hold
    r0 = r4 + 0x3                // B+C held 2 s -> Bluetooth off/on (20 ms timer)
    r1 = r4 + 0x5
    r2 = r14 + 0x4c
    r3 = 0x190
    call pair_hold
    goto loop

pend:                            // debounce done (state 0 -> pending): r5 = this switch's [counter, state]
    r0 = 0x190f0
    r0 = b[r0+0x0] (u)
    if (r0 != 0x0) goto press_now  // combos off: press event now (state 1, handler(i, 1))
    b[r5+0x1] = r12              // stock: state = 0x64 (pending)
    goto clr_cnt

    .section .combo2,"ax"        // freed stock overflow block 0x1e121dc..0x1e12230
pair_pend:                       // r0/r1 = state of X/Y, r2 = key: both pending -> both 4, handler(key, 0)
    r5 = b[r0+0x0] (u)
    if (r5 != 0x64) goto P_ret
    r5 = b[r1+0x0] (u)
    if (r5 != 0x64) goto P_ret
    r5 = 0x4
    b[r1+0x0] = r5
    b[r0+0x0] = r5
    r0 = r2
    r1 = 0x0
    goto r9                      // tail call: the handler returns to combo
P_ret:
    rts

pair_hold:                       // r0/r1 = state of X/Y, r2 = hold counter (u16), r3 = limit
    r5 = b[r0+0x0] (u)           // both pressed (1): counter = 0, both 4
    r7 = b[r1+0x0] (u)           // both 4: count up to the limit, then both 5 (the 20 ms timer acts on it)
    if (r5 != 0x1) goto H4
    if (r7 != 0x1) goto H4
    r5 = 0x0
    h[r2+0x0] = r5
    r5 = 0x4
H_set:
    b[r1+0x0] = r5
    b[r0+0x0] = r5
    rts
H4:
    if (r5 != 0x4) goto H_ret
    if (r7 != 0x4) goto H_ret
    r5 = h[r2+0x0] (u)
    if (r5 >= r3) goto H5
    r5 += 0x1
    h[r2+0x0] = r5
H5:
    if (r5 != r3) goto H_ret
    r5 = 0x5
    goto H_set
H_ret:
    rts

    .section .pend_site,"ax"     // 0x1e12038, 6 bytes (stock: b[r5+0x1] = r12; goto 0x1e12060)
    goto pend
    nop

    .section .greet_end,"ax"     // 0x1e00444 in cave D (142: r0 = b[r6+0x1]; {rets, r6-r4} = [sp++]; goto orig_call)
    goto boot_toggle
    nop
    nop

    .section .combo,"ax"         // (continued) greeting end, still in greet's frame: r5 = 60 ticks, r6 = 0x13490
boot_toggle:                     // D held -> flip the flag, request a save, show cOF / cOn
    r4 = 0x19594                 // 0x193a0 + 0x1f4: D [counter, state]
    r0 = b[r4+0x1] (u)           // D state (0 = released)
    if (r0 == 0x0) goto T_end
    r1 = 0x190f0
    r0 = b[r1+0x0] (u)
    r3 = 0x1                     // was on -> off
    r2 = 0x46                    // 'F'
    if (r0 == 0x0) goto T_set
    r3 = 0x0                     // was off -> on
    r2 = 0x6e                    // 'n'
T_set:
    b[r1+0x0] = r3
    r3 = 0xfa                    // save in 250 x 20 ms (as a DEV write does)
    h[r4+-0x1a2] = r3            // 0x193a0 + 0x52 = 0x193f2
    r0 = 0x63                    // 'c'
    r1 = 0x4f                    // 'O'
    call show
    r0 = b[r6+0x0] (u)           // advanced custom mode: back to the bank screen
    if (r0 != 0x3) goto T_end
    call bank_now
T_end:
    r0 = b[r6+0x1] (u)           // greet's original end
    {rets, r6-r4} = [sp++]
    goto orig_call
