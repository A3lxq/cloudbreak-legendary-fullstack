# Ticket 6: Fullstack

Ticket 6 is the one Dana called "the whole backlog in one place."
A decommissioned marketing site — nobody updated its DNS, nobody
took it down — has the exact same exposed `.git` history as Ticket 2,
leaking a cloud-style access key that was committed and then quietly
removed.

That key unlocks a small internal vault, reachable only through the
same kind of SSRF fetch proxy Ticket 3 already taught you to abuse.
The vault hands back one more SSH credential — and a sudo rule on a
pager command that looks harmless until it isn't.

Dana's final line on this ticket: "I didn't find four new bugs here.
I found the same three bugs, still unfixed, stitched to a fourth
system nobody remembered existed." After this, her queue stops being
about any one box — Ticket 7 is the forensic record of what happened
right after she filed it.
