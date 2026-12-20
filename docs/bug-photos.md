# Bug photos

Photos live in `/Users/chasetoyo/Pictures/bugs`.

| Photo | Bug |
|---|---|
| `/Users/chasetoyo/Pictures/bugs/IMG_2355.PNG` | The "nearest track" element blocks the calspeed label, so the label overflows onto the next line and looks bad. Also, the track outline takes up a lot of width but much of that is empty space. Detect that empty space (crop/fit the outline to its real bounds) so it fits better. |
| `/Users/chasetoyo/Pictures/bugs/IMG_2356.PNG` | The layout should be spread out more. The height is long enough, but the content is still squished inside, with too many borders. |
| `/Users/chasetoyo/Pictures/bugs/IMG_2357.PNG` | Something under "Lap times" overlaps onto the next line, probably the time. It should not overlap. |
| `/Users/chasetoyo/Pictures/bugs/IMG_2358.PNG` | The lap 9 bottom sheet has too many words. It doesn't need all that, so simplify it. |
| `/Users/chasetoyo/Pictures/bugs/IMG_2359.PNG` | The data does not show the full track. As the progress bar advances, it eventually gets stuck. |
| `/Users/chasetoyo/Pictures/bugs/IMG_2360.PNG` | The track layout takes up a lot of space, but the actual track drawing is small and the rest is empty. Fit the layout to the real track bounds. Also add a header above the driver score section to separate it from the other stats. |
| `/Users/chasetoyo/Pictures/bugs/IMG_2361.PNG` | Another example of a lap not showing its full outline. The drawn lap just stops towards the end (same as IMG_2359). |
| `/Users/chasetoyo/Pictures/bugs/IMG_2362.PNG` | Another example of a large track layout area where the drawing itself is quite small (same as IMG_2355 and IMG_2360). Fit the drawing to the real track bounds. |
