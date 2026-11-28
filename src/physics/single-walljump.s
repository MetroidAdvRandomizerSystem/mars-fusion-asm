; Changes the behaviour of Single Wall Jumping, so that collecting Screw Attack does not trigger it anymore.

; In SamusSetSpinningPose, hijack setting of the Screw Attack Pose.
; The address can be reached either because we were in the Wall Jump pose or the Space Jump pose previously.
.org 080061D0h
    bl     @SetScrewWJFlag

.codeautoregion
.align 2
.func @SetScrewWJFlag
    ; If the pose was WallJumping (16h) and we have Screw Attack, set RAM flag
    ; r1 has SamusUpgrades_SuitUpgrades loaded, r3 has SamusState loaded
    ; r0 and r2 are free to use.
    ldrb    r0, [r3, SamusState_Pose]
    cmp     r0, #SamusPose_WallJumping
    bne     @@return
    ; We're walljumping, but don't set if Space Jump is active
    mov     r0, 1 << SuitUpgrade_SpaceJump
    and     r0, r1
    cmp     r0, #0
    bne     @@return
    ; We're walljumping, have Screw and don't have Space Jump, so set flag.
    mov     r0, #1
    ldr     r2, =ScrewAttackWJFlag
    strb    r0, [r2]
@@return:
    ; Set Pose to Screw and return
    mov     r0, #SamusPose_ScrewAttacking
    strb    r0, [r3, SamusState_Pose]
    bl      0800623Ch ; Jump to return of original function
    .pool
.endfunc
.endautoregion

; In SamusSpinning, hijack the Velocity Code.
.org 080072D4h
    ; Hijack when the player changed directions
    bl      @PreventDirectionChangeDuringScrewWJ

.org 0800733Ch
.area 06h, 0
    ; Hijack when the player didn't change directions.
    bl      @UseIncreasedVelocityDuringScrewWJ
.endarea

.codeautoregion
.align 2
.func @PreventDirectionChangeDuringScrewWJ
    ; If the ScrewWJ flag is set, do not allow change of directions until Vertical Velocity is <= 0
    ; r6 contains SamusState.
    ; r3 contains the opposite moving direction.
    ; When leaving, r3 has to contain a direction, and r1 the last walljump direction
    ; r0 is free to use

    ; If pose isn't screw attack, allow direction change, and turn flag off if it was on
    ldrb    r0, [r6, SamusState_Pose]
    cmp     r0, #SamusPose_ScrewAttacking
    bne     @@unsetScrewWJFlag
    ; Check Flag
    ldr     r1, =ScrewAttackWJFlag
    ldrb    r1, [r1]
    cmp     r1, #1
    bne     @@allow_direction_change
    mov     r0, SamusState_VelocityY
    ldrsh   r0, [r6, r0]
    cmp     r0, #0h
    bgt     @@prevent_direction_change
@@unsetScrewWJFlag:
    ; Turn ScrewWJ flag off
    mov     r0, #0
    ldr     r1, =ScrewAttackWJFlag
    strb    r0, [r1]
@@allow_direction_change:
    ; Vanilla functionality
    mov     r0, #0
    strh    r3, [r6, SamusState_Direction]
    strh    r0, [r6, SamusState_VelocityX]
    b       @@return
@@prevent_direction_change:
    ldrh    r3, [r6, SamusState_Direction]
@@return:
    ldrh    r1, [r6, SamusState_WallJumpDirection]
    bl      080072DCh ; Return to original code flow
    .pool
.endfunc

.func @UseIncreasedVelocityDuringScrewWJ
    ; When returning, r1 contains the X acceleration cap
    ; r0 contains the current X acceleration and needs to be kept intact when returning
    ; r2 and r3 are free to use
    ; Turn ScrewWJ flag off if Y Velocity <= 0 and A button is not down
    ldr     r2, =SamusState
    mov     r3, SamusState_VelocityY
    ldrsh   r3, [r2, r3]
    cmp     r3, #0h
    bgt     @@checkIfScrewWJ
    ; Y velocity is <= 0, so check A-button next
    ldr     r3, =HeldInput
    mov     r1, 1 << Button_A
    ldrh    r3, [r3]
    and     r3, r1
    bne     @@checkIfScrewWJ
    ; A button is not held either, so clear flag
    mov     r3, #0
    ldr     r2, =ScrewAttackWJFlag
    strb    r3, [r2]
@@checkIfScrewWJ:
    ; Check current status of the flag. If it's set, allow increased max velocity
    ldr     r3, =ScrewAttackWJFlag
    ldrb    r3, [r3]
    cmp     r3, #1
    bne     @@default
    mov     r1, #40h    ; TODO: from where is this number coming from?
    b       @@return
@@default:
    ; Vanilla functionality
    ldr     r1, =SamusPhysics
    mov     r2, SamusPhysics_MidairXVelocityCap
    ldrsh   r1, [r1, r2]
@@return:
    bl      08007342h ; Return to original code flow
    .pool
.endfunc
.endautoregion

; In SamusUpdate, hijack right before the return. If the pose isn't Screw Attack, clear the flag
.org 0800657Ch
    bl      @ClearScrewWJFlagIfNecessary

.codeautoregion
.align 2
.func @ClearScrewWJFlagIfNecessary
    ; Not sure if pushing these two is necessary, but too lazy to check, so doing it for safety.
    push    { r0, r2 }
    ; If pose isn't screw attack, turn flag off
    ldr     r2, =SamusState
    ldrb    r0, [r2, SamusState_Pose]
    cmp     r0, #SamusPose_ScrewAttacking
    beq     @@return
    ; Turn ScrewWJ flag off
    mov     r0, #0
    ldr     r2, =ScrewAttackWJFlag
    strb    r0, [r2]
@@return:
    pop     { r0, r2 }
    ; Restore vanilla behaviour
    pop     { r4, r5 }
    pop     { r1 }
    bx      r1
    .pool
.endfunc
.endautoregion
