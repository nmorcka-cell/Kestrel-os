shoot $IPAD weather ipad-warm 15
for s in weather settings clock stopwatch timer reminders calendar music player toolbox journal memos; do shoot $IPAD $s ipad-$s; done
export SIMCTL_CHILD_KDARK=1; for s in settings clock music reminders calendar toolbox; do shoot $IPAD $s ipad-$s-dark; done; unset SIMCTL_CHILD_KDARK
SIMCTL_CHILD_KCITY=3 shoot $IPAD weather ipad-weather2
for p in display multitasking; do SIMCTL_CHILD_KPAYLOAD=wallpaper shoot $IPAD settings ipad-settings-wall; break; done
shoot $PHONE weather phone-warm 12
shoot $IPAD timerrun ipad-timerrun
for s in weather settings reminders calendar music timer toolbox player; do shoot $PHONE $s phone-$s; done
