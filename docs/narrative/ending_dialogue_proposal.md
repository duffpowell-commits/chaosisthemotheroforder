# Ending dialogue proposal (for Duff's creative approval, NOT built)

Status: **proposal only.** The five existing endings (`Text.ENDINGS`: The District Turns, The Yards Go Silent,
Occupiers, Captured, The Window Closes) and their rules stay exactly as they are. This adds a short **closing
exchange** after the ending card: 4-6 lines, under 30 seconds, skippable, read from what the run already
tracks. No new mechanics and no new save data. Voice: `docs/NARRATIVE_VOICE.md` (PR #42).

## The idea
The ending card says what happened to the district. The closing exchange says what happened to *you*.
It's the chapter's question coming back: **who owns tomorrow?** The Anchor answers with a forecast. Someone who
was there answers with a date. Your choices decide which of the two gets the last word.

## What it reads (all already in `RunState`)
| Choice | Field | Where it shows up |
|---|---|---|
| How you got Teodor | `teodor.path` (trust / leverage / lie), `confessed`, `betrayed`, `state` | Who speaks to you, and what they say |
| Blood | `kills` | Whether the Anchor quotes your body count back to you |
| The footage | `broadcast_aired` | Whether "the eleventh" became a date people say |
| How clean you won | `legitimacy` | Whose poster is on the kid's wall (the existing final shot) |

## Structure (every ending, same shape)
1. **The Anchor's last forecast.** He's still on air, whatever happened. One line.
2. **Someone who was there.** Teodor, Mara or Kesh, picked by the run. Two or three lines.
3. **The last word: a date or a forecast.** A date if the run was clean enough; the Anchor's forecast if it wasn't.
4. Then the existing kid's-wall shot.

## Sample lines by choice (tone check, not final)

**The Anchor's last forecast** (one, by ending):
```
# district_turns
ANCHOR: Tomorrow: unsettled. Residents are advised to stay indoors and remember nothing.
# yards_silent
ANCHOR: Shipping delays in Port Varga are expected to clear. They always do.
# occupiers
ANCHOR: Tomorrow: more of the same, under new management.
# captured
ANCHOR: The leader of the Rail Yards cell is in custody. Tomorrow belongs to the Continuity Government.
# window_closes
ANCHOR: Tomorrow: fair, mild, already decided. As forecast.
```

**Someone who was there** (one block, picked in this order):
```
# Teodor, trust, still with you
TEODOR: I made the soup. Didn't rush the onions.
TEODOR: Tasted like his. Mostly.
YOU: Mostly?
TEODOR: He's still in Kell. It'll taste right when he's out.

# Teodor, the lie, confessed and stayed
TEODOR: You told me late. I'm still here. Don't read anything into it.
TEODOR: I wrote him again. Told him the truth about you. Figured somebody should.

# Teodor, the lie, never confessed (found out)
MARA: He left the envelope on the safehouse step. Unopened. Your name on the back in his hand.
MARA: He didn't write anything else. He didn't need to.

# Teodor, leverage (loyal to the end)
KESH: He kept the list. The one with our addresses.
KESH: He showed it to me last night. Then he burned it.
KESH: I don't know if that's trust or a warning.

# Teodor, leverage, betrayed you
KESH: They knew which door. You know who told them.
KESH: You taught him how. That's what nobody wants to say.

# Never recruited
MARA: The night foreman still drinks his tea alone at Gate 4.
MARA: He asked about you once. I didn't know what to tell him.
```

**The last word** (by `kills` and `broadcast_aired`):
```
# aired, nobody killed: a date wins
VOICE: It was the eleventh. Everyone says it now. Even the kids.

# aired, people died: the date wins, with a cost
VOICE: It was the eleventh. They say the twelfth too. That's the day the guards didn't go home.

# not aired, nobody killed: nobody owns it yet
YOU: Nobody remembers the eleventh. Not yet.
MARA: Then we say it until they do.

# not aired, people died: the Anchor gets the last word
ANCHOR: (kills) officers lost in the Rail Yards. Their families thank you for your patience.
```

## Continuity notes
- The Anchor stays the only regime face. Guards stay visored (helmet rule); a dark ending can show your own people
  in visors in the kid's-wall shot (already in design.md).
- No new art: lines run in the existing dialogue transcript card, after the ending card.
- Content limits: deaths are mentioned, never shown. The kid never speaks and is never in danger.
- Every line is under two lines on a 390 pt-wide phone at NORMAL text size.

## What Duff picks (one tap each)
1. Closing exchange after the ending card: **yes** / no, the card says enough.
2. Last word when you didn't air and people died: **the Anchor** / Mara.
3. Leverage + loyal Teodor burning the list: **keep it ambiguous** / make it clearly trust.
4. Show the kill count as a number in the Anchor's line: **yes** / no, keep it vague ("officers").
